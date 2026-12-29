# SPDX-License-Identifier: GPL-3.0-or-later
"""The old flight desk faces the pilot. Positive X runs along the desk to
the right, Z points towards the pilot, Y is height above the wooden deck.
The compiler applies this change of coordinates exactly once.
"""
from joinery import *

DESK = (18.807,0,1.40)
AXLE = (-2.762,4.427,1.038)
CARD = (-1.077,1.824,.365)
VIOLET, INDIGO, PEACH = 'b9a3ff','373267','ffb468'
CORAL, SCARLET, COAL = 'ff7553','c54f35','34324a'
AQUA, SEA, MIST = '73ebe5','178199','b2e6e5'
CITRUS, BONE, NIGHT = 'ffca66','fff4ca','111b2c'
TINT = {'prism':VIOLET,'cinder':PEACH,'sounding':AQUA}


def lug(a,b,w,d,c=GOLD,mat=ALLOY):
    beam(a,b,w,d,c,mat,0)


def rivet(p,r=.023,c=GOLD):
    disc(p,r,c,ALLOY,r*.68,8)


def race(p,r,w,d,c,mat=ALLOY,n=32):
    """Annular retaining strip opened through the centre."""
    with place(p,pitch(pi/2)):
        ring(r,[(-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2)],c,mat,n)


def arc(p,r,a,b,steps):
    return [add(p,(r*cos(t),r*sin(t),0)) for t in (a+(b-a)*i/steps for i in range(steps+1))]


def sheet(a,b,d,e,normal,c,mat):
    m=meshes[mat]
    m.quad(*[m.vertex(p,norm(normal),c,p[0],p[2]) for p in (a,b,d,e)])


def roundel(p,r,tone):
    disc(p,r,BRONZE,ALLOY,.032,16)
    disc(add(p,(0,0,.008)),r*.81,GOLD,ALLOY,.024,16)
    disc(add(p,(0,0,.014)),r*.54,tone,LIT,.034,12)
