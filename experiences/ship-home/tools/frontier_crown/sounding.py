# SPDX-License-Identifier: GPL-3.0-or-later
"""Sounding. A cold trap on the crown of the three hydrophones.

All intakes are above the rim of the receivers. Return pipes converge
inside the fixed manifold. Its bore clears the existing amber depth mark.
"""
from mill import *

PORCELAIN = "cee7ed"
CHILL = "62d9e7"
PETROL = "235774"


def _plate(lod):
    n = (30,18,10)[lod]
    race((0,52,0),14.,11.,5.4,GLAZE,COAT,n)
    if lod < 2:
        race((0,51.6,0),19.53,1.46,1.91,GOLD,ALLOY,n)
        stripe((0,53.83,0),19.62,1.,SOUNDING,LIT,n)
    if not lod:
        for j in range(15):
            with place(O,yaw(tau*j/15)):
                box((0,54.,15.2),(3.3,2.1,7.74),COPPER,ALLOY,.26)


def _flask(lod, r, h):
    # Ice behind a fluted blue vessel. Copper straps meet both end caps.
    n = (20,12,8)[lod]
    turn(O,[(0,.48*r),(.15*h,.85*r),(.31*h,r),(.68*h,r),(.85*h,.9*r),(h,.35*r)],
         CHILL,GLASS_INK,n)
    for s in SIDES:
        y = h*(.5+.32*s)
        turn((0,y,0),[(-.05*h,.94*r),(.05*h,.94*r)],GLAZE,COAT,n)
        if lod < 2:
            stripe((0,y,0),.975*r,.041*h,GOLD,ALLOY,n)
    for j in range(8 if lod<2 else 4):
        with place(O,yaw(j*tau/(8 if lod<2 else 4))):
            line([(0,.08*h,.68*r),(0,.31*h,r),(0,.68*h,r),(0,.91*h,.69*r)],r*.084,COPPER,ALLOY,5)
            if not lod:
                box((0,h*.49,r*1.077),(r*.088,h*.22,r*.071),ICE,LIT,0)
    turn((0,h,0),[(-h*.092,r*.784),(.014*h,.59*r),(.062*h,.32*r)],LINEN,ENAMEL,n)
    lantern((0,h*1.064,0),r*.198,LAMP,lod)


def dewar(lod):
    _plate(lod)
    # A separation drum around the stationary marker, visible through
    # the open spaces between swept, counterweighted condenser fins.
    n = (24,16,10)[lod]
    with place((0,80,0)):
        turn(O,[(-6,2.5),(-4,5.5),(18,5.5),(23,2.6)],GLAZE,COAT,n)
        jewel((0,24,0),5.,17.,ICE,7)
        with rotor(SPIN_Y,O):
            race(O,29.,4.22,5.46,GLAZE,COAT,n)
            if lod < 2:
                stripe(O,31.35,1.72,SOUNDING,PILOT,n)
            for i in range(7):
                with place(O,yaw(tau*i/7)):
                    beam((0,0,2),(0,0,30),2.94,3.31,SLATE,ALLOY,0)
                    blade([(0,0,26,2.,2.),(.5,2,34,7.,3.),(4,10,42,8.,3.7),
                           (8,17,49,5.7,2.87),(9,20,51,1.62,.98)],PORCELAIN)
                    if lod < 2:
                        line([(0,3,31),(1,6,34),(4,14,42),(8,20,49)],.97,GOLD)
                        jewel((9,20,51),1.89,5.35,ICE)
    for s in SIDES:
        with place(O,yaw(s*pi*.5)):
            line([(0,51,14),(0,60,18),(0,70,12),(0,76,3),(0,76,0)],2.32,GOLD)
            if lod < 2:
                beam((0,54,14),(0,76,1),2.37,5.11,STEEL,ALLOY,0)


