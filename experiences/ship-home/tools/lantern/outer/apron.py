# SPDX-License-Identifier: GPL-3.0-or-later
"""Pad 01, two maritime lights and the suspended machinery below the flight deck."""
from math import cos, pi, sin, tau

from foundry import (
    ALLOY, ENAMEL, FLOOR, LIGHT, LIT, O, Y, Z, beam, box, cyl, hoop, meshes, norm,
    place, rounded, shade, tube, turn, yaw,
)
from .sections import (
    BRASS, BURNISHED, COPPER, CREAM, DARK, DECK, EDGE, GUN, HONEY, IRON, LEAD,
    MINT, RUBBER, SIDES, bolt, face,
)


def _clip(poly, which, bound, sign):
    result = []
    for i, point in enumerate(poly):
        prev = poly[i - 1]
        start = sign * (prev[which] - bound)
        end = sign * (point[which] - bound)
        if (start > 0) != (end > 0):
            t = start / (start - end)
            result.append(tuple(a + t*(b-a) for a, b in zip(prev, point)))
        if end > 0:
            result.append(point)
    return result


def _plate(poly, c):
    """Rolled butt seams between deck plates. Walking plane is the flat top."""
    mesh = meshes[FLOOR]
    cx, cz = (sum(axis) / len(poly) for axis in zip(*poly))
    last = []
    for y, k, factor in ((-.022, 1., .43), (-.004, .994, 1.04), (0, .98, 1.)):
        row = []
        for x, z in poly:
            p = cx + k * (x - cx), y, cz + k * (z - cz)
            n = Y if not y else norm((x-cx, 1.9 if y > -.005 else .46, z-cz))
            row.append(mesh.vertex(p, n, shade(c, factor), x, z))
        if last:
            mesh.connect(last + [last[0]], row + [row[0]])
        last = row
    for i in range(2, len(last)):
        mesh.tri(last[0], last[i-1], last[i])


def _numerals():
    """The zero has two stencil breaks. Local +X appears left on final approach."""
    mesh = meshes[ENAMEL]
    paint = "f8e3bc"

    def vert(x, y):
        return mesh.vertex((x, .009, -5.55 + y), Y, paint, x, y)

    for side in SIDES:
        prev = []
        for t in range(2):
            for i in range(6):
                angle = (i / 5 + t - 1) * pi / 2
                cx, cy = .73 + .24 * side, .58 if t else -.58
                row = [vert(cx+side*r*cos(angle), cy + r*sin(angle)) for r in (.525, .13)]
                if prev:
                    mesh.connect(prev, row)
                prev = row
        for sign in SIDES:
            mesh.quad(vert(cx, sign*1.105), vert(.73+side*.022, sign*1.105),
                      vert(.73+side*.022, sign*.71), vert(cx, sign*.71))
    mesh.quad(vert(-1.20, -1.105), vert(-.73, -1.105), vert(-.73, 1.105), vert(-1.20, 1.105))
    mesh.quad(vert(-.73, .70), vert(-.285, .70), vert(-.42, 1.105), vert(-.73, 1.105))


def _scoring():
    """Wear tracks broken at the ten armoured hatch covers and the painted 01."""
    mesh = meshes[ALLOY]
    for i in range(20):
        with place(B=yaw(tau*i/20)):
            for radius, w, y, color in ((7.889, .019, .007, IRON), (7.925, .012, .006, BRASS),
                                        (7.036, .021, .006, IRON), (6.986, .009, .006, COPPER),
                                        (4.033, .011, .006, GUN)):
                row = []
                for j in range(9):
                    t = (j-4) * .0389
                    edge = []
                    for side in SIDES:
                        r = radius + side*w
                        edge.append(mesh.vertex((sin(t)*r, y, cos(t)*r), Y, color, t*r, r))
                    if row:
                        mesh.connect(row, edge)
                    row = edge
            if i % 2 == 0:
                for side in SIDES:
                    angle = side*.077
                    with place(B=yaw(angle)):
                        box((0, .006, 7.475), (.019, .009, .782), IRON, ALLOY, 0)
                        box((side*.052, .008, 7.75), (.049, .009, .155), COPPER, ALLOY, 0)
                        for z in (7.167, 7.816):
                            bolt((-side*.079, .006, z), r=.038, c=RUBBER)
                            bolt((-side*.079, .014, z), r=.019, c=BRASS)


