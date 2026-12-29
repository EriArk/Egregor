# SPDX-License-Identifier: GPL-3.0-or-later
"""Join the ten tagged finishes into a single opaque surface per model."""
from array import array
from math import hypot, isfinite, sqrt
from pathlib import Path
import sys
from forge import Mesh, batch, rand
from flora import SPECIES, grow
from beach import HUSK, PUFF, STEM


def footprint(mesh, small):
    """Bound rooted vertices through the steepest allowed tilt and gust."""
    size, ny = (1.083,.885) if small else (1.078,.927)
    sine = sqrt(1.-ny*ny)
    live = heel = 0.
    p = mesh.pos
    for x,y,z,a in zip(p[0::3],p[1::3],p[2::3],mesh.col[3::4]):
        tag = round(a*255.)
        if tag == PUFF:  # detached seed on the wind
            continue
        r = hypot(x,z)
        h = max(0.,y)
        if tag>=STEM:
            # frond.gdshader, unit airflow, |gust| <= 1.34. For contact
            # d*(1-smoothstep(.19,.79,d)) peaks below .30 m.
            r += .108*h*h
            if tag<HUSK:
                r += .30*.32*size*h
        # The smallest possible residual vertical component gives the
        # maximum horizontal reach. Droop can only lower this bound.
        drop = max(0.,abs(y)*ny-r*sine)
        reach = sqrt(r*r+y*y-drop*drop)
        live = max(live,reach*size)
        if y<.014:
            heel = max(heel,reach)
    # Keep a millimetre for surface quantisation.
    assert live+.001 < (.421*size if small else .597)
    assert heel+.001 < (.291 if small else .304)
    return live, heel


def bake(key, small, folder):
    label = key + ("_fall" if small else "")
    parts = [Mesh() for _ in range(PUFF+1)]
    rand.seed("Wrack/1/" + label)
    with batch(parts):
        grow(key, small)
    joined = Mesh()
    for slot, part in enumerate(parts):
        if not part.idx:
            continue
        n = len(part.pos) // 3
        assert n == len(part.nrm)//3 == len(part.col)//4 == len(part.uv)//2
        assert max(part.idx) < n and not len(part.idx)%3
        first = len(joined.pos) // 3
        part.col[3::4] = array("f", [slot/255.])*n
        for dst, src in ((joined.pos,part.pos), (joined.nrm,part.nrm),
                         (joined.col,part.col), (joined.uv,part.uv)):
            assert all(map(isfinite, src))
            dst.extend(src)
        joined.idx.extend(i+first for i in part.idx)
    p = joined.pos
    radius, feet = footprint(joined,small)
    print(f"{label:14} {len(joined.idx)//3:4} tris  y {max(p[1::3]):.3f}  "
          f"moving radius {radius:.3f}  heel {feet:.3f}")
    assert max(p[1::3]) < (.28 if small else .65)
    assert len(joined.idx)//3 <= (400 if small else 1100)
    with (folder/(label+".bin")).open("wb") as out:
        joined.export(out, 1)


if __name__ == "__main__":
    for kind in SPECIES:
        for fragment in (False,True):
            bake(kind,fragment,Path(sys.argv[1]))
