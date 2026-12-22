# SPDX-License-Identifier: GPL-3.0-or-later
"""Ribs, ceiling and brass inlay continuous with the arrivals hall."""
from math import cos, pi, sin

from foundry import (ALLOY, ENAMEL, FLOOR, LIGHT, O, X, Y, Z, add, box, cyl, meshes,
                     norm, pitch, place, roll, shade, tube, yaw)
from hall.metalwork import arch, plaque, round_lamp
from .profiles import plate, table
from .fittings import BRASS, COPPER, HONEY, IVORY, NAVY, TEAL, rivet, sconce, star

SEA = '247977'
ICE = 'bbfbf6'


def deck_panels():
    # The pilot and all crew walk the same flat collider. Recesses are under the trim.
    for xa, xb, za, zb, nx, nz in [(-15.8,-4.,15.35,22.36,8,4), (-15.8,-10.31,22.36,28.32,4,4)]:
        w, d = (xb-xa)/nx, (zb-za)/nz
        for i in range(nx):
            for j in range(nz):
                x, z = xa+(i+.5)*w, za+(j+.5)*d
                at_corner = ((not i and not j and za<20) or
                             (i in (0,nx-1) and j==nz-1 and za>20))
                tint = shade('46545f', (1.01,1.04,.99,1.025)[(i*3+j)%4])
                # Keep the panel inside the curved sill by clipping its outer corner.
                r = .049
                if at_corner:
                    r = (.049,1.12,.049,.049) if za<20 else (
                        (.049,.049,.92,.049) if i==0 else (.049,.049,.049,.92))
                table((x,-.009,z), (w-.013,.028,d-.013), tint, FLOOR, r, .006, 4)
                for sx in (-1,1):
                    for sz in (-1,1):
                        if at_corner and ((i==0) == (sx<0)) and ((za<20)==(sz<0)):
                            continue
                        rivet((x+sx*(w*.5-.077), .005, z+sz*(d*.5-.077)), .014, 'a07c57', Y)
            if i:
                box((xa+i*w,.002,(za+zb)*.5), (.008,.003,zb-za), '997045', ALLOY, 0)
        for j in range(1,nz):
            box(((xa+xb)*.5,.002,za+j*d), (xb-xa,.004,.008), '956944', ALLOY, 0)
    for z in (18.03, 19.69):
        for offset, w, c, mat in ((-.059,.018,BRASS,ALLOY), (0,.10,SEA,ENAMEL), (.059,.018,BRASS,ALLOY)):
            box((-9.815,.006,z+offset), (11.63,.008,w), c, mat, 0)
        for j in range(7):
            with place((-5.012-j*1.58, .013, z)):
                table(O, (.241,.008,.084), NAVY, ALLOY, .019, .002, 2)
                table((0,.005,0), (.171,.007,.042), HONEY, LIGHT, .014, .002, 2)
    # The same paired lines curl towards the open mess arch. These inlays are fixed,
    # separate from the pilot's live, optional guide chips. Offset the rail
    # pair towards the cooker so the turn clears the mechanic's drawer chest.
    axis, half_width, bend = -12.93, .56, .78
    for sign in (-1, 1):
        for offset, w, c, mat in ((-.059,.018,BRASS,ALLOY), (0,.10,SEA,ENAMEL), (.059,.018,BRASS,ALLOY)):
            m = meshes[mat]
            prev = []
            for i in range(14):
                a = min(i,12) * pi/24
                row = []
                for s in (-1, 1):
                    radius = bend+offset+s*w*.5
                    x = axis+sign*(half_width+bend-sin(a)*radius)
                    z = 20.47-cos(a)*radius if i<13 else 26.851
                    row.append(m.vertex((x, .011, z), Y, c, i*.25, .5+.5*s))
                if prev:
                    m.connect(prev, row)
                prev = row
        for z in (21.742, 23.613, 25.491):
            table((axis+half_width*sign,.014,z), (.05,.009,.128), HONEY, LIGHT, .012, .002, 2)


def grille(p, w, d):
    with place(p):
        with place(O, pitch(pi*.5)):
            plate(O, (w,d,.083), TEAL, ENAMEL, .153, .023)
            plate((0,0,.041), (w-.09,d-.09,.025), BRASS, ALLOY, .116, .008)
            plate((0,0,.057), (w-.121,d-.121,.041), NAVY, ALLOY, .105, .012)
            for s in (-1,1):
                plate((0,s*(d*.5-.105),.081), (w-.341,.022,.009), ICE, LIGHT, .01, .003)
        count = round((w-.281)/.132)
        for i in range(count):
            x = (w-.23)*(i+.5)/count-(w-.23)*.5
            with place((x,-.098,0), roll(-.34)):
                box(O, (.089,.051,d-.32), '385253', ALLOY, .012)


def bar(p, w, c=HONEY):
    with place(p, pitch(pi*.5)):
        plate(O, (w,.219,.097), TEAL, ENAMEL, .087, .013)
        plate((0,0,.049), (w-.055,.191,.043), BRASS, ALLOY, .081, .009)
        plate((0,0,.076), (w-.098,.136,.041), c, LIGHT, .054, .012)
        for s in (-1,1):
            box((s*w*.248, 0,.097), (.022,.164,.009), COPPER, ALLOY, .004)