def _landing_disc():
    # A circular field cut from overlapping staggered courses of sheet metal.
    turn(O, [(-.57, 8.70), (-.54, 8.9), (-.47, 9.00), (-.12, 9.00), (-.02, 8.9)], RUBBER, ENAMEL, 96)
    circle = [(7.98 * cos(i*tau/96), 7.98 * sin(i*tau/96)) for i in range(96)]
    for j in range(-4, 5):
        z = j * 2.02
        strip = _clip(_clip(circle, 1, z-1.002, 1), 1, z+1.002, -1)
        for i in range(-4, 5):
            x = i * 2.63 + (.47 if j % 2 else -.17)
            poly = _clip(_clip(strip, 0, x - 1.308, 1), 0, x+1.308, -1)
            if len(poly) < 3:
                continue
            _plate(poly, shade(DECK, .96 + ((i*73 + j*31) % 17)/220.))
            for side in SIDES:
                px, pz = x + side*1.19, z + side*.91
                if px*px + pz*pz < 62 and (abs(px) > 1.65 or pz > -4.3):
                    bolt((px, .001, pz), r=.022, c=IRON)
    _scoring()
    _numerals()
    # Outer scuff rail, recessed inboard track and the twenty amber sectors.
    turn(O, [(-.47, 8.75), (-.43, 8.99), (-.40, 9.01), (-.19, 9.015),
             (-.135, 9.0), (-.12, 8.94)], GUN, ALLOY, 96, False)
    turn(O, [(-.15, 8.96), (-.14, 9.005), (-.092, 9.005), (-.081, 8.97)], COPPER, ALLOY, 96, False)
    turn(O, [(-.09, 8.95), (-.05, 8.98), (-.012, 8.96), (.004, 8.91),
             (.004, 8.87), (-.009, 8.80), (-.009, 8), (-.028, 7.94)], IRON, ALLOY, 96, False)
    for i in range(20):
        a = i * tau / 20
        with place(B=yaw(a)):
            angles = [(j / 6 - .5) * (tau / 20 - .0025) for j in range(7)]
            m = meshes[ALLOY]
            last = []
            for angle in angles:
                row = []
                for r, y, shade_k in ((7.994, -.009, .55), (8.02, .004, 1.04),
                                      (8.785, .004, 1.), (8.82, -.009, .44)):
                    row.append(m.vertex((sin(angle)*r, y, cos(angle)*r), Y,
                                        shade("77777a", shade_k * (1 - (i % 3)*.025)), r, angle*8))
                if last:
                    m.connect(last, row)
                last = row
            # Recessed lenses follow the perimeter and stay flush with the apron.
            for y, aperture, half_angle, c, mat in (
                (.009, .117, .090, RUBBER, ALLOY), (.013, .086, .084, BRASS, ALLOY),
                (.018, .057, .079, HONEY, LIGHT),
            ):
                m = meshes[mat]
                prev = []
                for j in range(9):
                    t = (j / 4 - 1) * half_angle
                    row = []
                    for side in SIDES:
                        r = 8.395 + side * aperture * (.68 if j in (0, 8) else 1.)
                        row.append(m.vertex((sin(t)*r, y, cos(t)*r), Y, c, t*8.4, r))
                    if prev:
                        m.connect(prev, row)
                    prev = row
            for side in SIDES:
                for r in (8.15, 8.65):
                    with place(B=yaw(.133*side)):
                        bolt((0, .004, r), r=.042, c=DARK)
                        bolt((0, .017, r), r=.022, c=BRASS)
                with place(B=yaw(side*.111)):
                    bolt((0, .004, 8.39), r=.052, c=IRON)
            if i % 2:
                rounded((0, -.012, 7.38), (1.04, .044, .88), DARK, ALLOY, .114, .01, 2)
                rounded((0, .002, 7.38), (.977, .041, .81), LEAD, ALLOY, .089, .012, 2)
                for side in SIDES:
                    for z in (7.07, 7.69):
                        bolt((side*.4, .023, z), r=.026, c=DARK)
                for x in (-.295, .295):
                    box((x, .025, 7.4), (.055, .015, .15), DARK, ALLOY, 0)
        with place(B=yaw(a + .06)):
            bolt((0, -.305, 9.02), Z, .036, BRASS)


