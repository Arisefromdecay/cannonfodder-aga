"""LZHUF-Decoder (Okumura/Yoshizaki, 1988) - Kompression der Cannon-Fodder-PC-CD-Daten.
Format: 4 Bytes Laenge (little endian), danach LZSS (N=4096, F=60) + adaptive Huffman."""
import struct

N, F, THRESHOLD = 4096, 60, 2
N_CHAR = 256 - THRESHOLD + F
T = N_CHAR * 2 - 1
R = T - 1
MAX_FREQ = 0x8000

D_CODE = bytes(
    [0x00] * 32 + [0x01] * 16 + [0x02] * 16 + [0x03] * 16 + [0x04] * 8 + [0x05] * 8 + [0x06] * 8 +
    [0x07] * 8 + [0x08] * 8 + [0x09] * 8 + [0x0A] * 8 + [0x0B] * 8 +
    sum(([i] * 4 for i in range(0x0C, 0x18)), []) +
    sum(([i] * 2 for i in range(0x18, 0x30)), []) +
    list(range(0x30, 0x40)))
D_LEN = bytes(
    [3] * 32 + [4] * 48 + [5] * 64 + [6] * 48 + [7] * 48 + [8] * 16)


def decompress(src):
    size = struct.unpack('<I', src[:4])[0]
    pos = 4
    bitbuf = 0
    bitlen = 0

    def getbit():
        nonlocal bitbuf, bitlen, pos
        if bitlen == 0:
            bitbuf = src[pos] if pos < len(src) else 0
            pos += 1
            bitlen = 8
        bitlen -= 1
        return (bitbuf >> bitlen) & 1

    def getbyte():
        v = 0
        for _ in range(8):
            v = (v << 1) | getbit()
        return v

    freq = [0] * (T + 1)
    prnt = [0] * (T + N_CHAR)
    son = [0] * T
    for i in range(N_CHAR):
        freq[i] = 1
        son[i] = i + T
        prnt[i + T] = i
    i, j = 0, N_CHAR
    while j <= R:
        freq[j] = freq[i] + freq[i + 1]
        son[j] = i
        prnt[i] = prnt[i + 1] = j
        i += 2
        j += 1
    freq[T] = 0xFFFF
    prnt[R] = 0

    def reconst():
        j = 0
        for i in range(T):
            if son[i] >= T:
                freq[j] = (freq[i] + 1) // 2
                son[j] = son[i]
                j += 1
        i, j = 0, N_CHAR
        while j < T:
            k = i + 1
            f = freq[j] = freq[i] + freq[k]
            k = j - 1
            while f < freq[k]:
                k -= 1
            k += 1
            freq[k + 1:j + 1] = freq[k:j]
            freq[k] = f
            son[k + 1:j + 1] = son[k:j]
            son[k] = i
            i += 2
            j += 1
        for i in range(T):
            k = son[i]
            if k >= T:
                prnt[k] = i
            else:
                prnt[k] = prnt[k + 1] = i

    def update(c):
        if freq[R] == MAX_FREQ:
            reconst()
        c = prnt[c + T]
        while True:
            freq[c] += 1
            k = freq[c]
            l = c + 1
            if k > freq[l]:
                while k > freq[l + 1]:
                    l += 1
                freq[c] = freq[l]
                freq[l] = k
                i = son[c]
                prnt[i] = l
                if i < T:
                    prnt[i + 1] = l
                j = son[l]
                son[l] = i
                prnt[j] = c
                if j < T:
                    prnt[j + 1] = c
                son[c] = j
                c = l
            c = prnt[c]
            if c == 0:
                break

    def decode_char():
        c = son[R]
        while c < T:
            c = son[c + getbit()]
        c -= T
        update(c)
        return c

    def decode_position():
        i = getbyte()
        c = D_CODE[i] << 6
        j = D_LEN[i] - 2
        while j:
            i = (i << 1) | getbit()
            j -= 1
        return c | (i & 0x3F)

    text = bytearray(b' ' * (N + F - 1))
    r = N - F
    out = bytearray()
    while len(out) < size:
        c = decode_char()
        if c < 256:
            out.append(c)
            text[r] = c
            r = (r + 1) & (N - 1)
        else:
            i = (r - decode_position() - 1) & (N - 1)
            j = c - 255 + THRESHOLD
            for k in range(j):
                c = text[(i + k) & (N - 1)]
                out.append(c)
                text[r] = c
                r = (r + 1) & (N - 1)
    return bytes(out[:size])
