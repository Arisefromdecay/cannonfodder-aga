#!/usr/bin/env python3
"""Einfacher Disassembler fuer das FODDERC-Image (en1, Basis $80000).
Rekursiver Abstieg ab Einstieg $0 + allen Zielen aus fodder.rel, die wie Code aussehen.
Labels nach ReSource-Schema: lbC0NNNNN (Code), lbL/lbW (Daten), NNNNN = Offset."""
import struct, sys, re
from capstone import Cs, CS_ARCH_M68K, CS_MODE_BIG_ENDIAN, CS_MODE_M68K_000

BASE = 0x80000
img = open('fodderc.bin', 'rb').read()
rel = open(sys.argv[1], 'rb').read()
relocs = set(struct.unpack('>%dI' % (len(rel) // 4), rel)) - {0}
relocs = {r for r in relocs if r < len(img) - 3}
md = Cs(CS_ARCH_M68K, CS_MODE_BIG_ENDIAN | CS_MODE_M68K_000)

def insn_at(off):
    for i in md.disasm(img[off:off + 10], BASE + off, count=1):
        return i
    return None

code = {}
todo = [0]
targets = set()
# pointers stored in relocated longs that point into the image are candidate entry points
ptr_targets = set()
for r in relocs:
    v = struct.unpack('>I', img[r:r + 4])[0] - BASE
    if 0 <= v < len(img):
        ptr_targets.add(v)

BR = re.compile(r'\$([0-9a-f]+)')
while todo:
    off = todo.pop()
    while 0 <= off < len(img) and off not in code:
        i = insn_at(off)
        if i is None:
            break
        code[off] = i
        m = i.mnemonic
        ops = i.op_str
        if m.startswith(('b', 'db', 'jsr', 'jmp')) and not m.startswith(('bclr', 'bset', 'btst', 'bchg', 'bfext')):
            t = BR.findall(ops)
            if t and '(' not in ops.split(',')[-1]:
                tv = int(t[-1], 16) - BASE
                if 0 <= tv < len(img):
                    targets.add(tv)
                    todo.append(tv)
        if m in ('rts', 'rte', 'jmp', 'bra', 'bra.s', 'bra.w', 'illegal') or m.startswith('bra'):
            break
        off += i.size

# second pass: pointer targets that decode cleanly for a while are probably code (jump tables)
for t in sorted(ptr_targets):
    if t in code or t & 1:
        continue
    ok, o = 0, t
    for _ in range(4):
        i = insn_at(o)
        if not i or 'invalid' in i.mnemonic:
            break
        ok += 1
        o += i.size
    if ok == 4:
        todo = [t]
        targets.add(t)
        while todo:
            off = todo.pop()
            while 0 <= off < len(img) and off not in code:
                i = insn_at(off)
                if i is None:
                    break
                code[off] = i
                m, ops = i.mnemonic, i.op_str
                if m.startswith(('b', 'db', 'jsr', 'jmp')) and not m.startswith(('bclr', 'bset', 'btst', 'bchg')):
                    tt = BR.findall(ops)
                    if tt and '(' not in ops.split(',')[-1]:
                        tv = int(tt[-1], 16) - BASE
                        if 0 <= tv < len(img):
                            targets.add(tv)
                            todo.append(tv)
                if m.startswith('bra') or m in ('rts', 'rte', 'jmp', 'illegal'):
                    break
                off += i.size

def label(off):
    return ('lbC%06X' if off in code else 'lbL%06X') % off

def fmt_ops(ops):
    def sub(m):
        v = int(m.group(1), 16)
        if BASE <= v < BASE + len(img):
            return label(v - BASE)
        return m.group(0)
    return re.sub(r'\$([0-9a-f]{5,8})\b', sub, ops)

out = open('FODDERC_cl.asm', 'w')
out.write('; FODDERC en1, Disassembly (capstone), Basis $80000, Labels = Offset\n')
off = 0
while off < len(img):
    if off in code:
        i = code[off]
        if off in targets or off in ptr_targets:
            out.write('\n%s:\n' % label(off))
        out.write('\t%-8s %s\t; %05X\n' % (i.mnemonic, fmt_ops(i.op_str), off))
        off += i.size
    else:
        if off in ptr_targets or off in targets:
            out.write('%s:\n' % label(off))
        w = img[off:off + 2]
        out.write('\tdc.w     $%04X\t; %05X\n' % (int.from_bytes(w.ljust(2, b'\0'), 'big'), off))
        off += 2
print('code bytes', sum(i.size for i in code.values()), 'of', len(img), 'labels', len(targets | ptr_targets))
