#!/usr/bin/env python3
"""Decode the XNKL panic/console ring written to NAD_REFER by patch 0138.

  xnkl-decode.py XNKL.bin [OUT.txt]

The image is 256 x 4 KiB blocks: block 0 is the header
("XNKL", version, write index, sequence, marker), blocks 1..255 are
NUL-padded text records written round-robin. Records are printed oldest
to newest, with the most recent write last.
"""
import struct
import sys

path = sys.argv[1]
data = open(path, "rb").read()
magic, version, writes, seq, marker = struct.unpack_from("<5I", data, 0)
if magic != 0x4C4B4E58:
    sys.exit("no XNKL header (log never flushed, or wrong partition)")

slots = 255
oldest = 1 + (writes % slots) if writes >= slots else 1
out = []
for n in range(slots):
    slot = 1 + ((oldest - 1 + n) % slots)
    text = data[slot * 4096:(slot + 1) * 4096].split(b"\0", 1)[0]
    if text:
        out.append(text.decode("utf-8", "replace"))

text = "".join(out).replace("\r", "")
print(f"# version {version}, writes {writes}, seq {seq}, marker {marker:#x}",
      file=sys.stderr)
if len(sys.argv) > 2:
    open(sys.argv[2], "w").write(text)
else:
    sys.stdout.write(text)
