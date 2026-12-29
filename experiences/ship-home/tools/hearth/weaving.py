# SPDX-License-Identifier: GPL-3.0-or-later
"""Pick-by-pick rug draft. Red, green and blue channels select local yarns."""
from random import Random

WARP, WEFT = 160, 320
NIGHT, WOAD, TERRACOTTA, GILT, IVORY, MAUVE = range(6)
THREADS = [(0, 0, 0), (100, 0, 0), (0, 110, 0), (0, 0, 161),
           (0, 0, 240), (25, 38, 13)]


def shuttle(u, v):
    # Two long skeins interlace, with a scale-shaped bud at each crossover.
    # Work in pairs of threads and throw the shuttle back at the edge.
    a = abs((v+24)%48-24)
    s = u//2*2
    ribbon = abs(s-2*a)
    if s<5 and v%48<15:
        return GILT
    if ribbon<9:
        return (NIGHT, GILT, IVORY, GILT, NIGHT)[ribbon//2]
    d = abs(s-24)+abs(a-(24 if s<30 else 0))
    if d<8:
        return IVORY
    if d<13:
        return TERRACOTTA
    if abs(s-26)+a<14:
        return WOAD if s%5<3 else GILT
    if s<2*a:
        return WOAD
    return TERRACOTTA if a>5 else MAUVE


def compass(u, v):
    # Wind rose. Alternate square and diagonal teeth echo the octagonal ribs.
    a = min(v, abs(v-91))
    x, y = min(u, a), max(u, a)
    ray = max(2*y, x+y+21)
    tooth = min(2*y, (x+y)*7//5)
    if x+y<9:
        return GILT
    if y<12:
        return NIGHT
    if tooth<39:
        return IVORY if min(x, y-x)<3 else TERRACOTTA
    if y<30 and x<20:
        return GILT if x<9 else WOAD
    if tooth<71:
        return IVORY if tooth>64 else (NIGHT if x<5 else WOAD)
    if ray<97 and (x+2*y)%12<5:
        return GILT
    if min(x, y-x)<4:
        return MAUVE
    return TERRACOTTA


def pick(x, y, variant):
    a, b = min(x, WARP-1-x), min(y, WEFT-1-y)
    d = min(a, b)
    t = b if a < b else a
    # Echoing chain of hooked eyes between doubled selvedges.
    if d < 5:
        return (NIGHT, GILT, WOAD, WOAD, NIGHT)[d]
    if d<19:
        knot = abs(t%16-8)+abs(d-11)
        if knot<3:
            return IVORY
        if knot in (4, 5):
            return GILT
        if knot==8:
            return NIGHT
        return TERRACOTTA
    if d<25:
        return (NIGHT, IVORY, GILT, NIGHT, WOAD, NIGHT)[d-19]
    u, v = 79-a, 159-b
    if variant==1:
        return shuttle(u, v)
    if variant==2:
        return compass(u, v)
    w = min(v, abs(v-92))
    # Three stepped lozenges. Small seed pods inside, star-points outside.
    lozenge = u//2*2+w//2*2
    if lozenge<6:
        return IVORY
    if lozenge<13:
        return NIGHT if min(u, w)>1 else GILT
    if lozenge<23:
        return TERRACOTTA
    if lozenge<32:
        return IVORY if lozenge==30 or min(u, w)<5 else GILT
    if lozenge<39:
        return NIGHT if abs(u-w)>7 else TERRACOTTA
    if lozenge<45:
        return GILT
    # Small cross-stitches between the centres and clover on each side.
    k = abs(u-41)+abs(w-29)
    if k<4:
        return IVORY
    if k<11:
        return TERRACOTTA if k%3 or k<8 else GILT
    if (u%17 < 3 and w%13 < 6) or (u%17<6 and 2<w%13<4):
        return MAUVE
    return WOAD


def pattern(path):
    cloth = bytearray()
    rng = Random(2959)
    for variant in range(3):
        for y in range(WEFT):
            tension = rng.uniform(.925, 1.)
            for x in range(WARP):
                yarn = THREADS[pick(x, y, variant)]
                k = tension*rng.uniform(.913, 1.045)
                cloth.extend(round(dye*k) for dye in yarn)
    path.write_bytes(cloth)