def _rail(path, lamps):
    """Continuous copper guard rail. Stepped newel lamps only at the ends."""
    for y, r, c in ((.195, .014, EDGE), (.39, .016, COPPER), (.64, .029, BRASS)):
        tube([(x, y, z) for x, z in path], r, c, ALLOY, 6)
    for i, (x, z) in enumerate(path):
        if i in lamps:
            turn((x, 0, z), [(0, .11), (.07, .116), (.12, .085), (.51, .067), (.54, .11),
                             (.58, .106)], COPPER, ALLOY, 9)
            cyl((x, .56, z), (x, .81, z), .074, CREAM, LIGHT, 9)
            turn((x, 0, z), [(.8, .087), (.825, .09), (.855, .06)], BRASS, ALLOY, 9)
        else:
            turn((x, 0, z), [(0, .064), (.06, .059), (.095, .031), (.61, .027),
                             (.64, .044), (.67, .035)], COPPER, ALLOY, 7)


# The copper gallery stays behind the pad's leading edge on final approach.
BEACON_X = 11.85
BEACON_Z = .05


def _signal():
    """Riveted enamel float with a Fresnel opal dome, viewed at arm's length."""
    turn(O, [(-3.67, .23), (-3.62, .36), (-3.54, .4), (-3.29, .42),
             (-3.21, .56), (-3.14, .59)], COPPER, ALLOY, 24)
    turn(O, [(-3.25, .52), (-3.19, .63), (-3.13, .75), (-3.04, .77),
             (-2.99, .76)], BURNISHED, ALLOY, 24)
    turn(O, [(-3.04, .69), (-3.01, .79), (-2.915, .80), (-2.89, .69)], HONEY, LIGHT, 24)
    turn(O, [(-2.935, .72, .63), (-2.90, .85), (-2.82, .9), (-2.72, 1.07),
             (-2.60, 1.14), (-2.41, 1.16), (-.18, 1.16), (.12, 1.18)], "315669", ENAMEL, 32)
    for y in (-2.61, -.18):
        turn(O, [(y-.035, 1.13), (y-.024, 1.17), (y+.024, 1.17), (y+.035, 1.14)],
             BURNISHED, ALLOY, 32, False)
    for j in range(8):
        with place(B=yaw(j*pi/4)):
            tube([(0, -2.57, 1.162), (0, -.19, 1.162)], .012, IRON, ALLOY, 5)
            for y in (-2.48, -.31):
                bolt((.12, y, 1.154), Z, .037, BRASS)
                bolt((-.12, y, 1.154), Z, .037, BRASS)
        with place(B=yaw((j+.5)*pi/4)):
            if j % 2:
                for y in (-.97, -1.76):
                    face((0, y, 1.137), .69, .733, .081, RUBBER, ALLOY, .09)
                    face((0, y, 1.175), .63, .69, .06, GUN, ENAMEL, .074)
                    for x in (-.239, .239):
                        for dy in (-.258, .258):
                            bolt((x, y+dy, 1.205), Z, .026, COPPER)
                bolt((0, -.937, 1.204), Z, .076, DARK)
                cyl((0, -.937, 1.236), (0, -.937, 1.262), .047, HONEY, LIGHT, 8)
                box((-.285, -1.23, 1.21), (.083, .118, .034), BRASS, ALLOY)
            else:
                # Set-back exhaust grille.
                face((0, -1.89, 1.151), .49, .496, .049, DARK, ALLOY, .067)
                for k in range(4):
                    box((0, -2.04 + .09*k, 1.182), (.395, .038, .052), GUN, ALLOY, .009)
    turn(O, [(-.125, 1.15), (-.075, 1.26), (.037, 1.27), (.072, 1.34),
             (.128, 1.369), (.20, 1.36), (.24, 1.317), (1.017, 1.317),
             (1.05, 1.36), (1.116, 1.36), (1.185, 1.292), (1.199, 1.11)], COPPER, ALLOY, 40)
    # Broad brushed copper panels with rolled edges. A lighter waist survives
    # the distance LOD even when the small bolts are under one pixel.
    turn(O, [(.243, 1.311), (.277, 1.333, .85), (.321, 1.336, 1.03),
             (.506, 1.339, 1.11), (.853, 1.339, 1.055), (.971, 1.333, .88),
             (1.012, 1.312)], "d7884e", ALLOY, 48, False)
    for y in (.251, .992):
        turn(O, [(y-.041, 1.326), (y-.026, 1.357), (y+.013, 1.359),
                 (y+.029, 1.332)], BRASS, ALLOY, 40, False)
    for y, r, color in ((.19, 1.364, BRASS), (1.046, 1.35, BURNISHED), (1.168, 1.313, BRASS)):
        hoop((0, y, 0), r, .018, color, ALLOY, 40, 5)
    for j in range(16):
        with place(B=yaw(j*pi/8)):
            tube([(0, .252, 1.342), (0, .997, 1.342)], .014, BURNISHED, ALLOY, 5)
            if j % 4 == 0:
                face((0, .634, 1.338), .103, .651, .049, BURNISHED, ALLOY, .023, .009, 1)
                for y in (.401, .872):
                    bolt((0, y, 1.362), Z, .037, BRASS)
            for y in (.326, .899):
                for x in (-.097, .097):
                    bolt((x, y, 1.336), Z, .042, BRASS)
    turn(O, [(1.17, .92), (1.23, 1.112), (1.31, 1.1), (1.34, 1.038)], BURNISHED, ALLOY, 40)
    turn(O, [(1.21, .87), (1.25, .997), (1.33, 1.028), (1.605, 1.01), (1.835, .963),
             (2.08, .832), (2.3, .618), (2.439, .385), (2.511, .124)], MINT, LIGHT, 40)
    for j in range(8):
        with place(B=yaw(j*pi/4)):
            tube([(0, 1.23, 1.029), (0, 1.35, 1.053), (0, 1.626, 1.032),
                  (0, 1.838, .981), (0, 2.092, .847), (0, 2.32, .633),
                  (0, 2.46, .391), (0, 2.54, .118)], .038, BURNISHED, ALLOY, 7)
            bolt((0, 1.862, 1.011), Z, .056, BRASS)
    hoop((0, 1.842, 0), .974, .04, COPPER, ALLOY, 40)
    turn(O, [(2.478, .192), (2.514, .23), (2.552, .224), (2.578, .11),
             (2.623, .054), (2.76, .012)], BRASS, ALLOY, 16)


