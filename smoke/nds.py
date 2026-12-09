#!/usr/bin/env python3
# Writes the Nintendo DS smoke ROM (scripts/smoke.sh): a header and two
# loops, one per CPU. Our own, hand assembled:
#   smoke/nds.py <out.nds>
# No BIOS is needed: the core boots it directly (melonDS's FreeBIOS). The
# header's CRC16 (0x15E) is the one the DS checks: CRC-16/MODBUS of 0..0x15D.
import struct
import sys

LOOP = struct.pack("<I", 0xEAFFFFFE)   # b .   (ARM)

rom = bytearray(0x20000)
rom[0x00:0x0C] = b"SMOKE".ljust(12, b"\0")   # title
rom[0x0C:0x10] = b"####"                     # game code
rom[0x10:0x12] = b"00"                       # maker
rom[0x14] = 0                                # capacity: 128 KB
# ARM9: ROM offset, entry, RAM address, size.
struct.pack_into("<IIII", rom, 0x20, 0x4000, 0x02000000, 0x02000000, len(LOOP))
# ARM7: ROM offset, entry, RAM address, size.
struct.pack_into("<IIII", rom, 0x30, 0x8000, 0x02380000, 0x02380000, len(LOOP))
struct.pack_into("<I", rom, 0x80, len(rom))   # used ROM size
struct.pack_into("<I", rom, 0x84, 0x4000)     # header size
rom[0x4000:0x4000 + len(LOOP)] = LOOP
rom[0x8000:0x8000 + len(LOOP)] = LOOP


def crc16(data):
    crc = 0xFFFF
    for byte in data:
        crc ^= byte
        for _ in range(8):
            if crc & 1:
                crc = (crc >> 1) ^ 0xA001
            else:
                crc >>= 1
    return crc


struct.pack_into("<H", rom, 0x15E, crc16(rom[0:0x15E]))

with open(sys.argv[1], "wb") as f:
    f.write(rom)
