"""RNC ProPack Methode 1 - Entpacker (nach dem bekannten 'dernc'-Algorithmus).
Header: 'RNC',1, u32 entpackt, u32 gepackt, u16 crc, u16 crc, u8 leeway, u8 chunks (18 Bytes)."""
import struct


class _Bits:
    def __init__(self, data, pos):
        self.d = data + b'\0' * 8
        self.p = pos
        self.buf = self._lword(pos)
        self.cnt = 16

    def _lword(self, p):
        return struct.unpack_from('<I', self.d, p)[0]

    def peek(self, mask):
        return self.buf & mask

    def advance(self, n):
        self.buf >>= n
        self.cnt -= n
        if self.cnt < 16:
            self.p += 2
            self.buf |= (self._lword(self.p) << self.cnt) & 0xFFFFFFFF
            self.cnt += 16

    def read(self, mask, n):
        v = self.peek(mask)
        self.advance(n)
        return v

    def fix(self):
        self.cnt -= 16
        self.buf &= (1 << self.cnt) - 1
        self.buf |= (self._lword(self.p) << self.cnt) & 0xFFFFFFFF
        self.cnt += 16


def _mirror(x, n):
    r = 0
    for _ in range(n):
        r = (r << 1) | (x & 1)
        x >>= 1
    return r


def _table(bs):
    num = bs.read(0x1F, 5)
    if not num:
        return []
    lens = [bs.read(0x0F, 4) for _ in range(num)]
    tab, code = [], 0
    for i in range(1, 17):
        for j in range(num):
            if lens[j] == i:
                tab.append((_mirror(code, i), i, j))
                code += 1
        code <<= 1
    return tab


def _huf(bs, tab):
    for code, ln, val in tab:
        if bs.peek((1 << ln) - 1) == code:
            bs.advance(ln)
            if val >= 2:
                return (1 << (val - 1)) | bs.read((1 << (val - 1)) - 1, val - 1)
            return val
    raise ValueError('RNC: ungueltiger Huffman-Code')


def unpack(data):
    if data[:4] != b'RNC\x01':
        raise ValueError('keine RNC-Methode-1-Datei')
    size = struct.unpack('>I', data[4:8])[0]
    bs = _Bits(data, 18)
    bs.advance(2)
    out = bytearray()
    while len(out) < size:
        raw, dist, ln = _table(bs), _table(bs), _table(bs)
        count = bs.read(0xFFFF, 16)
        while True:
            n = _huf(bs, raw)
            if n:
                out += bs.d[bs.p:bs.p + n]
                bs.p += n
                bs.fix()
            count -= 1
            if count <= 0:
                break
            pos = _huf(bs, dist) + 1
            n = _huf(bs, ln) + 2
            for _ in range(n):
                out.append(out[-pos])
    return bytes(out[:size])