def _catwalk(side):
    """A short service bridge ends against the tower. Both outer edges have rails."""
    x = 9.939 * side
    rounded((x, -.232, BEACON_Z), (2.41, .38, 1.78), IRON, ALLOY, .09, .044)
    rounded((x, -.042, BEACON_Z), (2.35, .082, 1.59), GUN, FLOOR, .09, .023)
    for i in range(4):
        box((side * (9.172 + i*.389), -.009, BEACON_Z), (.373, .031, 1.56), LEAD, FLOOR, .011)
    for edge in SIDES:
        z = .813 * edge + BEACON_Z
        box((x, -.052, z), (2.444, .19, .116), COPPER, ALLOY, .017)
        _rail([(side*t, z) for t in (8.86, 9.88, 10.79)], [])
        # Trussed knees pick up the mass of each beacon at its lower ring.
        z = .654 * edge + BEACON_Z
        for a, b in [((5.92, -3.35), (10.99, -2.43)), ((10.99, -2.43), (8.59, -.46)),
                     ((8.4, -2.97), (10.83, -.44)), ((8.4, -2.97), (8.08, -.53)),
                     ((5.92, -3.35), (8.08, -.53)), ((8.4, -2.97), (6.49, -.53))]:
            p = side*a[0], a[1], z
            q = side*b[0], b[1], z
            beam(p, q, .181, .232, GUN, ALLOY, .026)
            beam((p[0], p[1], z + edge*.117), (q[0], q[1], z + edge*.117), .119, .022, BURNISHED, ALLOY)
            box(p, (.287, .33, .30), IRON, ALLOY, .034)
            bolt((p[0], p[1], z + edge*.15), (0, 0, edge), .07, BRASS)
        for y in (-.32, -2.37):
            box((side*10.576, y, z), (.55, .39, .383), IRON, ENAMEL, .06)
            bolt((side*10.576, y, z + .192*edge), (0, 0, edge), .076, COPPER)
    # Conduit with enough slack for thermal expansion.
    for offset in (-.17, .17):
        tube([(side*t, y, BEACON_Z+offset) for t, y in (
            (8.33, -.43), (8.61, -.765), (9.18, -1.017), (9.63, -1.14), (10.19, -1.199),
            (10.77, -1.17))], .07, DARK, ALLOY, 7)


