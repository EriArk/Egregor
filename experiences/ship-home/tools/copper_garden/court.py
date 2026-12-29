# SPDX-License-Identifier: GPL-3.0-or-later
"""Paved collector court, sheltered return gate and open irrigation beds."""
from atelier import *


def paving():
    # The covered rills are flush inlays in the pavement shader.
    # The four contact crescents sit at the exact centres of the feet.
    timber((0,-.36,1.41),(15.46,.72,19.98),WHITE,FLOOR)
    for s in SIDES:
        for x in (2.76,6.98):
            timber((x*s,.002,1.34),(.038,.004,19.72),GOLD,ALLOY)
        for i in range(6):
            at=(s*2.76,.008,-6.65+i*3.2)
            race(at,.125,.061,.009,PIPE,ALLOY,8)
            cyl(at,madd(at,Y,.014),.071,CREAM,LIT,6)
    for (x,z),angle in zip([DOOR,BOOK,VALVE,GARDEN],[pi,pi/2,-pi/2,0.]):
        with place((x,.009,z),yaw(angle)):
            # A section of the ripple points to the object, with a
            # curved gap on the side from which a visitor approaches.
            race(O,.864,.161,.012,PATINA,ENAMEL,18,4.29,pi-2.145)
            race(O,.932,.042,.016,GOLD,LIT,18,4.29,pi-2.145)
            for j in range(-3,4):
                a=j*.493
                p=(sin(a)*.678,.0,-cos(a)*.678)
                cyl(p,madd(p,Y,.012),.096 if not j else .073,CREAM,LIT,6)
            plane([(-.179,.013,-.291),(0,.013,-.531),(.179,.013,-.291),(0,.013,-.184)],Y,CREAM,LIT)
    # Slender brass thresholds break the repeated tiles at the gate.
    for z in (8.41,9.49):
        timber((0,.002,z),(8.37,.004,.049),GOLD,ALLOY)
    for s in SIDES:
        for i in range(5):
            timber((s*(1.22+i*.613),.003,8.93),(.533,.008,.847),OAK if i%2 else LARCH,WOOD)


def beds():
    # Long stone tanks hidden behind a rounded stone lip. Their exposed
    # soil and live feed both turn the corner into the stepped orchard.
    for s,offset in [(-1,RECORDS[2]),(1,SERVICE[2])]:
        x=8.89*s
        for i,(a,b) in enumerate([(BACK-.7,offset-3.39),(offset+3.39,11.53)]):
            z=(a+b)*.5
            span=b-a
            timber((s*9.54,.381,z),(3.79,.762,span),SHALE,STONE)
            timber((x,.727,z),(2.14,.21,span-.167),TAR,PLAIN)
            timber((s*7.697,.831,z),(.267,.263,span),BONE,STONE,.031)
            timber((s*7.637,.563,z),(.156,.059,span),PIPE,ALLOY)
            timber((s*10.52,1.194,z),(.42,1.113,span),OAK,WOOD)
            timber((s*10.52,1.763,z),(.51,.166,span),LARCH,WOOD)
            n=round(span/1.426)
            for j in range(n):
                u=a+(j+.5)*span/n
                timber((s*7.635,.327,u),(.158,.418,span/n-.07),CEDAR,WOOD)
                timber((s*7.592,.33,u),(.069,.322,span/n-.164),LARCH,WOOD)
                timber((s*7.623,.702,a+j*span/n),(.126,.21,.078),GOLD,ALLOY)
                timber((s*10.57,1.22,u),(.491,1.19,.15),SHALE,STONE)
            # Return hose and the paired keepers below the outward scupper.
            pipe([(s*8.046,.917,a),(s*8.046,.917,z),(s*8.046,.917,b)],.086,PIPE,6,(1,))
            for j in range(2):
                u=a+.433 if not j else b-.433
                timber((s*8.17,.861,u),(.95,.117,.144),PIPE,ALLOY)
            for j in range(3):
                u=a+(j+.37)*(span-.25)/3.
                vase((s*9.202,.83,u),.475+.37*sin(j*.95+i),.588,
                     [TILE,ROSE,PATINA][(j+i)%3],7)
        # Side bed continues up under the cabinet.
        timber((s*8.994,.332,offset),(2.579,.664,6.763),SHALE,STONE)
        # Cliff and drainage channel wrap behind the wings.
        for j in range(7):
            z=-9.6+3.22*j
            h=1.6+1.8*(1.+cos(j*1.513+s*.36))
            turn((s*11.815,-.35,z),[(0,2.164),(h*.73,2.139),(h,.987)],
                 shade(SHALE,.81+.08*(j%4)),STONE,6,True,(.66,1.06))
            if j%2:
                timber((s*11.524,.64,z),(.511,2.336,3.31),MOSS,ENAMEL)


def entrance():
    # The camera can back through the tall central arch.
    for s in SIDES:
        x=s*3.309
        p=(x,0,10.71)
        timber((5.593*s,1.03,11.462),(4.74,2.06,.314),OAK,WOOD)
        timber((5.593*s,2.095,11.462),(4.74,.162,.396),BONE,STONE)
        for j in range(3):
            px=s*(4.091+1.318*j)
            timber((px,1.12,11.271),(.173,2.239,.229),CEDAR,WOOD)
            timber((px+.587*s,1.04,11.288),(1.01,1.48,.096),PATINA,COAT)
        turn(p,[(0,.483),(.87,.461),(1.08,.273),(4.404,.271),(4.651,.369)],PIPE,ALLOY,8)
        for y in [.24,.872,4.207]:
            stripe((x,y,10.71),.505 if y<1. else .317,.129,GOLD,ALLOY,8)
        timber((x,3.978,10.018),(.21,.259,1.108),CEDAR)
        rod((x,3.484,10.568),(x,4.085,9.861),.146,OAK,WOOD)
        rod((x,3.92,9.61),(x,3.45,9.61),.035)
        lantern((x,3.191,9.61),.199,CREAM,1)
        for z in [10.35,11.103]:
            rod((s*3.349,3.44,z),(s*1.83,4.868,z),.232,CEDAR,WOOD)
    arch=[(3.303*cos(pi*i/16),4.532+1.448*sin(pi*i/16),10.71) for i in range(17)]
    tube(arch,.274,PATINA,ENAMEL,8)
    for d in SIDES:
        tube([madd(p,Z,d*.237) for p in arch],.079,GOLD,ALLOY,6)
    rod((-3.923,4.729,10.714),(3.923,4.729,10.714),.422,OAK,WOOD,.592)
    rod((-3.836,4.737,10.419),(3.836,4.737,10.419),.093,PIPE)
    belfry((0,4.457,10.7),.397)
    with place((0,5.386,10.271),yaw(pi)):
        disc((0,0,-.006),.614,TILE,COAT,.162,14)
        rim_z(O,.591,.072,.091)
        crown((0,0,.11),1.227)
    # Paired closed threshold leaves mark the physical end of the walk.
    for s in SIDES:
        timber((s*1.568,.472,11.475),(3.121,.944,.279),CEDAR,WOOD)
        timber((s*1.568,.922,11.464),(3.13,.134,.307),GOLD,ALLOY)
        for j in range(3):
            timber((s*(.605+j*.94),.486,11.318),(.862,.661,.089),TILE,COAT)
            timber((s*(.605+j*.94),.486,11.262),(.723,.041,.03),MINT,LIT)


def build():
    paving()
    beds()
    entrance()
