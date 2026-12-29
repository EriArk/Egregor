# SPDX-License-Identifier: GPL-3.0-or-later
"""Civic rainworks in metres. Echo Orchard carving tools and Lantern rings."""
from array import array
from contextlib import contextmanager
import forge
from mill import *

# Echo Orchard slots 0..8 and Lantern glass, paving and lamps 9..11.
COAT, STONE, WEAVE = 12, 14, 15
CANOPY, PETALS, PRODUCE, REEDS = 16, 17, 18, 19
POOL, RIVER, SPRAY, GLINT = 20, 21, 22, 23
WITNESS, SAMPLE, FLOAT = 24, 25, 26
BYPASS, MAIN, OBSERVED = 29, 30, 31
SLOTS = 32
MOSS, WATER = "3d796a", "4fe5da"
ROSE, TILE, CINNABAR = "ed825e", "307b78", "b14636"
OAK, LARCH, CEDAR = "a3603a", "c18254", "73412c"
INK, TAR, SHALE, ASH = "162439", "322b34", "425266", "88837c"
BONE, WHITE, CREAM = "f4dfbb", "fff8eb", "fff0bc"
MINT, SULPHUR, CLEAR = "92ffe9", "ffc758", "a1ebff"
PATINA, PIPE, GOLD = "206f6c", "d6844d", "f6bf6e"
DOOR, BOOK, VALVE, GARDEN = (0,7),(-5.85,1.05),(5.85,-.65),(-.55,-6.7)
# Public walk edges. The two machines sit just behind the side coping.
BACK = -8.50
RECORDS, SERVICE = (-8.87,0,1.05),(8.87,0,-.65)
# Socket for the sample dial and secondary pump flywheel, in cabinet space.
DIAL, PUMP = (.955,1.908,.796),(-.57,1.624,.794)


class Surface(Mesh):
    def __init__(self):
        super().__init__()
        self.link = array('f')

    def vertex(self,p,n,c,u,v,a=255):
        self.link.extend(socket_data)
        return super().vertex(p,n,c,u,v,a)


socket_data = (0.,0.)


@contextmanager
def data(x,y):
    global socket_data
    old = socket_data
    socket_data = (x,y)
    try:
        yield
    finally:
        socket_data = old


@contextmanager
def sprout(p,group,amount=1.):
    """A cluster folds around its physical attachment. Stem tips never float."""
    m = meshes[group]
    origin = add(forge.T,xv(forge.M,p))
    start = len(m.uv)
    with data(origin[2],amount):
        yield
    m.uv[start:] = array('f',origin[:2])*((len(m.uv)-start)//2)


def timber(p,d,c=OAK,mat=WOOD,r=0):
    box(p,d,c,mat,r)


def rod(a,b,d,c=PIPE,mat=ALLOY,z=None):
    beam(a,b,d,z or d,c,mat,0)


def plane(points,face,c,mat,tints=(.82,.96,1.,.86),uv=None):
    a,b,d,e=points
    m=meshes[mat]
    n=norm(cross(sub(b,a),sub(d,a)))
    if dot(n,face)<0:
        n=scale(n,-1.)
    if uv is None:
        uv=((0,0),(0,1),(1,1),(1,0))
    m.quad(*[m.vertex(p,n,shade(c,f),*tex) for p,f,tex in zip(points,tints,uv)])


def sphere8(p,r,h,c,mat=PLAIN,bend=(.0,.0,.0),n=5):
    """Two conic surfaces meeting at a pentagonal equator."""
    m=meshes[mat]
    k=m.vertex(add(madd(p,Y,h),bend),Y,shade(c,1.16),0.,0.)
    j=m.vertex(sub(madd(p,Y,-h),bend),scale(Y,-1),shade(c,.48),0.,1.)
    edges=[]
    for i in range(n):
        d=(sin(i*tau/n),0,cos(i*tau/n))
        edges.append(m.vertex(madd(p,d,r),norm(madd(d,Y,.19)),c,i/n,.5))
    for i in range(n):
        m.tri(k,edges[i-1],edges[i])
        m.tri(j,edges[i],edges[i-1])


def rim_z(p,r,w,d,c=GOLD,mat=ALLOY,n=16):
    with place(p,pitch(pi*.5)):
        race(O,r,w,d,c,mat,n)


def stud(p,r=.035,c=GOLD,mat=ALLOY):
    disc(p,r,c,mat,r*.65,6)


def pipe(path,r=.115,c=PIPE,n=7,joints=()):
    tube(path,r,c,ALLOY,n)
    for k in joints:
        mid=path[k]
        along=norm(sub(path[min(k+1,len(path)-1)],path[max(0,k-1)]))
        cyl(madd(mid,along,-r*.55),madd(mid,along,r*.55),r*1.31,GOLD,ALLOY,n)


def vase(p,h,r,c=PATINA,n=8,lip=True):
    turn(p,[(0,r*.66),(.11*h,r*.77),(.82*h,r),(.94*h,r*.92),(h,r)],c,POT,n)
    if lip:
        stripe(madd(p,Y,.83*h),r*1.023,h*.098,BONE,CANVAS,n)
        cyl(madd(p,Y,.98*h),madd(p,Y,1.01*h),r*.83,TAR,PLAIN,n)


def crown(p,magnitude=1.,colour=CREAM,mat=LIT):
    """Raised spiral of waves and the drop above a vertical brass staff."""
    r=magnitude
    with place(p):
        rod((0,-.355*r,-.06*r),(0,.388*r,-.06*r),.057*r,GOLD)
        for j in range(2):
            path=[((k/5-1)*.335*r,(.058*sin(k*pi*.2)+j*.159-.192)*r,.0) for k in range(11)]
            tube(path,.032*r,colour,mat,4)
        sphere8((0,.241*r,.0),.103*r,.171*r,colour,mat,n=6)


def belfry(p,r,c=PIPE,n=8):
    with place(p):
        turn(O,[(0,1.09*r),(.28*r,1.18*r),(.52*r,.9*r),(1.66*r,.34*r),(1.73*r,.13*r)],c,ALLOY,n)
        stripe((0,.18*r,0),1.211*r,.141*r,GOLD,ALLOY,n)
        sphere8((0,-.232*r,0),.355*r,.67*r,CREAM,LIT)