def gallery():
    for side in SIDES:
        with place((BEACON_X * side, 0, BEACON_Z)):
            _signal()
        _catwalk(side)
    # Willow's port engine sweeps through the opposite quadrant.
    path = [(-8.837*cos(a), 8.837*sin(a)) for a in (.105, .268, .435, .602, .769, .936, 1.08)]
    path.append((-4.15, 8.94))
    _rail(path, [0, 3, 6, 7])
    tube([(x, .024, z) for x, z in path], .061, IRON, ALLOY, 8)


def _exchanger(lit):
    # Aluminium frames, separate baffles and a recessed amber heat core.
    face(O, 2.74, 1.85, .66, IRON, ENAMEL, .226, .065, 4)
    face((0, .01, -.314), 2.362, 1.492, .111, BURNISHED, ALLOY, .15)
    face((0, .01, -.364), 2.22, 1.34, .106, RUBBER, ENAMEL, .095)
    for y in (-.41, .02, .45):
        face((0, y, -.421), 1.992, .287, .042, "ef8536" if lit else "7f512c",
             LIT if lit else ALLOY, .07)
        if lit:
            for i in range(8):
                box(((i-3.5)*.239, y, -.448), (.151, .228, .05), "ff983d", LIGHT, .018)
    for j in range(15):
        box(((j-7)*.14, .01, -.485), (.066, 1.33, .155), IRON, ALLOY, .016)
    for y in (-.611, -.192, .225, .654):
        box((0, y, -.533), (2.195, .097, .173), GUN, ALLOY, .023)
        box((0, y + .044, -.589), (1.924, .021, .047), COPPER, ALLOY, .009)
    for side in SIDES:
        x = 1.219*side
        for y in (-.68, 0, .68):
            bolt((x, y, -.334), (0, 0, -1), .074, BRASS)
    for i in range(2):
        # Bent copper pipe over a black sleeve, with compression collars.
        x = .81 - .277*i
        run = [(x, -.8, -.055), (x, -1.128, -.055), (x+.08, -1.288 - .22*i, -.055),
               (x+.257, -1.364 - .22*i, -.055), (1.285, -1.364 - .22*i, -.055),
               (1.46, -1.252 - .22*i, -.055), (1.54 + .195*i, -1.061, -.055),
               (1.54 + .195*i, 1., -.055)]
        tube(run, .075, COPPER if i else DARK, ALLOY, 8)
        for j in (-.81, -.53, .59):
            cyl((1.54+.195*i, j, -.055), (1.54+.195*i, j+.147, -.055), .106, GUN, ALLOY, 9)


def _truss(a, b):
    beam(a, b, .275, .308, GUN, ALLOY, .028)
    if a[2] == b[2]:
        beam((a[0], a[1], a[2]-.147), (b[0], b[1], b[2]-.147), .128, .042,
             BURNISHED, ALLOY, .014)


