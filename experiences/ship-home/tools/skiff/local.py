# SPDX-License-Identifier: GPL-3.0-or-later
"""Six front roof fittings from Crown, seven cargo cradles from island B."""
from rib import *

GALLERIES = ("orchard","gardens","freight","parcels","timetable","watch")
BIOMES = ("orchard","autumn","reed","prism","fen","steppe","ember")


def glasshouse():
    # A skylight and three ribs over the seed lamps.
    lathe(f.O,f.Y,[(0.,.763),(.134,.902),(.252,.891),(.667,.721),
                   (.873,.432),(.977,.061)],JADE,FOIL,16,squash=.761)
    for i in range(3):
        z = (i-1)*.254
        points=[(.899,.027,z)]
        for j in range(13):
            a=j*pi/12
            points.append((.924*cos(a),.224+.759*sin(a),z))
        points.append((-.899,.027,z))
        rail(points,.035,SALT,CERAMIC)
        for s in SIDES:
            f.box((s*.903,.08,z),(.105,.166,.109),BELL,BRASS,.026)
    f.ell((0,.966,0),(.122,.151,.122),AMBER,BEACON+LIGHT,10,5)


def roof(key):
    with f.place((0,1.50,-1.98)):
        if key=="orchard":
            glasshouse()
        elif key=="gardens":
            # Clear seed tubes on a stepped bench.
            for j in range(3):
                x=(j-1)*.587
                f.box((x,.213,0),(.555,.405,1.442),GUN,IRON,.069)
                lathe((x,.498,0),f.Z,[(-.702,.17),(-.594,.297),(.56,.297),
                                      (.708,.169)],MOSS if j==1 else JADE,FOIL,10)
                for z in (-.472,.481):
                    ring((x,.498,z),f.Z,.303,.029,SALT,CERAMIC,10)
                disc((x,.498,-.725),f.Z,.116,.054,BELL,BRASS,10)
        elif key=="freight":
            # Lifting eyes and two real tie-downs on an express trunk.
            f.rounded((0,.318,0),(1.815,.592,1.436),TEAL,STRIPE,.181,.061,3)
            f.rounded((0,.681,0),(1.834,.212,1.451),SALT,CERAMIC,.189,.067,3)
            for s in SIDES:
                z=s*.472
                rail([(-.924,.047,z),(-.929,.721,z),(-.841,.805,z),
                      (.853,.805,z),(.923,.717,z),(.937,.033,z)],.061,BRONZE,BRASS,7)
                ring((s*.682,.855,0),f.Z,.119,.057,BELL,BRASS,10,5)
                for j in range(5):
                    f.box(((j-2)*.296,.289,s*.723),(.076,.486,.063),SALT,CERAMIC)
        elif key=="parcels":
            for j in range(3):
                z=(j-1)*.47
                with f.place((0,.265,z)):
                    lathe(f.O,f.X,[(-.926,.153),(-.78,.242),(.761,.242),(.928,.167)],
                          (OCHRE,SCARLET,TEAL)[j],ENAMEL,10)
                    for s in SIDES:
                        disc((s*.811,0,0),(s,0,0),.223,.078,SILVER,IRON,10)
                        disc((s*.923,0,0),(s,0,0),.107,.035,AMBER,WORKLIGHT+LIGHT,8)
            for s in SIDES:
                f.box((s*.589,.245,0),(.086,.551,1.45),GUN,IRON,.03)
        elif key=="timetable":
            f.turn(f.O,[(0,.632),(.138,.641),(.402,.349),(.451,.344)],GUN,IRON,16)
            f.hoop((0,.426,0),.356,.04,BELL,BRASS,14,5)
            disc((0,.411,0),f.Y,.196,.377,SILVER,IRON,10)
            # Signal baton rotates around its own vertical shaft.
            f.box((0,.768,0),(1.993,.167,.181),SALT,SHUTTER+CERAMIC,.053)
            for s in SIDES:
                f.box((s*.832,.767,0),(.383,.351,.188),TEAL,SHUTTER+STRIPE,.063)
                f.box((s*.868,.783,0),(.076,.368,.222),AMBER,SHUTTER+LIGHT,.023)
        else:
            f.rounded((0,.134,0),(1.524,.281,1.374),SEAM,IRON,.238,.089,3)
            for s in SIDES:
                x=s*.373
                with f.place((x,.492,0),f.pitch(.192)):
                    lathe(f.O,f.Z,[(-.748,.345),(-.491,.35),(-.268,.245),
                                   (.367,.237),(.593,.216)],TEAL,ENAMEL,14)
                    ring((0,0,-.729),f.Z,.319,.056,BELL,BRASS,14)
                    disc((0,0,-.737),REVERSE,.258,.079,BLUE,GLASS,12)
                    portlight((0,0,.576),f.Z,.169,True,BRONZE,sides=10)
            disc((0,.257,.476),f.Y,.065,.806,SALT,CERAMIC,8)
            f.ell((0,1.116,.476),(.101,.146,.101),SCARLET,BEACON+LIGHT,8,5)


