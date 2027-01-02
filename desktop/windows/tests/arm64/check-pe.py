#!/usr/bin/env python3
"""Checks the two Windows on Arm files without Windows.

check-pe.py tip.def <aarch64 dll> <arm64x dll>

- the keyboard file is ARM64 and exports exactly the names in tip.def;
- the forwarder, as stored, is ARM64 and forwards every name to the -aarch64 file;
- the forwarder, after the changes Windows makes for an x64 program (the Arm64X records of its dynamic relocation
  table, applied here the way the PE format describes), is x64 and forwards every name to the -x86_64 file.
"""
import re
import struct
import sys

ARM64, X64 = 0xAA64, 0x8664


def u16(b, o): return struct.unpack_from('<H', b, o)[0]
def u32(b, o): return struct.unpack_from('<I', b, o)[0]


class Image:
    """A PE32+ file laid out as in memory."""

    def __init__(self, path):
        raw = open(path, 'rb').read()
        pe = u32(raw, 0x3C)
        assert raw[pe:pe + 4] == b'PE\0\0', path
        self.coff = pe + 4
        self.opt = self.coff + 20
        assert u16(raw, self.opt) == 0x20B, 'not a 64-bit file'
        self.mem = bytearray(u32(raw, self.opt + 56))
        headers = u32(raw, self.opt + 60)
        self.mem[:headers] = raw[:headers]
        self.sections = []
        table = self.opt + u16(raw, self.coff + 16)
        for i in range(u16(raw, self.coff + 2)):
            s = table + 40 * i
            size, rva, raw_size, offset = struct.unpack_from('<4I', raw, s + 8)
            self.sections.append(rva)
            n = min(raw_size, size)
            self.mem[rva:rva + n] = raw[offset:offset + n]

    machine = property(lambda self: u16(self.mem, self.coff))

    def directory(self, n):
        return struct.unpack_from('<2I', self.mem, self.opt + 112 + 8 * n)

    def text(self, rva):
        return self.mem[rva:self.mem.index(0, rva)].decode()

    def exports(self):
        rva, size = self.directory(0)
        count = u32(self.mem, rva + 24)
        functions, names, ordinals = struct.unpack_from('<3I', self.mem, rva + 28)
        out = {}
        for i in range(count):
            target = u32(self.mem, functions + 4 * u16(self.mem, ordinals + 2 * i))
            out[self.text(u32(self.mem, names + 4 * i))] = self.text(target) if rva <= target < rva + size else None
        return out

    def imports(self):
        rva, out = self.directory(1)[0], []
        while rva and u32(self.mem, rva + 12):
            out.append(self.text(u32(self.mem, rva + 12)))
            rva += 20
        return out

    def to_x64(self):
        """Applies IMAGE_DYNAMIC_RELOCATION_ARM64X (6) records."""
        config = self.directory(10)[0]
        assert config, 'no load configuration'
        offset, section = u32(self.mem, config + 0xE0), u16(self.mem, config + 0xE4)
        assert section, 'no dynamic relocation table'
        at = self.sections[section - 1] + offset
        version, size = struct.unpack_from('<2I', self.mem, at)
        assert version == 1
        at, end, applied = at + 8, at + 8 + size, 0
        while at < end:
            symbol, length = struct.unpack_from('<QI', self.mem, at)
            at += 12
            if symbol == 6:
                applied += self._apply(bytes(self.mem[at:at + length]))
            at += length
        assert applied, 'no Arm64X records'

    def _apply(self, data):
        at, count = 0, 0
        while at < len(data):
            page, size = struct.unpack_from('<2I', data, at)
            p, end = at + 8, at + size
            while p + 2 <= end:
                word = u16(data, p)
                p += 2
                if not word:
                    continue                    # padding
                rva, kind, meta = page + (word & 0xFFF), word >> 12 & 3, word >> 14
                if kind == 0:                   # fill with zeros
                    self.mem[rva:rva + (1 << meta)] = bytes(1 << meta)
                elif kind == 1:                 # new value
                    self.mem[rva:rva + (1 << meta)] = data[p:p + (1 << meta)]
                    p += (1 << meta) + 1 & ~1
                else:                           # add to the value
                    delta = u16(data, p) * (8 if meta & 2 else 4) * (-1 if meta & 1 else 1)
                    p += 2
                    struct.pack_into('<I', self.mem, rva, u32(self.mem, rva) + delta & 0xFFFFFFFF)
                count += 1
            at = end
        return count


def check(what, got, wanted):
    if got != wanted:
        sys.exit(f'FAIL {what}: {got!r}, expected {wanted!r}')
    print(f'OK   {what}')


def main(definition, keyboard, forwarder):
    names = re.findall(r'^\s+(\w+)\s+PRIVATE', open(definition).read(), re.M)
    def forwards(arch): return {n: f'RLIRohingyaPhonetic-{arch}.{n}' for n in names}
    k = Image(keyboard)
    check('keyboard file is ARM64', hex(k.machine), hex(ARM64))
    check('keyboard file exports ' + ', '.join(names), k.exports(), dict.fromkeys(names))
    print('     it uses ' + ', '.join(k.imports()))
    f = Image(forwarder)
    check('forwarder as stored is ARM64', hex(f.machine), hex(ARM64))
    check('forwarder sends ARM64 programs to the -aarch64 file', f.exports(), forwards('aarch64'))
    f.to_x64()
    check('forwarder in an x64 program is x64', hex(f.machine), hex(X64))
    check('forwarder sends x64 programs to the -x86_64 file', f.exports(), forwards('x86_64'))


if __name__ == '__main__':
    main(*sys.argv[1:])
