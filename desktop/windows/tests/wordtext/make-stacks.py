# Writes stacks.txt: for each test cluster (a Rohingya letter and its tone marks), the code points, the top of the
# highest mark above the baseline in font units as HarfBuzz shapes RLI Sans, and 1 if HarfBuzz split the cluster with
# a dotted circle (it does for some orders of marks, such as U+10D26 before U+10D27), else 0.
# Run: python3 make-stacks.py <font.ttf>
import itertools
import random
import sys

import uharfbuzz as hb

face = hb.Face(open(sys.argv[1], 'rb').read())
font = hb.Font(face)
LETTERS = range(0x10D00, 0x10D24)
MARKS = [0x10D24, 0x10D25, 0x10D26, 0x10D27]

CIRCLE = font.get_nominal_glyph(0x25CC)


def top(cps):
    buf = hb.Buffer()
    buf.add_str(''.join(map(chr, cps)))
    buf.guess_segment_properties()
    hb.shape(font, buf, {})
    best, split = -(10**9), 0
    for info, pos in zip(buf.glyph_infos, buf.glyph_positions, strict=True):
        if info.codepoint == CIRCLE:
            split = 1
        ext = font.get_glyph_extents(info.codepoint)
        if ext:
            best = max(best, pos.y_offset + ext.y_bearing)
    return best, split


random.seed(2026)
cases = []
for base in LETTERS:
    for n in (1, 2, 3):
        for marks in itertools.product(MARKS, repeat=n):
            cases.append((base,) + marks)
    for _ in range(30):
        cases.append((base,) + tuple(random.choice(MARKS) for _ in range(random.randint(4, 12))))
with open('stacks.txt', 'w') as out:
    for c in cases:
        height, split = top(c)
        out.write(' '.join(f'{cp:X}' for cp in c) + f' {height} {split}\n')
print(len(cases), 'clusters')