def _curl(lod, s, major):
    # The ribbon follows a shrinking spiral around the distillation core.
    # It is bent from an eight-facet extrusion, with twin copper steam lines.
    steps = (34,22,13)[lod]
    path = []
    zc, yc = (48.,74.) if major else (35.,80.)
    for i in range(steps+1):
        u = i/steps
        a = -.18*pi + 2.03*pi*u
        r = (34 if major else 25)*(1.-.79*u)
        q = (0,yc+sin(a)*r,s*(zc-cos(a)*r))
        path.append(q)
    path[0] = (0,53.,s*14.)
    blade([(*p,5.-2.2*i/steps,3.73-2.4*i/steps) for i,p in enumerate(path)],GLAZE,COAT)
    if lod < 2:
        for dx in SIDES:
            line([add(p,(dx*(5.05-2.2*i/steps),0,0)) for i,p in enumerate(path)],.93,ICE,LIT,5)
        line([add(p,(0,3.63-2.4*i/steps,0)) for i,p in enumerate(path)],1.06,GOLD)
        for j in range(2,steps-2,4):
            cyl(madd(path[j],X,-6),madd(path[j],X,6),1.53,BRONZE,ALLOY,8)
            if not lod:
                cyl(madd(path[j],X,-6.54),madd(path[j],X,6.54),.92,LAMP,LIT,8)
    with place((0,yc-6,s*zc)):
        _flask(lod,5.74,13)
    line([path[-1],(0,yc,s*zc)],1.71,GOLD)
    line([(0,53,s*11),(0,56,s*(zc-7)),(0,yc-4,s*zc)],1.46,COPPER)
    if lod < 2:
        turn((0,yc-6,s*zc),[(-1.5,2.33),(.6,4.4)],BRONZE,ALLOY,10)


def nautilus(lod):
    _plate(lod)
    _curl(lod,1,True)
    _curl(lod,-1,False)


def manifold(lod):
    _plate(lod)
    # A stepped bank of separate insulated vessels. The horizontal header
    # runs behind all three and returns to the centre via the end elbow.
    for z,h,r in [(-42,26,8.2),(-20,47,10),(19,34,9),(41,21,7.3)]:
        path = [(0,52,11 if z>0 else -11),(0,57,z),(0,62,z)]
        line(path,r*.44,SLATE)
        with place((0,61,z)):
            _flask(lod,r,h)
        if lod < 2:
            line([(0,66,z),(-9,66,z),(-14,55,z)],1.29,COPPER)
            cyl((-14,55,z-1.5),(-14,55,z+1.5),1.93,GOLD,ALLOY,8)
    if lod < 2:
        line([(-14,55,-42),(-14,55,41)],1.36,GOLD)
        line([(-14,51,0),(-14,55,0)],1.38,COPPER)


def _petal(lod, h, reach):
    # A concave collecting tray with a rolled brass lip. The underside
    # has a keel, transverse ribs and two tracer lines visible from the pier.
    rows = (10,6,5)[lod]
    facets = (6,4,4)[lod]
    path = cubic((0,51.6,12),(0,72,18),(0,h-31,reach-1),(0,h,reach),rows)
    shell = meshes[GLASS_INK]
    lips = [[],[]]
    tracers = [[],[]]
    keel = []
    previous = []
    for j, center in enumerate(path):
        t = j/rows
        half = 3.+13.7*sin(pi*t)**1.23 + 2.7*t
        tangent = norm(sub(path[min(j+1,rows)],path[max(j-1,0)]))
        normal = cross(tangent,X)
        depth = half*.33
        row, arc = [], []
        for k in range(facets+1):
            u = k*2./facets-1.
            p = madd(madd(center,X,u*half),normal,depth*u*u)
            n = norm(madd(normal,X,-2.*depth*u/half))
            c = shade("369aad",.72+.56*t+.27*abs(u))
            row.append(shell.vertex(p,n,c,0.,0.))
            arc.append(p)
        if previous:
            shell.connect(previous,row)
        previous = row
        for i,s in enumerate(SIDES):
            lips[i].append(arc[0 if s<0 else -1])
            tracers[i].append(madd(madd(center,X,s*.52*half),normal,.27*depth-.11))
        keel.append(madd(center,normal,-.87))
        if j==rows or (lod==0 and j in (3,6,8)):
            line(arc,.54 if j==rows else .36,GOLD if j==rows else COPPER,ALLOY,5)
    line(keel,1.44,GLAZE,COAT,5 if lod<2 else 4)
    for lip in lips:
        line(lip,.88,GOLD,ALLOY,5 if lod<2 else 4)
    if lod < 2:
        for trace in tracers:
            line(trace,.47,ICE,LIT,4)
        line([madd(p,Y,-.72) for p in keel],.84,COPPER,ALLOY,5)
        lantern(keel[-1],1.54,ICE,lod)


def collector(lod):
    _plate(lod)
    # The six drains meet the intake ring around the depth mark.
    for j in range(6):
        with place(O,yaw(j*tau/6)):
            _petal(lod,94. if j%2==0 else 79.,58. if j%2==0 else 70.)


PARTS = (dewar, nautilus, manifold, collector)
