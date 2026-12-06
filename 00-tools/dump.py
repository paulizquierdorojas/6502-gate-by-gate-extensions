#!/usr/bin/env python3
# ==============================================================================
# Turn a binary file into a Wozmon-style hex dump text file (8 bytes per line).
#
#   python3 tools/dump.py program.bin program.dump [start_addr_hex]
#
# Default start address is 0300.
#
# Example output:
# 0300: 00 FF 00 7F 00 3F 00 1F
# 0308: 00 3F 00 77 00 E3 01 C1
# ...
# ==============================================================================
import sys

if len(sys.argv) not in (3, 4):
    sys.exit("usage: py dump.py input.bin output.dump [start_addr_hex]")

start_addr = int(sys.argv[3], 16) if len(sys.argv) == 4 else 0x0300

with open(sys.argv[1], "rb") as f:
    data = f.read()

with open(sys.argv[2], "w") as out:
    for offset in range(0, len(data), 8):
        chunk = data[offset:offset + 8]
        hex_bytes = " ".join("%02X" % b for b in chunk)
        out.write("%04X: %s\n" % (start_addr + offset, hex_bytes))

print("%s: %d bytes (start $%04X)" % (sys.argv[2], len(data), start_addr))