def barge(key):
    # Each freight frame has two hoops or lifting straps and a dark recess.
    # The visible equipment stays inside the coast ferry's loading gauge.
    with f.place((0,-1.67,.94)):
        if key=="orchard":
            for x in (-.681,0,.681):
                with f.place((x,-.424,0)):
                    lathe(f.O,f.Z,[(-1.089,.16),(-.918,.36),(.791,.36),
                                  (1.061,.207)],MOSS,FOIL,12)
                    for z in (-.679,.731):
                        ring((0,0,z),f.Z,.36,.056,BELL,BRASS,12)
                    for i in range(4):
                        a=i*pi/2+.419
                        rail([(.353*cos(a),.353*sin(a),-.873),
                              (.353*cos(a),.353*sin(a),.866)],.031,SALT,CERAMIC)
        elif key=="autumn":
            for j in range(4):
                z=(j-1.5)*.501
                lathe((0,-.462,z),f.X,[(-1.128,.198),(-.917,.247),
                      (.92,.247),(1.128,.188)],RED,ENAMEL,10)
                for s in SIDES:
                    ring((s*.942,-.462,z),f.X,.221,.036,BELL,BRASS,10,5)
                    disc((s*1.124,-.462,z),(s,0,0),.135,.021,AMBER,LOUNGE,9)
        elif key=="reed":
            # Curved river hull slung under the pressure cabin.
            skin=[(-1.232,.116,-.147,.106,.799),(-.956,.863,-.314,.284,.63),
                  (-.271,1.148,-.416,.328,.64),(.639,1.067,-.37,.331,.67),
                  (1.217,.305,-.214,.173,.84)]
            loft(skin,[BELL,TEAL,TEAL,SALT],n=12)
            for s in SIDES:
                rail([(s*x,y,z) for z,x,y,h,e in skin],.052,BELL,BRASS)
        elif key=="prism":
            for i in range(7):
                a=tau*i/7
                with f.place((.795*cos(a),-.128,.79*sin(a)),f.pitch(pi)):
                    f.turn(f.O,[(0,.253),(.176,.34),(.53+.161*(i%2),.272),
                                (.874+.141*(i%2),.019)],AQUA if i%2 else LILAC,FOIL,6)
                    f.hoop((0,.184,0),.341,.039,SILVER,IRON,6,5)
        elif key=="fen":
            for s in SIDES:
                p=(s*.502,-.375,0)
                for z in (-.53,.532):
                    f.ell((p[0],p[1],z),(.553,.599,.576),MOSS if s>0 else JADE,FOIL,12,6,.351)
                    ring((p[0],p[1],z),f.X,.579,.047,COPPER,BRASS,14)
                    ring((p[0],p[1],z),f.Z,.558,.04,SALT,CERAMIC,14)
        elif key=="steppe":
            f.rounded((0,-.321,0),(1.883,.55,2.251),OCHRE,ENAMEL,.274,.079,3)
            for j in range(6):
                z=(j-2.5)*.339
                shield([(-1.089,-.125,z-.064),(.98,-.125,z-.064),
                        (.887,-.84,z+.317),(-.858,-.84,z+.317)],
                       SALT,CERAMIC,(0,.032,.065),GUN,IRON)
        else:
            for x in (-.679,0,.679):
                with f.place((x,-.379,0)):
                    lathe(f.O,f.Z,[(-1.042,.116),(-.833,.34),(.832,.34),
                                  (1.031,.116)],SEAM,IRON,10)
                    for j in range(6):
                        ring((0,0,(j-2.5)*.282),f.Z,.337,.055,
                             SCARLET if j%2 else COPPER,WORKLIGHT+LIGHT if j%2 else BRASS,10)
        for z in (-.81,.813):
            f.box((0,-.089,z),(2.304,.168,.153),BRONZE,BRASS,.036)
        for s in SIDES:
            x=s*.668
            f.box((x,-.106,0),(.242,.308,2.226),GUN,IRON,.056)
            for z in (-.81,.813):
                rail([(s*1.098,-.015,z),(s*1.159,-.493,z),
                      (s*.579,-.901,z),(0,-.909,z)],.066,COPPER,BRASS,7)
