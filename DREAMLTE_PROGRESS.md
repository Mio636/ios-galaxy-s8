# Galaxy S8 (`dreamlte`) GPU/Metal + AMFI integration progress

This file records the Samsung Galaxy S8 bring-up that combines upstream's working Mali/Metal stack with the AMFI/DYLD injection and persistent disk logging from the A5XELTE fork. It is distinct from `A5XELTE_PROGRESS.md` (SM-A510F) and from `NOTES.md` (SWEET donor history). Local build success, recovered log evidence, physical screen reports and working iOS features are recorded separately.

## Scope and safety

- Device: SM-G950F (`dreamlte`). Recovery is TWRP 3.7.0_9-0; no UART/serial log is available.
- Partitions used for these trials: `BOOT` = `/dev/block/sda7`, `USERDATA` = `/dev/block/sda27`, `NAD_REFER` = `/dev/block/sda26`. OMR is `sda23` and SYSTEM is `sda17`. UFS sector size is 4096 bytes.
- Only BOOT and USERDATA writes needed for the approved test were performed. USERDATA backup was explicitly skipped by the user. Recovery, EFS, bootloaders, modem and existing backups were not written.
- Put the phone in TWRP before flashing or pulling logs. Images are flashed with `tools/dreamlte/flash-boot.ps1` and read back before boot.
- Do not combine `mali=*` with `s8gpu=*`, `s8metal=1` or `sweetfb_gpu=1`; do not combine `s8gpu=4` with `s8metal=1`. Diagnostic cmdlines used `cpus=4` and omitted `s8mngs=0`, `s8metal=1` and `mali=*`.

## Branch and build chain

- Safety branch: `backup/pre-gpu-merge` at `2a5f973`.
- Integration branch: `integrate/gpu-metal-amfi`, also pushed as `s8-dreamlte`.
- Base: upstream `claude/zealous-planck-oi3hse` (`95ee05e`), which has the boot-tested Mali/Metal chain.
- Patch order: upstream `0001`–`0136`, then user `0106` AMFI bridge, user `0137` `kern.exec_inject`, and corrected `0138` disk logging as a late patch.
- CI workflow: `.github/workflows/xnu.yml`; successful runs on `macos-15-intel`:
  - `46304262598` — first integration, success.
  - `46310514819` — corrected NAD_REFER LBA, success; kernel SHA-1 `15c1e49a0bd66b2768baa2449774b76899b4d1f9`.
  - `46314129768` — zero-padded XNKL header, success; kernel SHA-1 `20268a3a9959daae6d7b7f46442166694ec0e209`, SHA-256 `1c70dd9770271979388d22237a5cec1536bd693c0e9611da65bdbbb5ecd54d98`.
- Log tooling is committed: `tools/dreamlte/pull-sweetlog.ps1`, `tools/dreamlte/xnkl-decode.py`, `tools/sweet-log.py`.

## Device evidence

- The iOS 16.7.16 HFS+ root was written to USERDATA in 512 chunks and SHA-256 verified on `/dev/block/sda27`.
- GPU-present BOOT `s8-ios-boot-integrated-gpu-fixed-autotwrp.img` (SHA-256 `3bacbcd0741ec23fe460906d8f4cdb35a0f17a0fea590622ffd502894efe6dd2`) and CPU-only BOOT `s8-ios-boot-integrated-cpu-only-autotwrp.img` (SHA-256 `317dff0aede13b978728f3faf81de85d4add3ff1226d9da9a135aa177f6c315b`) were flashed and read back. Both panicked identically, so the early panic was not a GPU-present regression.
- Photo OCR of that panic resolved to a `Kernel data abort` with caller `sweet_ufs_raw_write()` and PC inside `memmove()`. `klog_disk_write_header()` passed a 512-byte `uint32_t hdr[128]` to a raw writer that always copies a full 4096-byte block; the stack over-read happened before the first `XNKL` header write. Patch `0138` now zero-pads a 1024-entry header block.
- Rebuilt BOOT `s8-ios-boot-integrated-gpu-hdrfix-autotwrp.img` (SHA-256 `0db8aef294a886e8e61c1178c145b41b471ff4aa3308e648422df3e9c726c674`) was flashed and verified. The user again reported a panic and returned the phone to TWRP.
- Pull of `sda26` after that boot recovered a valid `XNKL` header: version 1, 232 writes, sequence 232. Decoded log includes A5XELTE keys, S8 touch init, full `S8LOADER` Mali-G71 probe, `GPU DRAW WORKS=0x1`, Mongoose probe, ACPM/CPUFREQ init, `S8GPU` clock setup, HFS mount of iOSRoot, and ends at `Serial keyboard starteNo POST dboot-arg`. This confirms the disk logger fix and that the GPU probe/draw path executes before the panic. The USERDATA `SWEETLOG` area still had no valid header.
- The new panic photo shows `Kernel instruction fetch abort` with caller `0xfffffff007ac5f3c` (`_sleh_synchronous_sp1`) and LR near `0xfffffff007a233b0` (`_IOTaskHasEntitlement+0x50`). Disassembly shows an indirect call through `amfi + 0x1b0`; the registered `sweet_amfi_kern.OSEntitlements.queryEntitlementBooleanWithProc` was `NULL`, so `IOTaskHasEntitlement()` branched to an invalid PC.

## Current code fix (pending rebuild)

- Patch `0106-a5xelte-amfi-bridge.patch` now wires `sweet_amfi_kern.OSEntitlements` to the existing correctly typed helpers: `sweet_amfi_adjust_with_monitor`, `sweet_amfi_adjust_without_monitor`, `sweet_amfi_query_boolean`, `sweet_amfi_query_boolean_with_proc`, `sweet_amfi_query_string`, `sweet_amfi_query_string_with_proc`, `sweet_amfi_copy_object`, and `sweet_amfi_copy_object_with_proc`. The `ubc_subr.c` acceleration skip remains because CoreEntitlements state is still empty.
- `NOTES.md` has been restored to donor-only history per `AGENTS.md`; this S8 record lives here instead.

## Next steps

1. Push the `0106` fix to `s8-dreamlte` and wait for CI success.
2. Download the kernel artifact, verify markers (`AMFI_SYSCALL`, `kern.exec_inject`, `XNKL`, `panic-trap`, `s8gpu`, `sweet_ufs_raw_write`), and build a BOOT with the conservative GPU args plus `s8autotwrp=180`.
3. With the phone in TWRP, flash only BOOT and verify readback.
4. Boot, return to TWRP if needed, then pull and decode `sda26`/`sda27`. Confirm the instruction-fetch abort is gone.
5. Once CPU-only and conservative GPU-present boots are clean, re-add full stage-3 Metal overlay only after the missing QuartzCore `default.metallib` and Mesa workspace are resolved.
