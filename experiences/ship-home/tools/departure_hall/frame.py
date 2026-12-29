# SPDX-License-Identifier: GPL-3.0-or-later
"""Winter garden parts. X runs from lift to station, Z to the visitor's right."""
import json
from dataclasses import dataclass
from math import atan2
from joinery import *

INK, SLATE, MIDNIGHT = "172336", "37415c", "0c1932"
TEA, PAPER, BRASS, CREAM = "935130", "f5d4a1", "d8934c", "fee8b7"
MINT, PINE, LEAFLET = "97eac1", "25604a", "6abe6a"
HOT, COOL, PALE = "ffb766", "73eef1", "ffead1"
WATER = 12

@dataclass(frozen=True)
class House:
    name: str
    tint: str
    edge: str
    frame: str
    rug: str
    mobile: float
    stations: tuple

# Wall stations give half-width and ridge above a common, level walking surface.
STYLES = {
    "prism": House("prism","bfa0ff","ffbdd7","554584","443963",7.74,
                   ((7.92,10.9),(9.34,12.3),(9.84,13.7),(10.,15.6),
                    (9.84,13.7),(9.34,12.3),(7.92,10.9))),
    "cinder": House("cinder","ffa74d","ff6849","702f24","6b3f33",7.13,
                    ((8.46,9.27),(9.78,10.36),(9.78,10.36),(9.78,11.83),
                     (9.78,10.36),(9.78,10.36),(8.46,9.27))),
    "sounding": House("sounding","5fecde","9fcaf8","175667","164656",7.37,
                      ((6.97,8.37),(8.82,9.86),(9.65,11.2),(9.98,12.21),
                       (9.65,11.82),(8.82,10.25),(6.97,9.08))),
}
BAYS = (-14.8,-10.55,-5.275,0.,5.275,10.55,14.8)


class Blueprint:
    """Write the fitting surfaces and the companion collision/halo schedule."""
    def __init__(self, dst, key):
        self.dst, self.key = pathlib.Path(dst), key
        self.shell, self.boxes, self.lamps = [], [], []
        self.pivot = None
        self.pieces = [Mesh() for _ in range(WATER+1)]
        self.fixture = batch(self.pieces)

    def __enter__(self):
        rand.seed("Egregore/Conservatory/v1/"+self.key)
        self.fixture.__enter__()
        return self

    def __exit__(self, *errors):
        self.fixture.__exit__(*errors)
        if errors[0]:
            return
        count = sum(len(m.pos)//3 for m in self.pieces)
        faces = sum(len(m.idx)//3 for m in self.pieces)
        assert 0 < count < 128000, (self.key,count)
        print(self.key, count, "vertices", faces, "triangles", flush=True)
        save(self.dst/(self.key+".bin"), [self.pieces])
        meta = dict(blocks=self.boxes, lamps=self.lamps, liner=self.shell)
        if self.pivot is not None:
            meta["pivot"] = self.pivot
        (self.dst/(self.key+".json")).write_text(json.dumps(meta,separators=(",",":")))

    def barrier(self, p, size, angle=0.):
        self.boxes.extend((*p,*size,angle))

    def drum(self, p, radius, height):
        self.barrier(p,(radius,height,0.))

    def glass_stop(self, a,b,c,d):
        for p in (a,b,c,c,d,a):
            self.shell.extend(p)

    def glow(self, p, radius, depth, warm=True):
        self.lamps.extend((*p,radius,depth,int(warm)))


def tie(a,b,w,d=None,c=GOLD,m=ALLOY):
    if length(sub(b,a))>.0001:
        beam(a,b,w,w if d is None else d,c,m,0)


def strip(pts, radius, c=GOLD, mat=ALLOY, sides=6):
    tube(pts,radius,c,mat,sides)


def ribbon(p, r, w, h, c=GOLD, mat=ALLOY, n=32):
    with place(p):
        ring(r,[(-w*.5,-h*.5),(w*.5,-h*.5),(w*.5,h*.5),(-w*.5,h*.5)],c,mat,n)


def face(a,b,c,d,normal,tone,finish):
    mesh = meshes[finish]
    quad = zip((a,b,c,d),((0,0),(1,0),(1,1),(0,1)))
    mesh.quad(*[mesh.vertex(p,norm(normal),tone,u,v) for p,(u,v) in quad])


def slice_face(a,b,c,normal,tone,finish):
    mesh = meshes[finish]
    mesh.tri(*[mesh.vertex(p,norm(normal),tone,u,v) for p,(u,v) in
               zip((a,b,c),((0,0),(1,0),(.5,1)))])


def dial_ring(p,r,w,h,c=GOLD,m=ALLOY,n=36):
    with place(p,pitch(pi/2)):
        ribbon(O,r,w,h,c,m,n)


def blade(p,d,spread,bulge,width,tone,tip,mat=LEAF):
    """Tapered botanical or metal leaf with a raised central vein."""
    normal = norm(cross(spread,d))
    mesh = meshes[mat]
    last = []
    for t,f in ((0.,.045),(.26,.77),(.61,1.),(.89,.43),(1.,.018)):
        centre = add(madd(p,d,t),scale(bulge,4*t*(1-t)))
        row = []
        for offset in (-1.,0.,1.):
            pos = madd(centre,spread,f*width*offset)
            if not offset:
                pos = madd(pos,normal,f*width*.36)
            n = norm(madd(normal,spread,offset*.37))
            colour = shade(tip if t>.6 else tone,(1.12 if not offset else .94)*(.71+.29*t))
            row.append(mesh.vertex(pos,n,colour,offset,t))
        if last:
            mesh.connect(last,row)
        last = row


def heart(p, r, hue, a=0.):
    with place(p,roll(a)):
        disc(O,r,BRONZE,ALLOY,.071*r,16)
        disc((0,0,.024*r),r*.84,GOLD,ALLOY,.087*r,16)
        disc((0,0,.064*r),r*.64,hue,LIT,.059*r,16)
