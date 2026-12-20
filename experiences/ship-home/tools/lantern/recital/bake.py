#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Small brass-bound player grand. Y up, clavier faces +Z."""

from math import cos, pi, sin, sqrt, tau
import sys

from foundry import (ALLOY, CANVAS, ENAMEL, LIGHT, LIT, O, WOOD, Y, Z,
                     beam, box, cyl, ell, hoop, meshes, part, pitch, place,
                     roll, rounded, shade, tube, turn, yaw)
from west.fittings import star

ORIGIN = (-20.676, 0, 17.608)
YAW = .102
BLACK, LACQUER = "14151e", "142d39"
WALNUT, BRONZE, GOLD = "6f3423", "9c633e", "f1bc72"
PAPER, WARM, FELT, SEA = "f9e9cd", "ffde97", "9d2f26", "63eddb"


def outline():
    # Bass side, rounded tail, S-shaped treble rim, cheek blocks.
    left = (-.747, -.286)
    edge = [left]
    for b, c, d, count in [
        ((-.747, -.50), (-.747, -1.33), (-.747, -1.65), 4),
        ((-.747, -1.91), (-.671, -2.012), (-.451, -2.012), 7),
        ((-.241, -2.012), (-.105, -2.017), (.018, -1.945), 6),
        ((.304, -1.786), (.01, -1.271), (.380, -1.137), 12),
        ((.671, -1.035), (.747, -.986), (.747, -.705), 8),
        ((.747, -.537), (.747, -.406), (.747, -.286), 3),
        ((.747, -.266), (.735, -.257), (.714, -.257), 3),
        ((.420, -.257), (-.370, -.257), (-.715, -.257), 2),
        ((-.735, -.257), (-.747, -.266), left, 3)
    ]:
        a = edge[-1]
        for i in range(1, count+1):
            t = i/count
            u = 1-t
            edge.append(tuple(a[k]*u**3+3*b[k]*u*u*t+3*c[k]*u*t*t+d[k]*t**3 for k in range(2)))
    for i, (x, z) in enumerate(edge):
        before = edge[(i-1) % (len(edge)-1)]
        after = edge[(i+1) % (len(edge)-1)]
        nx, nz = after[1]-before[1], before[0]-after[0]
        length = sqrt(nx*nx+nz*nz)
        yield x, z, nx/length, nz/length


def case(levels, color, mat, closed=False):
    """Sweep a bevel profile; the tail and cheek share one closed perimeter."""
    m = meshes[mat]
    last = []
    for j, (level, overhang, ny) in enumerate(levels):
        row = []
        for x, z, nx, nz in outline():
            h = sqrt(1-ny*ny)
            row.append(m.vertex((x+nx*overhang,level,z+nz*overhang), (nx*h,ny,nz*h), color,
                                .72*x,.74*z+level*.38))
        if last:
            m.connect(last,row)
        if closed and (not j or j == len(levels)-1):
            centre=m.vertex((-.37,level,-.702), (0,ny,0), color, -.266, -.519+level*.38)
            for s in range(1,len(row)):
                m.tri(centre,row[s-1],row[s])
        last=row


def lip(y, t, d, color=GOLD):
    case([(y-t,d-.004,-.93),(y-t+.004,d,0),(y+t-.003,d,.1),(y+t,d-.004,.95)],color,ALLOY)


def rim():
    case([(.478,-.018,-1.),(.49,-.008,-.42),(.507,0,0),(.823,0,0),
          (.849,-.003,.29),(.859,-.015,1.)],LACQUER,ENAMEL)
    lip(.51, .018, .009, BRONZE)
    lip(.554, .005, .003)
    lip(.802, .006, .005)
    lip(.841, .014, .01)
    # Open harp cavity. A gilt inner liner and a dark edge beneath the lid.
    case([(.861,-.009,1.),(.859,-.052,1.),(.849,-.065,.48),
          (.652,-.067,.0)], "bf8b48", ALLOY)
    case([(.47,-.013,-1.),(.48,-.012,.0),(.674,-.016,0.),(.68,-.025,1.)],
         WALNUT,WOOD,True)
    for i in range(53):
        x=(i/52.-.5)*1.29
        length=1.45 if x < .026 else (1.46-1.12*(x-.026) if x<.16 else .68-.54*(x-.157))
        cyl((x,.724,-.362),(x-.133*(x+.65),.724,-.362-length),
            .0031 if i<17 else .0017,BRONZE if i<14 else GOLD,ALLOY,5)
    for x, z, travel in [(-.62,-1.92,.035),(-.26,-1.90,-.126),
                         (.065,-1.83,-.119),(.345,-1.057,-.148),(.606,-.9,-.134)]:
        beam((x,.753,-.372),(x+travel,.753,z),.047,.049,BRONZE,ALLOY,.006)
    for y,x,d in [(.75,0,1.299),(.767,-.319,.646)]:
        z=-.391 if x==0 else -1.781
        rounded((x,y,z),(d,.075,.071),GOLD,ALLOY,.021,.005,2)
    with place((-.747,.874,0),roll(.694)), place((.747,0,0)):
        case([(-.028,.005,-1.),(-.017,.021,-.19),(.016,.021,.11),(.03,.005,1.)],
             LACQUER,ENAMEL,True)
        lip(.003, .006, .024)
        case([(-.029,-.055,-1.),(-.031,-.065,-1.)],GOLD,ALLOY)
        with place((-.194,-.031,-.826),pitch(pi*.5)):
            star(O,.176,False)
    # Brass support and its sockets under the lid.
    foot=(.61,.845,-.82)
    joint=(.289,1.699,-.82)
    rounded((.61,.773,-.82),(.162,.152,.084),BRONZE,ALLOY,.021,.007)
    cyl(foot,joint,.022,BRONZE,ALLOY,10)
    for attachment in (foot,joint):
        ell(attachment,(.046,.033,.046),GOLD,ALLOY,10,5)


