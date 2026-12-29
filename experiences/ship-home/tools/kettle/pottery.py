# SPDX-License-Identifier: GPL-3.0-or-later
"""Shared pottery, cutlery and foliage. Reuse the original wharf forge.
All dimensions are in metres. Each prop rests on y=0 in its own workspace.
"""
from array import array
from collections import namedtuple
from math import pi, sin, cos, tau
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "pier03" / "wharf"))
import forge as f

# Four low bits select pigment and surface, four high bits select motion.
WOOD, BRASS, LACQUER, LINEN, LAMP, LEAF, RUSH, CLAY, GLAZE = range(9)
BREAD, FRUIT, CHAR, TEA, SIGNATURE, CITRUS, PAINT = range(9, 16)
LID, CRANK, NEEDLE, PETAL, VALVE, FRUIT_TRAY, LEAF_TRAY, BERRY_TRAY, SERVER, CUP, THREAD = (
    k*16 for k in range(1, 12))
GOLD, HONEY, COPPER, BRONZE = "ffcd6e", "f29c35", "c96942", "94512f"
BLACK, INK, CREAM, MILK = "252337", "233b50", "fff0ce", "ffe2a0"
PLUM, RED, JADE, ROPE = "833458", "ef5543", "24b397", "f3c17a"
MOSS, GREEN, PALE, WINE = "21755b", "81c84c", "c2ee71", "a42d41"
DARK, OAK, BARK = "582b28", "bb6a37", "79402c"
SIGNS = ("ffb42f", "66e581", "fa4964")

# The same pair of glaze and painted accent recurs on the hob and plates.
Ware = namedtuple("Ware", "body lip accent cloth thread fruit shoot berry")
PALETTES = {
    "orchard": Ware("bf3543","166866","f7bf4c","238678","f4c773","f6bd47","60b959","dc253d"),
    "autumn":  Ware("da6331","693047","ffbc39","953654","e9a634","e14e32","df6626","db5534"),
    "reed":    Ware("118e7b","204d57","bde95e","39776c","f4bd50","ffc060","78d368","e83b5d"),
    "prism":   Ware("358bcb","443766","6dffeb","503888","8fe7ef","7fe3ef","94d7ce","5961dc"),
    "fen":     Ware("564280","0d696e","8ce5ce","285a63","9dd785","a45bb1","a3d151","ff9d37"),
    "steppe":  Ware("e5a144","25568a","67c5e5","204f81","ffc560","ff9a36","edbd61","fd8219"),
    "ember":   Ware("8a383d","302c44","ff8a30","6f2e43","ff7e42","8f425b","de8448","af2738"),
}


def tint(a, b, t):
    c = f.mix(f.rgb(a) if isinstance(a, str) else a, f.rgb(b) if isinstance(b, str) else b, t)
    return tuple(round(x) for x in c)


def curved(points, steps=3):
    """Cubic centreline, interpolating every handle and spout knot."""
    curve = []
    for i in range(len(points)-1):
        a, b, c, d = points[max(0, i-1)], points[i], points[i+1], points[min(i+2, len(points)-1)]
        for j in range(steps):
            t = j/steps
            tangent = f.sub(f.scale(f.sub(c,a),1.-t), f.scale(f.sub(d,b),t))
            curve.append(f.madd(f.mix(b,c,t*t*(3.-2*t)), tangent, .5*t*(1.-t)))
    return curve + [points[-1]]


def band(pos, radius, height, color, mat=BRASS, sides=24, squash=1.):
    f.turn(pos, [(0., radius), (height, radius)], color, mat, sides, sc=(1.,squash))


def pin(pos, r, color, mat=BRASS, n=10, depth=.004):
    f.cyl(pos, f.add(pos, (0, 0, depth)), r, color, mat, n)


def ellipse(p, radius, width, color, mat=BRASS, n=24, squash=1., cuts=5):
    pts = [f.add(p, (radius*cos(j*tau/n),0,squash*radius*sin(j*tau/n))) for j in range(n+1)]
    f.tube(pts, width, color, mat, cuts, closed=True)


def leaf(root, end, width, color, mat=LEAF, arch=.11, axis=f.X, vein=False, curve=.0):
    """Folded blades, with a ridge, a tucked tip and two different faces."""
    v = f.sub(end,root)
    length = f.length(v)
    z = f.norm(v)
    y = f.norm(f.cross(z,axis))
    x = f.cross(y,z)
    m = f.meshes[mat]
    last = []
    spine = []
    normal = f.norm(f.add(y, f.scale(z,-arch)))
    for t in (0., .24, .56, .82, 1.):
        shape = .016+sin(t*pi)**.71
        tip = f.madd(f.madd(f.mix(root,end,t),y,length*arch*sin(t*pi)), x,width*curve*shape)
        spine.append(tip)
        row = []
        for s in (-1,0,1):
            edge = f.madd(f.madd(tip,x,s*shape*width), y,-abs(s)*width*.26*shape)
            n = f.norm(f.madd(normal,x,.33*s))
            row.append(m.vertex(edge,n,f.shade(color,(.86+.20*t)*(1.-.12*s)),t,s*.5+.5))
        if last:
            m.connect(last,row)
        last = row
    if vein:
        f.tube(spine,[width*k for k in (.063,.062,.05,.035,.007)],
               tint(color,CREAM,.56),mat,4)