def knee(p):
    """Deep rolled soffit. Radius is continuous from upright to ceiling rail."""
    with place(p):
        table((0,.97,0), (.197,1.94,.164), TEAL, ENAMEL, .052)
        for y,h in ((.144,.224),(1.759,.131)):
            table((0,y,0), (.226,h,.183), COPPER, ALLOY, .046, .009)
            for s in (-1,1):
                table((0,y+s*(h*.5-.017),0), (.229,.017,.192), BRASS, ALLOY, .044, .006)
        # Cross-section at the spring line, swept through 90 degrees about the knee.
        for dx, w, depth, c, mat in [(0,.18,.142,TEAL,ENAMEL),
                                      (-.069,.014,.159,COPPER,ALLOY),
                                      (.069,.014,.159,COPPER,ALLOY)]:
            m = meshes[mat]
            prev = []
            path = [(-w*.5,-depth*.4,-1,0), (-w*.47,depth*.4,-1,.24), (-w*.367,depth*.5,-.12,1),
                    (w*.367,depth*.5,.12,1), (w*.47,depth*.4,1,.24), (w*.5,-depth*.4,1,0),
                    (w*.38,-depth*.5,0,-1), (-w*.38,-depth*.5,0,-1), (-w*.5,-depth*.4,-1,0)]
            for j in range(15):
                a = j*pi/28
                row = []
                for x,d,u,v in path:
                    pt = (x+dx,1.902+(.535-d)*sin(a),.535-(.535-d)*cos(a))
                    n = norm((u,-v*sin(a),v*cos(a)))
                    row.append(m.vertex(pt,n,c,j*.077,x+d))
                if prev:
                    m.connect(prev,row)
                prev = row
        sconce((0,1.437,.077))
        for y in (.543, .95, 1.065, 1.836):
            rivet((0,y,.084), .014)


def ceiling():
    # Panel boundaries echo the brass floor grid without a second structural roof.
    for z in (15.907, 16.993, 17.921, 19.8, 20.795, 21.803):
        box((-9.877,2.497,z), (11.59,.031,.025), 'b08a63', ALLOY, .005)
    for x in (-14.671,-13.424,-12.03,-10.748,-9.42,-8.107,-6.805,-5.502):
        box((x,2.496,18.85), (.021,.034,6.809), 'b08a63', ALLOY, .005)
    for z in (16.21, 18.001, 19.713, 21.515):
        box((-9.873,2.441,z), (11.613,.119,.121), TEAL, ENAMEL, .026)
        box((-9.873,2.383,z), (11.613,.025,.04), BRASS, ALLOY, .005)
    for x in (-12.03,-9.42):
        knee((x,0,15.536))
    for x in (-12.03,-9.42,-6.826):
        box((x,2.443,18.87), (.179,.138,5.646), TEAL, ENAMEL, .024)
    with place((-6.826,0,22.194), yaw(pi)):
        knee(O)
    for i,x in enumerate((-13.355,-10.725,-8.105,-5.51)):
        for s in (-1,1):
            bar((x,2.434,18.86+2.373*s), 2.277, ICE if s>0 and i in (1,2) else HONEY)
            if (i+(s+1)//2)%2==0:
                grille((x,2.464,18.86+1.471*s), 1.68, .891)
        bar((x,2.489,18.86), 1.511)
    for x in (-14.831, -11.246):
        box((x,2.456,25.279), (.128,.105,5.681), TEAL, ENAMEL, .024)
        box((x,2.401,25.279), (.049,.027,5.681), BRASS, ALLOY, .006)
        for z in (23.749, 26.372):
            with place((x,2.398,z), yaw(pi*.5)):
                bar(O, 2.285)
    grille((-13.036,2.45,26.627), 1.797, .921)
    round_lamp((-13.036,2.495,23.717), .341)
    round_lamp((-13.036,2.495,25.296), .341)
    for x, a in ((-15.62,pi*.5),(-10.501,-pi*.5)):
        with place((x,0,24.88),yaw(a)):
            knee(O)
    box((-13.043,2.434,24.88), (4.218,.133,.174), TEAL, ENAMEL, .022)


def portals():
    for s in (-1,1):
        with place((-12.65,0,22.36+.181*s),yaw(pi if s<0 else 0)):
            arch(O, 2.237, 2.178, .403, .187)
            if s < 0:
                plaque((0,2.224,.055), 1.392, .305)
            else:
                star((0,2.253,.029), .147)
    # Canteen lights and slim cupboard doors on the passenger side of its bulkhead.
    for x in (-14.843,-11.039):
        with place((x,0,22.221), yaw(pi)):
            if x<-12:
                plate((0,1.106,0), (1.423,1.636,.078), TEAL, ENAMEL, .145)
                for i in range(5):
                    box((0,.56+.082*i,.051), (1.168,.042,.043), NAVY, ALLOY, .007)
            sconce((0,1.716,.067))


def interior():
    deck_panels()
    ceiling()
    portals()
