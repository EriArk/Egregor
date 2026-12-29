# SPDX-License-Identifier: GPL-3.0-or-later
"""A riveted heat exchanger and a barrel-roofed enamel shop."""
from market import *


def flue(u,z,r,h,lod):
    with place((u,2.23,z)):
        n=[12,8,6][lod]
        turn(O,[(.0,r*1.38),(.69*h,r),(.78*h,r*1.25),(.88*h,r*1.78),(h,r*1.76)],
             COPPER,ALLOY,n)
        cyl((0,h-.17,0),(0,h+.014,0),r*1.35,TAR,ENAMEL,n)
        if lod<2:
            stripe((0,h-.039,0),r*1.85,.099,GOLD,ALLOY,n)
            stripe((0,h*.683,0),r*1.177,.102,STEEL,ALLOY,n)
            stripe((0,h*.821,0),r*1.56,.126,HEAT,LIT,n)


HEAT="ff853b"


def heater(lod):
    # Broad copper reservoir with a covered inspection drum above.
    n=(18,10,7)[lod]
    with place((-3.337,2.23,-.09)):
        turn(O,[(0.,1.134),(.19,1.198),(.57,1.1),(1.39,1.1),(1.63,.89),(1.83,.53)],SALT,HULL,n)
        for y,r in [(.243,1.197),(1.271,1.144),(1.48,1.07)]:
            stripe((0,y,.0),r,.099,GOLD,ALLOY,n)
        cyl((0,1.732,0),(0,2.312,0),.58,TAR,ALLOY,n)
        if lod<2:
            for y in [1.91,2.034,2.166]:
                stripe((0,y,0),.599,.073,HEAT,LIT,n)
            for j in range(n):
                with place(O,yaw(j*tau/n)):
                    box((0,.786,1.091),(.083,.895,.07),BRONZE,ALLOY,0)
                    box((0,2.018,.605),(.054,.485,.073),COPPER,ALLOY,0)
        turn(O,[(2.239,.822),(2.347,.782),(2.626,.306),(2.717,.133)],COPPER,ALLOY,n)
        stripe((.0,2.282,.0),.836,.074,GOLD,ALLOY,n)
        lantern((0,2.859,0),.13,LAMP,lod)
        if not lod:
            with place((0,.817,1.122)):
                disc(O,.426,BRONZE,ALLOY,.078,14)
                disc((0,0,.044),.374,SHADE,ENAMEL,.046,14)
                for j in range(5):
                    box((0,(j-2)*.112,.074),(.54-abs(j-2)*.046,.044,.03),HEAT,LIT,0)


def vault(lod):
    n=(12,8,5)[lod]
    rows=[]
    for k in range(n+1):
        a=pi*k/n
        x,y=1.25+3.461*cos(a),2.308+1.413*sin(a)
        rows.append([(x,y,z) for z in [-1.268,1.268]])
    for i,(a,b) in enumerate(zip(rows,rows[1:])):
        panel4([a[0],a[1],b[1],b[0]],Y,SALT if i%3 else COPPER,HULL if i%3 else ALLOY)
        if not lod:
            tube(a,.043,GOLD,ALLOY,5)
        for k in range(2):
            m=meshes[HULL]
            m.tri(*[m.vertex(v,scale(Z,2*k-1),shade(SALT,c),v[0],v[1]) for v,c in zip(
                [(1.25,2.286,a[k][2]),a[k],b[k]],[.63,1.,1.])])
    for k in range(2):
        tube([p[k] for p in rows],.079,GOLD,ALLOY,6)
    flue(3.499,.457,.33,2.386,lod)
    flue(4.193,-.481,.244,1.961,lod)
    if lod<2:
        tube([(3.295,4.38,.51),(2.86,4.38,.51),(2.641,4.11,.51),(2.641,3.36,.51)],.11,GOLD,ALLOY,7)
        for z in [.654,-.654]:
            tube([(-3.11,3.553,z),(-2.28,3.553,z),(-1.731,3.9,z),(1.,3.9,z),
                  (1.4,3.56,z)],.113,BRONZE,ALLOY,8)
            cyl((-1.48,3.9,z),(-1.311,3.9,z),.142,GOLD,ALLOY,7)
    # A spinning exhaust iris faces the deck. The pivot passes through
    # the shell, the rim and the vane carrier, independent of frame rate.
    with place((1.25,2.967,1.277)):
        disc(O,.608,SHADE,ENAMEL,.03,n*2)
        with place((.0,.0,.041),pitch(pi*.5)):
            race(O,.574,.072,.055,GOLD,ALLOY,n*2)
        if lod<2:
            with rotor(SPIN_X,O):
                for j in range(7):
                    with place(O,roll(j*tau/7.)):
                        panel4([(-.041,.04,.029),(-.105,.443,.045),(.106,.508,.045),(.033,.142,.031)],
                               Z,SAFFRON if j%2 else COPPER,ALLOY)
            disc((0,.0,.06),.121,LAMP,LIT,.054,9)
            for s in SIDES:
                for i in range(3):
                    box((s*1.498,.186*(i-1),.021),(1.167-.19*i,.076,.037),HEAT,LIT,0)


def build(lod):
    frame(lod,CEDAR)
    heater(lod)
    vault(lod)
    if lod==2:
        return
    for s in SIDES:
        for j in range(3):
            u=s*(2.631+.66*j)
            stave((u,TOP,.612),.293,.54,lod,[TEAK,COPPER,WINE][j])
            if s<0:
                with place((u,1.432,-.277)):
                    turn(O,[(0,.219),(.093,.224),(.18,.108),(.478,.121)],COPPER,ALLOY,7)
                    cyl((0,.433,0),(0,.515,0),.162,GOLD,ALLOY,7)
            else:
                with place((u,1.764,-.047),pitch(pi*.5)):
                    race(O,.242,.091,.135,BRONZE,ALLOY,10)
                    for a in [0.,pi*.5]:
                        with place(O,yaw(a)):
                            box(O,(.463,.071,.042),GOLD,ALLOY,0)
                post((u,1.73,-.071),(u,1.73,-.99),.065,COPPER,ALLOY)
    bunting((-4.492,2.263,1.18),(-2.167,2.263,1.18),.13,4,.156,lod)
