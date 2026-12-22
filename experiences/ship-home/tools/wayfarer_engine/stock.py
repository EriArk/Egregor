# SPDX-License-Identifier: GPL-3.0-or-later
"""Shared mill tooling. X runs across a panel and +Z faces its operator."""
from math import cos, sin, pi
from foundry import (
    ALLOY, ENAMEL, LIGHT, O, Z, add, basis, box, cyl, hoop, madd, meshes, mix,
    norm, pitch, place, rounded, sub, tube, turn,
)

SEAL = "14232a"
RUBBER = "23282c"
INK = "25383c"
DARK = "133137"
TEAL = "1c5657"
VERDE = "227471"
IRON = "514e49"
STEEL = "888983"
LIP = "cbbea4"
BAND = "b58147"
BRONZE = "986540"
PAPER = "ecdaba"
CABLE = "a5412e"
RED = "c24f2a"
TAN = "b97242"
MINT = "8affdc"
IVORY = "ffdb9a"
BLUE = "7bcfea"


def face(p, d, c, mat=ENAMEL, r=.05, b=.01, n=3):
    with place(p, pitch(pi*.5)):
        rounded(O, (d[0],d[2],d[1]), c, mat, r, b, n)


def bezel(p, w, h, r, wire, c=STEEL, mat=ALLOY, n=4, sides=6):
    points=[]
    for i,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for j in range(n+1):
            a=(i+j/n)*pi*.5
            points.append(add(p,(sx*(w*.5-r)+r*cos(a),sy*(h*.5-r)+r*sin(a),0)))
    tube(points+[points[0]], wire, c, mat, sides, closed=True)


def rim(p, radius, wire, c, mat=ALLOY, n=22, sides=5):
    with place(p,pitch(pi*.5)):
        hoop(O,radius,wire,c,mat,n,sides)


def button(p, radius, depth, c, mat=ALLOY, n=12):
    cyl(p,madd(p,Z,depth),radius,c,mat,n)


def screw(p, radius=.013, tint=STEEL):
    button(p,radius,radius*.42,tint,ALLOY,6)
    box(madd(p,Z,radius*.44),(radius*1.2,radius*.32,.0018),SEAL,ALLOY,0)


def line(points, thickness, tint=IRON, mat=ALLOY, corners=.03, sides=8):
    """Straight runs and small tangent bends on each manifold."""
    pts=[points[0]]
    for a,b,c in zip(points,points[1:],points[2:]):
        x=madd(b,norm(sub(a,b)),corners)
        y=madd(b,norm(sub(c,b)),corners)
        for t in (0.,.25,.5,.75,1.):
            pts.append(mix(mix(x,b,t),mix(b,y,t),t))
    pts.append(points[-1])
    tube(pts,thickness,tint,mat,sides)


def ferrule(p, axis, r, h, col=STEEL, n=14):
    with place(p,basis(axis)):
        turn(O,[(-h*.5,r*.98),(-h*.42,r),(h*.42,r),(h*.5,r*.98)],col,ALLOY,n)


def lamp(p, w=.2, h=.042, tint=IVORY):
    face(p,(w+.034,h+.034,.022),SEAL,ENAMEL,h*.48,.006,2)
    face(madd(p,Z,.012),(w,h,.016),tint,LIGHT,h*.46,.007,2)


def grille(p,w,h,count=5):
    with place(p):
        face(O,(w,h,.03),SEAL,ENAMEL,min(w,h)*.14,.009,3)
        bezel((0,0,.012),w,h,min(w,h)*.14,.009,STEEL)
        for i in range(count):
            y=h*.78*((i+.5)/count-.5)
            with place((0,y,.021),pitch(.31)):
                box(O,(w-.048,h*.36/count,.026),IRON,ALLOY,.003)


def polygon(points, normal, tint, mat=ENAMEL):
    mesh=meshes[mat]
    ids=[mesh.vertex(p,normal,tint,p[0]+p[2],p[1]) for p in points]
    for j in range(1,len(ids)-1):
        mesh.tri(ids[0],ids[j],ids[j+1])


def sticker(p,r,sky,far,land):
    """A postage-stamp sized keepsake from the floating islands."""
    with place(p):
        button(O,r,.005,sky,ENAMEL,20)
        for x,y,width,height in [(-.37,-.30,.44,.53),(.10,-.32,.64,.81),(.51,-.33,.33,.39)]:
            polygon([(r*(x-width),y*r,.006),(r*x,r*(y+height),.006),
                     (r*(x+width),y*r,.006)],Z,far)
        polygon([(r*x,r*y,.007) for x,y in
                 [(-.89,-.29),(-.58,-.74),(0,-.94),(.60,-.73),(.89,-.29)]],Z,land)
        button((-.45*r,.46*r,.006),r*.16,.002,PAPER,ENAMEL,10)
        rim((0,0,.005),r,.007,LIP,ALLOY,20,4)
