param([Parameter(Mandatory)][string]$Name)
# Pull the logs of the previous iOS boot from a Galaxy S8 in TWRP:
#  - the kernel's on-disk console ring (last 1025 blocks of USERDATA, sda27),
#    decoded with tools/sweet-log.py -> logs/sweetlog-NAME.txt
#  - the loader + early kernel text in ramoops pmsg -> logs/pmsg-NAME.txt
# Usage: tools\dreamlte\pull-sweetlog.ps1 v25
$ErrorActionPreference = 'Continue'
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$dir = Join-Path $repo 'logs'
New-Item -ItemType Directory -Force $dir | Out-Null
$bin = Join-Path $dir "sweetlog-$Name.bin"
$txt = Join-Path $dir "sweetlog-$Name.txt"
$pmsg = Join-Path $dir "pmsg-$Name.txt"
$disk = Join-Path $dir "xnkl-$Name.bin"
$diskTxt = Join-Path $dir "xnkl-$Name.txt"
$bkptTxt = Join-Path $dir "bkpt-$Name.txt"
# Compute the skip on the host: TWRP's 32-bit shell overflows on a 51 GiB partition.
$devSize = [int64](adb shell blockdev --getsize64 /dev/block/sda27).Trim()
$skip = [int64]($devSize / 4096 - 1025)
adb shell "dd if=/dev/block/sda27 of=/tmp/slog.bin bs=4096 skip=$skip count=1025 2>/dev/null"
adb pull /tmp/slog.bin $bin | Out-Null
adb pull /sys/fs/pstore/pmsg-ramoops-0 $pmsg | Out-Null
# 1024 blocks includes the XNKL ring (0..255) and patch 0140's raw XBKP
# breadcrumb records (512..543) in the same NAD_REFER partition.
adb shell 'dd if=/dev/block/sda26 of=/tmp/xnkl.bin bs=4096 count=1024 2>/dev/null'
adb pull /tmp/xnkl.bin $disk | Out-Null
$wslBin = (wsl -d Ubuntu wslpath -a ($bin -replace '\\', '/')).Trim()
$wslTxt = (wsl -d Ubuntu wslpath -a ($txt -replace '\\', '/')).Trim()
$wslTool = (wsl -d Ubuntu wslpath -a ((Join-Path $repo 'tools\sweet-log.py') -replace '\\', '/')).Trim()
wsl -d Ubuntu python3 $wslTool $wslBin $wslTxt
$wslDisk = (wsl -d Ubuntu wslpath -a ($disk -replace '\\', '/')).Trim()
$wslDiskTxt = (wsl -d Ubuntu wslpath -a ($diskTxt -replace '\\', '/')).Trim()
$wslXnkl = (wsl -d Ubuntu wslpath -a ((Join-Path $repo 'tools\dreamlte\xnkl-decode.py') -replace '\\', '/')).Trim()
wsl -d Ubuntu python3 $wslXnkl $wslDisk $wslDiskTxt
$wslBkpt = (wsl -d Ubuntu wslpath -a ((Join-Path $repo 'tools\dreamlte\xnkl-bkpt.py') -replace '\\', '/')).Trim()
$wslBkptTxt = (wsl -d Ubuntu wslpath -a ($bkptTxt -replace '\\', '/')).Trim()
wsl -d Ubuntu bash -c "python3 '$wslBkpt' '$wslDisk' > '$wslBkptTxt'"
Write-Output "kernel log: $txt"
Write-Output "pmsg log:   $pmsg"
Write-Output "disk klog:  $diskTxt (raw: $disk)"
Write-Output "breadcrumbs: $bkptTxt"