def chassis():
    rounded((0,.533,-.204),(1.484,.09,.466),BLACK,ENAMEL,.054,.015)
    rounded((0,.578,-.191),(1.464,.031,.434),BRONZE,ALLOY,.036,.006)
    box((0,.603,-.124),(1.26,.018,.287),FELT,CANVAS,0)
    box((0,.685,-.231),(1.22,.019,.026),FELT,CANVAS,.0017)
    for side in (-1,1):
        rounded((side*.666,.664,-.17),(.148,.17,.392),LACQUER,ENAMEL,.033,.016)
        rounded((side*.669,.738,-.142),(.149,.008,.313),GOLD,ALLOY,.022,.002)
        rounded((side*.669,.761,-.144),(.13,.042,.309),BLACK,ENAMEL,.032,.007)
    for x,z in [(-.63,-.23),(.63,-.23),(-.329,-1.746)]:
        with place((x,0,z)):
            turn(O,[(.035,.054),(.077,.058),(.114,.042),(.187,.052),(.392,.073),(.463,.104),
                    (.511,.103)],LACQUER,ENAMEL,12)
            for y,r in [(.026,.057),(.107,.052),(.319,.074),(.402,.094),(.467,.116)]:
                turn(O,[(max(.001,y-.03),r*.93),(y,r),(y+.014,r*.94)],GOLD,ALLOY,12)
            for i in range(6):
                dx,dz=cos(i*pi/3.),sin(i*pi/3.)
                cyl((dx*.053,.193,dz*.053),(dx*.072,.38,dz*.072),.003,BRONZE,ALLOY,5)
    rounded((0,.115,-.32),(.308,.085,.121),WALNUT,WOOD,.036,.012)
    for side in (-1.,1.):
        cyl((.134*side,.129,-.32),(.09*side,.54,-.32),.02,BRONZE,ALLOY)
        cyl((.128*side,.136,-.349),(.10*side,.54,-.815),.009,GOLD,ALLOY,8)
    for x in [-.072,0,.072]:
        cyl((x,.093,-.32),(x,.52,-.32),.006,GOLD,ALLOY,8)
        rounded((x,.109,-.218),(.048,.021,.228),GOLD,ALLOY,.019,.005)


def tracker():
    # A backlit paper roll turns behind the brass bridges of the tracker.
    rounded((0,.881,-.397),(1.074,.046,.201),WALNUT,WOOD,.022,.009)
    for x in [-.486,.486]:
        with place((x,.997,-.407)):
            box(O,(.064,.251,.133),LACQUER,ENAMEL,.018)
            for h in [-.085,.082]:
                cyl((-.049,h,0),(.049,h,0),.043,BRONZE,ALLOY)
        turn((x,1.105,-.398),[(0,.029),(.066,.021),(.102,.084),(.114,.088)],GOLD,ALLOY,12)
        ell((x,1.245,-.398),(.095,.079,.095),WARM,LIGHT,14,8)
        turn((x,1.266,-.398),[(0,.097),(.019,.092),(.056,.048),(.063,.019)],LACQUER,ENAMEL,16)
        hoop((x,1.265,-.398),.099,.006,GOLD,ALLOY,16,6)
    cyl((-.488,.946,-.346),(.49,.946,-.346),.014,GOLD,ALLOY,12)
    cyl((-.488,1.087,-.404),(.49,1.087,-.404),.028,WALNUT,WOOD,12)
    for k in [-1.,1.]:
        cyl((.451*k,1.087,-.404),(.17*k,1.087,-.404),.032,GOLD,ALLOY,10)
    for i in range(15):
        x=(i-7)*.061
        box((x,.812,-.248),(.012,.039,.023),GOLD,ALLOY,.003)
    box((0,.72,-.249),(1.26,.009,.014),GOLD,ALLOY,.002)


def cylinder():
    cyl((-.46,0,0),(.46,0,0),.078,"bb8a50",LIT,24)
    for j in (0,1):
        for i in range(51):
            angle=tau*(i/51+j*.024)
            x=.403*sin(i*4.83+j*8.5)
            with place((x,0,0),pitch(angle)):
                box((0,.0788,0),(.009,.001,.009+(i%4)*.003),"4f291a",ENAMEL,0)
    for side in [-1.,1.]:
        with place((side*.458,0,0),roll(pi/2)):
            turn(O,[(-.012,.086),(.012,.086)],GOLD,ALLOY,24)


def key(sharp):
    if sharp:
        box((0,.009,.077),(.0148,.022,.139),BLACK,ENAMEL,.002)
        box((0,.021,.075),(.011,.0023,.125),"323339",ENAMEL,0)
    else:
        box((0,-.017,.111),(.025,.034,.218),PAPER,ENAMEL,.0018)
        box((0,-.031,.212),(.025,.012,.019),"e6c39b",ENAMEL,0)


def bake(out):
    with part(out,"recital/grand"),place(ORIGIN,yaw(YAW)):
        chassis()
        rim()
        tracker()
    with part(out,"recital/_cylinder"):
        cylinder()
    for sharp in [True,False]:
        with part(out,"recital/_sharp" if sharp else "recital/_natural"):
            key(sharp)


if __name__ == "__main__":
    bake(sys.argv[1])
