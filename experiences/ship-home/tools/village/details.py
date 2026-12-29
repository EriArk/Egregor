# SPDX-License-Identifier: GPL-3.0-or-later
"""Street-facing fittings for the landing side of each dispatch house."""
from math import pi
import kit as k
from kit import (ALLOY, BRICK, DARK, ENAMEL, GOLD, HEMP, INK, IVORY, LEAF,
                 MIDDLE, MID_ONLY, NEAR, O, OAK, PLAIN, POT, SIDES, WOOD,
                 botanics, choose, cyl, ell, float_line, level, orchard,
                 pitch, place, plank, quay, roll, tube, turn, uniform)


def trellis(d, trim):
    # A small trained fruit tree in a clay pot beside the window garden.
    x = -.399*d
    with level(MIDDLE):
        plank((x,.15,.138),(.454,.067,.297),OAK,WOOD,0)
        turn((x,.179,.136),[(0,.087),(.174,.128),(.192,.136),(.211,.126)],
             BRICK,POT,10)
        cyl((x,.379,.136),(x,.395,.136),.115,DARK,PLAIN,10)
        for s in SIDES:
            plank((x+s*.156,.872,.039),(.033,1.409,.041),trim,ENAMEL,0)
        for j in range(7):
            plank((x,.499+j*.169,.071),(.377,.022,.032),OAK,WOOD,0)
        tube([(x,.393,.137),(x-.056,.638,.127),(x+.056,.968,.12),
              (x-.073,1.247,.119),(x+.068,1.535,.103)],.021,OAK,WOOD,5)
        for j in range(12):
            s=SIDES[j%2]
            y=.445+j*.09
            with place((x,y,.118),roll(-s*.924)):
                orchard.frond(.222,choose(["589239","699c38","3d802e"]),LEAF)
            if j%3:
                ell((x+s*.084,y+.018,.177),(.048,.053,.047),
                    choose(["de5a25","f8ad3c","c83f2a"]),POT,7,4)
    with level(NEAR):
        for s in SIDES:
            botanics.trailing_vine((s*d*.171,.592,.228),s*.038,.381,.041,s==1)


def landing_gear(d, trim):
    # The long net on the other side stays clear of these three net buoys.
    with level(MIDDLE):
        for s in SIDES:
            x=s*d*.395
            plank((x,1.519,.095),(.13,.058,.243),OAK,WOOD,0)
            cyl((x,1.476,.18),(x,1.58,.18),.022,GOLD,ALLOY,7)
            if s>0:
                for j,tint in enumerate(("e26c32",trim,"f7b547")):
                    u=x-.18+.146*j
                    y=1.264-.148*j
                    tube([(x,1.526,.183),(u,y+.064,.186),(u,y,.186)],.008,HEMP,PLAIN,4)
                    with place((u,y,.186),roll((1-j)*.248)):
                        turn(O,[(-.142,.024),(-.113,.055),(-.051,.069),(.048,.049),(.081,.019)],
                             tint,ENAMEL,9)
                        cyl((0,-.059,0),(0,-.021,0),.071,IVORY,ENAMEL,9)
    with level(MID_ONLY):
        float_line((0,.586,.116),d*.689,8,trim)
    with level(NEAR):
        float_line((0,.586,.116),d*.689,8,trim,True)
        x=-d*.395
        tube([(x,1.524,.18),(x,1.46,.11),(x,1.321,.104)],.012,HEMP,PLAIN,5)
        # The wharf maps cordage to channel six. The village reserves six
        # for glass, so only the coil takes the plain hemp finish instead.
        paints=k.GROUPS[NEAR].copy()
        paints[k.CORD]=paints[PLAIN]
        with k.f.batch(paints), place((x,1.152,.103),pitch(pi*.5)), place(O,uniform(.428)):
            quay.rope_coil(O,layers=1)


def collector(w,d,h,trim):
    # Side elevation, looking at the left wall. Trace the copper supply
    # around the back to the same outlet as the main rainwater cistern.
    with level(MIDDLE):
        x=-d*.414
        tube([(-d*.5-.213,h+.087,-w*.5),(-d*.5-.213,h+.087,-.021),
              (-d*.5-.156,h+.087,.111),(x-.059,h+.087,.153),
              (x,h+.015,.153),(x,.385,.153),(x+.053,.302,.153),
              (-.376,.302,.151)],.037,GOLD,ALLOY,8)
        for y in (.421,.891,1.404,1.797):
            plank((x,y,.077),(.114,.048,.186),trim,ENAMEL,0)
            cyl((x,y-.031,.152),(x,y+.031,.152),.056,INK,ALLOY,8)
        plank((0,.326,.139),(.936,.446,.248),trim,ENAMEL,.021)
        plank((0,.33,.252),(.687,.351,.03),INK,ENAMEL,.009)
        for s in SIDES:
            plank((s*.382,.33,.261),(.055,.419,.054),GOLD,ALLOY)
            plank((0,.33+s*.174,.266),(.752,.037,.066),GOLD,ALLOY)
            plank((s*.226,.331,.297),(.023,.338,.025),OAK,WOOD,0)
        for i in range(7):
            plank((-.044 if i%2 else -.018,.206+.041*i,.298),
                  (.047 if i%2 else .093,.011,.016),IVORY,ENAMEL,0)
    with level(NEAR):
        for s in SIDES:
            for y in (.166,.49):
                ell((s*.382,y,.293),(.017,.017,.011),IVORY,ALLOY,7,4)
        cyl((.53,.34,.015),(.53,.34,.182),.035,GOLD,ALLOY,8)
        with place((.53,.34,.183),pitch(pi*.5)):
            k.hoop(O,.099,.014,BRICK,ENAMEL,14,5)
            for j in range(3):
                with place(B=k.yaw(j*pi/3)):
                    cyl((0,0,-.093),(0,0,.093),.012,BRICK,ENAMEL,5)


def water():
    # Bottom anchored. The runtime scales this insert vertically under
    # the fixed brass grille using the last minute of local rainfall.
    with level(k.CORE):
        plank((0,.5,0),(.658,1.,.014),"3ac8c7",k.LIGHT,0)
        plank((0,.968,.009),(.652,.06,.008),"a5faf0",k.LIGHT,0)