def flower(p, scale, color, center=HONEY, count=5, mat=LEAF):
    with f.place(p):
        for i in range(count):
            with f.place(f.O, f.yaw(tau*i/count)):
                f.ell((0,.13*scale,.52*scale),(.31*scale,.19*scale,.51*scale),
                      color,mat,6,3,.26)
        f.ell((0,.31*scale,0),(.33*scale,.22*scale,.33*scale),center,mat,7,3,.18)


def fluted(p, profile, color, mat, lobes, fullness, turn=0., sides=36, squash=1.):
    """Hand-thrown, closed profile. Twist the ribs from foot to lip."""
    m = f.meshes[mat]
    pts = []
    for i,(y,r,shade) in enumerate(profile):
        row = []
        for j in range(sides):
            a = tau*j/sides
            flute = .5+.5*cos(lobes*a+turn*i)
            wide = max(.0001, r*(1.-fullness*flute))
            row.append(f.add(p,(wide*cos(a),y,wide*sin(a)*squash)))
        pts.append(row)
    last = []
    for i, row in enumerate(pts):
        ring = []
        t = i/(len(pts)-1)
        for j,q in enumerate(row):
            a = tau*j/sides
            du = f.sub(pts[min(i+1,len(pts)-1)][j], pts[max(i-1,0)][j])
            dv = f.sub(row[(j+1)%sides],row[j-1])
            n = f.norm(f.cross(du,dv))
            if f.dot(n,n)<.5:
                n = (0.,-1. if i==0 else 1.,0.)
            c = f.shade(color,profile[i][2]*(.944-.056*cos(lobes*a+turn*i)))
            ring.append(m.vertex(q, n, c, t, j/sides))
        ring.append(ring[0])
        if last:
            m.connect(last,ring)
        last = ring


def plate(pos, radius, color, edge, squash=1., sides=24, mark=0):
    """Recessed bowl, thrown foot, dark underglaze and gold pinstripe.
    The serving surface is at 0.095 times the nominal outer radius.
    """
    profile = [(0., .67,.52), (.047,.71,.67), (.096,.92,.78), (.151,1.,.9),
               (.181,.993,1.), (.189,.94,1.), (.114,.795,1.), (.095,.647,.91)]
    f.turn(pos, [(h*radius,r*radius,k) for h,r,k in profile], color, GLAZE, sides,
           sc=(1.,squash))
    ellipse(f.add(pos,(0,.183*radius,0)),.953*radius,.034*radius,
            edge,mark+LACQUER,sides,squash)
    ellipse(f.add(pos,(0,.162*radius,0)),.987*radius,.011*radius,
            GOLD,BRASS,sides,squash,4)


def cup(p, r, h, col, border, fill=False, mark=0):
    f.turn(p, [(0,r*.61,.54),(h*.12,r*.62,.71),(h*.19,r*.77,.8),
               (h*.66,r,.98),(h,r*.98,1.),(h,r*.86,1.),
               (h*.76,r*.83,.72),(h*.24,r*.56,.5)], col, GLAZE+mark, 20)
    for line,rad,ink in ((.96,.97,border),(.17,.74,GOLD)):
        f.hoop(f.add(p,(0,line*h,0)),rad*r,r*.051,ink,mark+BRASS,20,4)
    if fill:
        band(f.add(p,(0,.78*h,0)),r*.86,.045*h,fill,mark+TEA,18)


def whisk(p, angle, color=GOLD):
    # A spoon with a bowl pressed flat, a rolled lip and a pierced tail.
    with f.place(p,f.yaw(angle)):
        f.tube([(0,.011,-.089),(0,.015,-.064),(.004,.013,.026),(0,.01,.07)],
               [.009,.006,.004,.007],color,BRASS,6)
        f.ell((0,.01,.079),(.024,.008,.034),color,BRASS,10,4,.17)
        f.ell((0,.016,.079),(.016,.003,.026),COPPER,BRASS,8,3)
        f.hoop((0,.011,-.095),.01,.0034,color,BRASS,9,4)


def collect(folder, name, draw, *args):
    f.rand.seed("Kettle/77/"+name)
    groups = [f.Mesh() for _ in range(16*12)]
    with f.batch(groups):
        draw(*args)
    combined = f.Mesh()
    for tag, piece in enumerate(groups):
        if not piece.idx:
            continue
        count = len(piece.pos)//3
        base = len(combined.pos)//3
        combined.idx.extend(i+base for i in piece.idx)
        combined.pos.extend(piece.pos)
        combined.nrm.extend(piece.nrm)
        combined.uv.extend(piece.uv)
        for j in range(count):
            p = 3*j
            n = f.norm(piece.nrm[p:p+3])
            if f.dot(n,n)<.99:
                raise ValueError((name, tag, piece.pos[p:p+3], "zero normal"))
            combined.nrm[(base+j)*3:(base+j+1)*3] = array('f', n)
            # Hand-painted occlusion in the rings near the work surface.
            h = piece.pos[p+1]
            occlusion = (.79+.21*f.smooth(0.,.052,h))*(.94+.06*n[1])
            rgb = piece.col[4*j:4*j+3]
            combined.col.extend((rgb[0]*occlusion, rgb[1]*occlusion,
                                 rgb[2]*occlusion, tag/255.))
    f.save(folder/(name+".bin"), [[combined]])
