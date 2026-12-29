# SPDX-License-Identifier: GPL-3.0-or-later
"""Generate the three hand-authored silhouettes of each reusable casting."""
import struct
import sys
from array import array
from math import hypot, isfinite
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(TOOLS / folder) for folder in
                ("frontier_crown", "anchorages", "lantern", "pier03/wharf")]
from rig import AXLE_Z, HEAVE, REVERSE_Y, SHUTTLE, SPIN_X, SPIN_Y, Mesh, batch, rand
import mooring
import workshops
import shipments


def bounds(pos, mode, uv):
    """Axis-aligned envelope of the full motion, not just rest vertices."""
    lo = list(pos)
    hi = list(pos)
    if mode in (SPIN_X, SPIN_Y, REVERSE_Y, AXLE_Z):
        i, j = {SPIN_X: (1, 2), SPIN_Y: (0, 2), REVERSE_Y: (0, 2), AXLE_Z: (0, 1)}[mode]
        r = hypot(pos[i]-uv[0], pos[j]-uv[1])
        lo[i], hi[i] = uv[0]-r, uv[0]+r
        lo[j], hi[j] = uv[1]-r, uv[1]+r
    elif mode in (SHUTTLE, HEAVE):
        axis = 2 if mode == SHUTTLE else 1
        lo[axis] -= abs(uv[0])
        hi[axis] += abs(uv[0])
    else:
        assert mode == 0
    return lo, hi


def write_level(stream, build, level, low, high):
    groups = [Mesh() for _ in range(REVERSE_Y + 16)]
    with batch(groups):
        build(level)
    pos, normals, colours, shafts = (array("f") for _ in range(4))
    order = array("I")
    for finish, src in enumerate(groups):
        if not src.idx:
            continue
        base = len(pos)//3
        order.extend(j+base for j in src.idx)
        pos.extend(src.pos)
        normals.extend(src.nrm)
        mode = finish & ~15
        for j in range(len(src.pos)//3):
            colours.extend(src.col[j*4:j*4+3])
            colours.append(finish/255.)
            pivot = src.uv[j*2:j*2+2] if mode else (0., 0.)
            shafts.extend(pivot)
            point = src.pos[j*3:j*3+3]
            lo, hi = bounds(point, mode, pivot)
            for k in range(3):
                low[k] = min(low[k], lo[k])
                high[k] = max(high[k], hi[k])
    assert order and len(order)%3 == 0 and all(isfinite(x) for x in pos)
    stream.write(struct.pack("<II", len(pos)//3, len(order)))
    for buf in (pos, normals, colours, shafts, order):
        if sys.byteorder != "little":
            buf.byteswap()
        buf.tofile(stream)


if __name__ == "__main__":
    out = Path(sys.argv[1])
    parts = {fn.__name__: fn for m in (mooring, workshops, shipments) for fn in m.PARTS}
    for key in sys.argv[2:] or parts:
        low, high = [1e6]*3, [-1e6]*3
        with (out/(key+".bin")).open("wb") as dst:
            for level in range(3):
                rand.seed("Keel/1/"+key)
                write_level(dst, parts[key], level, low, high)
            dst.write(struct.pack("<6f", *low, *high))