def cold_frame():
    """Longitudinal keel, radial shock absorbers, radiators, and maintenance hatches."""
    turn(O, [(-3.06, 3.04), (-2.98, 3.49), (-2.74, 4.11), (-2.62, 4.26),
             (-1.37, 4.62), (-.849, 6.25), (-.81, 7.54), (-.43, 8.52)], IRON, ENAMEL, 48)
    for y, r in ((-.61, 8.33), (-.798, 7.54), (-2.76, 4.10), (-2.96, 3.524)):
        hoop((0, y, 0), r, .084, COPPER if y == -2.76 else GUN, ALLOY, 48, 6)
    for i in range(20):
        with place(B=yaw(tau*i/20)):
            beam((0, -.61, 8.82), (0, -1.46, 4.3), .201, .175, GUN, ALLOY, .018)
            beam((0, -1.46, 4.3), (0, -.51, 5.88), .20, .138, BURNISHED, ALLOY)
            box((0, -.58, 8.44), (.42, .267, .612), IRON, ALLOY, .055)
            for s in SIDES:
                bolt((s*.095, -.715, 8.46), (0, -1, 0), .04, COPPER)
    # Keep a real void between the skirt and the heat exchangers.
    for j in range(8):
        with place(B=yaw(tau*j/8)):
            with place((0, -1.82, -5.21)):
                if j % 2 == 0:
                    _exchanger(j != 4)
                else:
                    face((0, .07, 0), 2.672, 1.52, .71, GUN, ENAMEL, .234)
                    for s in SIDES:
                        face((s*.616, .07, -.37), 1.077, 1.272, .135, LEAD, ALLOY, .105)
                        for y in (.452, -.315):
                            box((s*.616, y, -.442), (.904, .044, .04), IRON, ALLOY)
                        if s < 0:
                            box((s*.616, .16, -.448), (.098, .09, .027), MINT, LIGHT)
                for s in SIDES:
                    cyl((s*1.12, .74, .09), (s*1.12, 1.37, .09), .18, IRON, ALLOY)
                    cyl((s*1.12, .90, .09), (s*1.12, 1.04, .09), .19, COPPER, ALLOY)
                    beam((s*1.12, -.53, .09), (s*1.12, .066, 1.281), .27, .25, IRON, ALLOY)
    for side in SIDES:
        # Tall forward braces, clearly legible against the black sky.
        knee = (side*4.93, -3.53, -4.32)
        for top in ((side*4.93, -.46, -7.19), (side*4.93, -.48, -3.09),
                    (side*6.89, -.45, -4.32), (side*2.83, -2.18, -4.32),
                    (side*5.94, -3.35, -.59)):
            _truss(knee, top)
        box(knee, (.455, .53, .475), IRON, ALLOY, .048)
        for x in (-.113, .113):
            bolt((knee[0]+x, -3.49, -4.558), (0, 0, -1), .071, BRASS)
    turn(O, [(-3.53, 1.41), (-3.49, 1.89), (-3.085, 2.428), (-2.91, 2.525)], DARK, ALLOY, 32)
    hoop((0, -3.448, 0), 1.911, .048, MINT, LIT, 32)
    for j in range(9):
        with place(B=yaw(tau*j/9)):
            box((0, -3.42, 2.066), (.343, .14, .476), GUN, ALLOY, .029)
    # Two spines carry the habitable end of the station. Open web trusses
    # leave a line of stars visible between the pad and the platform.
    rounded((0, -.713, 17.353), (8.221, .39, 18.329), IRON, ENAMEL, .51, .12)
    rounded((0, -1.135, 18.834), (5.877, .657, 14.961), DARK, ENAMEL, .67, .16)
    for side in SIDES:
        x = 3.4*side
        _truss((x, -2.93, 4.23), (x, -2.28, 19.76))
        _truss((x, -2.28, 19.76), (x, -.59, 26.30))
        for i in range(10):
            p = (x, -.71 if i%2 else -2.93+.081*i, 4.23+1.55*i)
            q = (x, -.71 if not i%2 else -2.93+.081*(i+1), 4.23+1.55*(i+1))
            _truss(p, q)
            box(p, (.512, .409, .38), GUN, ALLOY, .049)
            bolt((p[0]+side*.256, p[1], p[2]), (side, 0, 0), .09, BRASS)
        for i in range(3):
            x0 = side*(1.14 + .34*i)
            tube([(x0, -1.46, 2.51), (x0, -1.91, 8.58), (x0, -1.91, 15.571),
                  (x0, -1.723, 18.91), (x0, -.722, 24.51)], .133, [IRON, COPPER, GUN][i], ALLOY)
            for z in (10.835, 12.993):
                cyl((x0, -1.91, z), (x0, -1.91, z+.29), .18, GUN, ALLOY)
    for z in (9.38, 14.716, 19.17):
        box((0, -2.062, z), (6.814, .21, .496), GUN, ALLOY, .022)


def apron():
    _landing_disc()
    gallery()
