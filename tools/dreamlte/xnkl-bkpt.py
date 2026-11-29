#!/usr/bin/env python3
"""Decode the raw breadcrumb records written by patch 0140.

  xnkl-bkpt.py XNKL.bin

The XNKL partition is at least 1024 x 4 KiB.  Patch 0140 writes
self-contained 4 KiB records at blocks 512..543 (magic "XBKP"), outside the
256-block shared console ring, so concurrent printf output cannot corrupt
them.  Records are printed in sequence order.
"""
import struct
import sys

path = sys.argv[1]
data = open(path, "rb").read()
records = []

for slot in range(32):
    off = (512 + slot) * 4096
    if off + 4096 > len(data):
        continue
    magic, seq = struct.unpack_from("<II", data, off)
    if magic != 0x504B4258:
        continue
    tag = data[off + 8:off + 104].split(b"\0", 1)[0].decode("utf-8", "replace")
    records.append((seq, tag))

for seq, tag in sorted(records):
    print(f"{seq:3} {tag}")
