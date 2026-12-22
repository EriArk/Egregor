# SPDX-License-Identifier: GPL-3.0-or-later
"""Pressure hull wrapped around the L-shaped western passenger and galley decks."""
from math import cos, pi, sin, tau

from foundry import (ALLOY, ENAMEL, FLOOR, GLASS, LIGHT, O, X, Y, Z, add, beam, box,
                     cyl, meshes, norm, pitch, place, roll, shade, tube, turn, yaw)
from .profiles import loop, plate, profile, table
from .fittings import BRASS, COPPER, HONEY, IVORY, NAVY, TEAL, rivet, star

HULL, LEAD, VENT = '206267', '4c6370', '17252b'
FRONT = (-14.68, -12.03, -9.42, -4.)
REAR = (-6.816, -4.)
R = 1.12
RIDGE = 18.855
SLOPE = .668 / (RIDGE-15.35)
CORNERS = ((-14.68, 16.47, R, -pi),
           (-14.88, 27.40, .92, pi*.5), (-11.23, 27.40, .92, 0))


def edge(offset, doorway=False):
    """Continuous sill contour from the forward seam round to the aft seam."""
    yield -4., 15.35-offset, 0, -1
    for i,(x, z, r, a0) in enumerate(CORNERS):
        if i==1:
            yield -15.8-offset, RIDGE, -1, 0
            if doorway:
                yield -15.8-offset, 19.486, -1, 0
                yield -15.8-offset, 22.36, -1, 0
        for j in range(15):
            a = a0 + pi*.5*(1-j/14)
            u, v = cos(a), sin(a)
            yield x+(r+offset)*u, z+(r+offset)*v, u, v
    yield -10.31+offset, 22.36+offset, 1, 0
    yield -10.31+offset, 22.36+offset, 0, 1
    yield -4., 22.36+offset, 0, 1


def band(shape, c, mat=ENAMEL):
    """(height, outward expansion, slope of normal, local tint)."""
    m = meshes[mat]
    # The boarding lounge and the recital room share a flush threshold.
    door = shape[-1][0] < .4
    last = []
    for height, offset, slope, tint in shape:
        ring = []
        for x, z, u, v in edge(offset, door):
            if door and z == 19.486:
                split = len(ring)+1
            n = norm((u, slope, v))
            ring.append(m.vertex((x, height, z), n, shade(c, tint), x+.76*z, height))
        if last:
            if door:
                m.connect(last[:split], ring[:split])
                m.connect(last[split:], ring[split:])
            else:
                m.connect(last, ring)
        last = ring


def deck_cap(height, offset, c, mat, up):
    """Close the L using its two convex deck patches with an identical edge."""
    m = meshes[mat]
    n = (0, 1 if up else -1, 0)
    for x0, x1, z0, z1, radii in [
        (-15.8-offset, -4., 15.35-offset, 22.36+offset, (0, R+offset, 0, 0)),
        (-15.8-offset, -10.31+offset, 22.36+offset, 28.32+offset, (0, 0, .92+offset, .92+offset))
    ]:
        mx, mz = (x0+x1)/2, (z0+z1)/2
        mid = m.vertex((mx, height, mz), n, c, mx, mz)
        ring = []
        points = [(mx+x,mz-y) for x,y,u,v in loop(x1-x0,z1-z0,radii,14)]
        for i,(x,z) in enumerate(points):
            x0,z0 = points[i-1]
            if (z0-RIDGE)*(z-RIDGE)<0:
                # The pitched forward roof meets the flat return on this seam.
                xx = x0+(x-x0)*(RIDGE-z0)/(z-z0)
                ring.append(m.vertex((xx,height,RIDGE),n,c,xx,RIDGE))
            ring.append(m.vertex((x,height,z), n, c, x,z))
        for j in range(len(ring)):
            m.tri(mid, ring[j-1], ring[j])


def pressure_skin():
    deck_cap(-.58, -.36, VENT, ALLOY, False)
    deck_cap(0, .11, '293742', FLOOR, True)
    band([(-.581, -.36, -10, .69), (-.548, -.21, -2, .82),
          (-.428, .052, -1, .91), (-.32, .142, -.42, .95),
          (-.15, .175, -.08, 1), (.061, .164, .14, 1),
          (.181, .14, .26, 1.09), (.222, .101, .68, 1)], HULL)
    band([(-.18, .172, -.32, .87), (-.158, .182, 0, 1),
          (-.119, .183, .1, 1), (-.103, .171, .54, 1.09)], COPPER, ALLOY)
    band([(.138, .144, -.5, 1.06), (.159, .167, 0, .78),
          (.203, .14, .46, .84), (.245, .108, .69, 1)], NAVY)
    band([(.215, .134, -.34, .67), (.24, .142, 0, 1),
          (.292, .135, .44, 1), (.31, .1, .9, 1.2)], BRASS, ALLOY)
    deck_cap(2.51, .095, IVORY, ENAMEL, False)
    band([(2.257, .091, -.55, .73), (2.278, .143, -.22, 1),
          (2.316, .143, .21, 1), (2.34, .137, .77, 1.08)], BRASS, ALLOY)
    band([(2.315, .104, -.63, .7), (2.361, .18, -.34, .86),
          (2.468, .223, -.16, .96), (2.547, .223, .093, 1),
          (2.659, .18, .42, 1.05), (2.776, .085, .81, 1.05),
          (2.889, -.063, 1.63, 1.03), (2.983, -.251, 2.6, 1),
          (3.041, -.467, 7.5, .96)], HULL)
    band([(2.447, .219, -.22, .89), (2.462, .236, 0, 1),
          (2.495, .236, 0, 1), (2.508, .217, .45, 1.03)], NAVY, ALLOY)
    band([(2.658, .173, -1.1, 1), (2.666, .184, -.036, 1),
          (2.683, .172, .47, 1.11)], COPPER, ALLOY)
    deck_cap(3.041, -.467, '276468', ENAMEL, True)


def pane(width):
    """Flush pressure pane. Positive Z faces the occupants, negative Z the apron."""
    with place((0, 1.355, 0)):
        h = 1.83
        w = width-.13
        for s in (-1, 1):
            profile(O, [(width, 2.71, 0, .105*s, 0, s), (w, h, .298, .105*s, 0, s)],
                    TEAL, ENAMEL, 8)
            profile(O, [(w+.034, h+.034, .315, .105*s, .64, .54*s),
                        (w+.018, h+.018, .307, .128*s, .1, s),
                        (w-.026, h-.026, .285, .128*s, -.15, s),
                        (w-.061, h-.061, .267, .107*s, -.88, .24*s),
                        (w-.062, h-.062, .267, .058*s, -1, 0)], BRASS, ALLOY, 8)
            profile(O, [(w-.058, h-.058, .269, .078*s, -.08, s),
                        (w-.095, h-.095, .248, .058*s, -.6, s),
                        (w-.121, h-.121, .236, .024*s, -1, .24*s),
                        (w-.121, h-.121, .236, 0, -1, 0)], VENT, ENAMEL, 8)
            for j in (-1, 1):
                for dy in (-1, 1):
                    rivet((j*(width*.5-.113), dy*.852, .107*s), .022,
                          COPPER, (0, 0, s))
        m = meshes[GLASS]
        m.quad(*[m.vertex((u*w*.5, v*h*.5, 0), Z, 'b9d5dc', u*.5+.5, v*.5+.5)
                 for u,v in [(-1,-1), (1,-1), (1,1), (-1,1)]])
    table((0, .401, .136), (width-.016, .047, .119), COPPER, ALLOY, .036, .008)


def turn_corner(x, z, r, angle, transparent):
    """Wrap the horizontal bands and glazing around a true quarter circle."""
    def curved(shape, c, mat):
        previous = []
        m = meshes[mat]
        for y, inset, y_norm, radial in shape:
            row = []
            for j in range(15):
                a = angle + (pi*.5*j/14)
                u, v = cos(a), sin(a)
                p = x+(r+inset)*u, y, z+(r+inset)*v
                n = norm((u*radial, y_norm, v*radial))
                row.append(m.vertex(p, n, c, j/14, y*.5))
            if previous:
                m.connect(previous, row)
            previous = row

    if transparent:
        curved([(.428, 0, 0, -1), (2.28, 0, 0, -1)], 'b9d5dc', GLASS)
    for s in (-1, 1):
        d = .105*s
        if transparent:
            curved([(0, d, 0, s), (.435, d, 0, s)], TEAL, ENAMEL)
            curved([(2.268, d, 0, s), (2.51, d, 0, s)], TEAL, ENAMEL)
            for top in (-1, 1):
                curved([(1.355+top*.951, d, 0, s),
                        (1.355+top*.926, .134*s, 0, s),
                        (1.355+top*.884, .134*s, -top, s),
                        (1.355+top*.868, 0, -top, 0)], BRASS, ALLOY)
        else:
            curved([(0, d, 0, s), (2.51, d, 0, s)], IVORY if s<0 else TEAL, ENAMEL)
            for y in (.156, 2.167):
                curved([(y, d, 0, s), (y+.028, d*1.24, 0, s),
                        (y+.082, d*1.24, 0, s), (y+.097, d, 0, s)], BRASS, ALLOY)
    if transparent:
        for a in (angle, angle+pi*.5):
            with place((x+r*cos(a), 1.274, z+r*sin(a)), yaw(-a-pi*.5)):
                plate(O, (.14, 2.473, .229), TEAL, ENAMEL, .056, .014)
                box((0, .02, .114), (.047, 2.302, .035), COPPER, ALLOY, .008)


def walls():
    for left, right in zip(FRONT, FRONT[1:]):
        with place(((left+right)*.5, 0, 15.35)):
            pane(right-left)
    with place(((REAR[0]+REAR[1])*.5, 0, 22.36), yaw(pi)):
        pane(REAR[1]-REAR[0])
    with place((-15.8, 0, 17.978), yaw(pi/2)):
        box((0, 1.263, 0), (3.016, 2.526, .214), TEAL, ENAMEL, 0)
    for z0, z1 in [(22.36, 24.88), (24.88, 27.4)]:
        with place((-15.8, 0, (z0+z1)/2), yaw(pi/2)):
            pane(z1-z0)
    for z0, z1 in [(22.36, 24.88), (24.88, 27.4)]:
        with place((-10.31, 0, (z0+z1)/2), yaw(-pi/2)):
            pane(z1-z0)
    for j, corner in enumerate(CORNERS):
        turn_corner(*corner, j==0)
    for x0, x1, z in [(-15.8, -13.78, 22.36), (-11.52, -6.816, 22.36),
                      (-14.88, -11.23, 28.32)]:
        x = (x0+x1)*.5
        w = x1-x0
        box((x, 1.255, z), (w, 2.51, .209), IVORY, ENAMEL, 0)
        box((x, .108, z-.108), (w, .216, .045), TEAL, ENAMEL, .012)
        box((x, .216, z-.112), (w, .027, .047), BRASS, ALLOY, .005)
    # No daylight through the lintel above the canteen arch.
    box((-12.65, 2.346, 22.36), (2.266, .345, .209), IVORY, ENAMEL, 0)


def fixtures(p, angle=0):
    """Small amber identification lights housed in inset eyebrow panels."""
    with place(p, yaw(angle)):
        plate((0, 2.547, -.219), (.846, .101, .053), NAVY, ALLOY, .05, .011)
        plate((0, 2.546, -.247), (.633, .047, .028), HONEY, LIGHT, .022, .004)
        for s in (-1, 1):
            rivet((s*.357, 2.547, -.248), .013, BRASS, (0, 0, -1))
        plate((0, .031, -.164), (.237, .108, .057), LEAD, ALLOY, .022)
        for j in range(3):
            box((-.062+.062*j, .031, -.194), (.024, .073, .012), BRASS, ALLOY, .003)


def vent(p, w, h):
    with place(p):
        table(O, (w, .137, h), TEAL, ENAMEL, .17, .024)
        table((0, .077, 0), (w-.094, .051, h-.094), COPPER, ALLOY, .128, .01)
        table((0, .111, 0), (w-.144, .035, h-.144), VENT, ALLOY, .096, .006)
        count = int((w-.24)/.131)
        for j in range(count):
            x = (j-(count-1)*.5) * ((w-.248)/count)
            with place((x, .142, 0), roll(.321)):
                box(O, (.087, .064, h-.241), LEAD, ALLOY, .013)


def keel():
    # Each tapered web lands on the western spine beneath arrivals. Through
    # the open bays the viewer can still see the smaller service manifold.
    for z, low_y in ((15.94,-2.44), (21.61,-1.81)):
        points = [(-15.057,-.554,z), (-12.384,-1.584,z), (-9.774,-1.811,z),
                  (-7.194,-1.934,z), (-3.4,low_y,z)]
        for j,(a,b) in enumerate(zip(points,points[1:])):
            beam(a,b,.256,.297,LEAD,ALLOY,.026)
            beam(add(a,(0,0,-.137)),add(b,(0,0,-.137)),.123,.054,COPPER,ALLOY,.014)
            if j:
                crown = ((a[0]+b[0])*.5,-.55,z)
                beam(a,crown,.207,.197,NAVY,ALLOY,.019)
                beam(b,crown,.194,.191,LEAD,ALLOY,.019)
                box(crown,(.406,.198,.394),LEAD,ALLOY,.032)
            box(b,(.47,.416,.379),NAVY,ALLOY,.04)
            cyl(add(b,(0,0,-.178)),add(b,(0,0,-.214)),.113,COPPER,ALLOY,10)
            rivet(add(b,(0,0,-.216)),.067,BRASS,(0,0,-1),8)
        if z>20:
            for start_x in (-12.384,-9.774):
                beam((start_x,-1.62,z),(-13.058,-.512,27.482),.191,.204,LEAD,ALLOY,.019)
    for x, y in ((-12.384,-1.584),(-9.774,-1.811),(-7.194,-1.934)):
        beam((x,y,15.94),(x,y,21.61),.212,.167,NAVY,ALLOY,.023)
        for s in (-1,1):
            beam((x,y,18.81),(x+.24,-.479,18.81+2.068*s),.142,.146,LEAD,ALLOY,.023)
    for x in (-14.313,-11.659):
        with place((x,-.578,25.62)):
            turn(O,[(-.512,.368),(-.376,.483),(-.089,.542),(.06,.616)],NAVY,ALLOY,20)
            turn(O,[(-.506,.374),(-.449,.424),(-.431,.429)],COPPER,ALLOY,20,False)
            for i in range(10):
                with place(O,yaw(tau*i/10)):
                    box((.528,-.156,0),(.048,.263,.128),LEAD,ALLOY,.012)


def outside():
    for x in (-13.27, -10.73, -8.12, -5.581):
        fixtures((x, 0, 15.35))
    for z in (17.9, 23.634, 26.104):
        fixtures((-15.8, 0, z), pi*.5)
    for z in (23.634, 26.104):
        fixtures((-10.31, 0, z), -pi*.5)
    for x, z in [(-8.26, 22.36), (-5.492, 22.36), (-13.064, 28.32)]:
        fixtures((x, 0, z), pi)
    # Hardware remains visible in departure, including the underside of the wing.
    for i in range(5):
        x = -14.287+i*2.226
        for z in (RIDGE-1.445, RIDGE+1.445):
            table((x,3.043,z), (2.211,.036,2.869),
                  shade(HULL,1.018+i%2*.052), ENAMEL,.119,.014)
        for z in (16.081, 21.601):
            for s in (-1, 1):
                rivet((x+s*.952, 3.061, z), .034, BRASS, Y)
        for y, z in ((-.48, 16.0), (-.48, 21.86)):
            beam((x+.141, y, z), (x+1.863, -1.352, 18.82), .168, .162, LEAD, ALLOY, .021)
            beam((x+1.963, y, z), (x+1.863, -1.352, 18.82), .172, .185, NAVY, ALLOY, .024)
        if i>0:
            box((x+.014, -.998, 18.82), (2.328, .909, .821), NAVY, ALLOY, .098)
            for j in range(8):
                box((x-.923+j*.264, -1.029, 18.812), (.111, .92, .933),
                    LEAD, ALLOY, .027)
    table((-13.085, 3.041, 24.995), (4.256, .034, 5.251), HULL, ENAMEL, .17, .013)
    vent((-13.278, 3.063, 18.571), 2.585, 2.239)
    vent((-8.287, 3.063, 20.375), 2.455, 1.644)
    vent((-12.897, 3.061, 25.609), 3.178, 1.961)
    for x,z,r in [(-10.164, 17.29, .832), (-13.084, 22.013, .74)]:
        with place((x, 3.036, z)):
            turn(O, [(0, r), (.15, .972*r), (.213, .874*r)], IVORY, ENAMEL, 30)
            turn(O, [(.181, .963*r), (.216, .942*r), (.241, .855*r)], COPPER, ALLOY, 30)
            turn(O, [(.24, .721*r), (.28, .683*r), (.304, .512*r)], TEAL, ENAMEL, 30)
            for i in range(10):
                with place(O, yaw(tau*i/10)):
                    rivet((.791*r, .243, 0), .036, BRASS, Y)
    with place((-14.285, 3.01, 21.57)):
        turn(O, [(0, .326), (.167, .296), (.237, .148)], TEAL, ENAMEL)
        for x, h in ((-.107, .691), (.091, .934)):
            cyl((x, .163, 0), (x, h, 0), .022, LEAD)
            cyl((x, h, 0), (x, h+.096, 0), .031, BRASS)
            cyl((x, h+.096, 0), (x, h+.123, 0), .033, HONEY, LIGHT)

    for x, z, w in ((-13.055, 28.431, 3.303), (-8.554, 22.471, 2.96)):
        with place((x, 1.283, z)):
            plate(O, (w, 1.612, .107), NAVY, ENAMEL, .177, .026)
            plate((0, 0, .047), (w-.113, 1.5, .077), COPPER, ALLOY, .166, .016)
            plate((0, 0, .085), (w-.161, 1.432, .073), VENT, ALLOY, .143, .012)
            for j in range(8):
                with place((0, -.553+j*.159, .141), pitch(-.3)):
                    box(O, (w-.313, .093, .132), LEAD, ALLOY, .021)
    # Rear face of the schedule board also services the local intake duct.
    with place((-15.907, 1.343, 17.98), yaw(-pi/2)):
        plate(O, (2.684, 1.696, .151), IVORY, ENAMEL, .169, .019)
        for s in (-1, 1):
            plate((s*.961, 0, .085), (.497, 1.301, .089), TEAL, ENAMEL, .116, .016)
            for j in range(6):
                box((s*.961, -.42+j*.17, .141), (.365, .094, .053), VENT, ALLOY, .009)
        star((0, 0, .072), .407)


def shell():
    pressure_skin()
    walls()
    outside()
    keel()


def transom():
    # Close the narrow wedge over the hall partition. This surface stays
    # below the upper deck, and never intrudes into the lift shaft.
    box((-4.028,2.782,17.091),(.054,.584,3.497),IVORY,ENAMEL,.008)
    box((-4.064,2.498,17.091),(.054,.04,3.497),COPPER,ALLOY,.008)
    for z in (15.591,16.102,16.613,17.124,17.635,18.146):
        rivet((-4.056,2.557,z),.015,BRASS,(-1,0,0))


def raise_canopy():
    """Lift the south transom in one continuous rake, including its lights.

    The Wayfarer sits 5.35 m above the pad datum. A ray from the mechanic's
    shoulder to the crown crosses the front wall above 2.8 m. The finished
    reveal is 2.96 m. Thin the outer fascia towards the observation floor
    at 3.348 m while keeping the deck, furniture and rear roof level.
    """
    for mesh in meshes:
        for i in range(0,len(mesh.pos),3):
            y,z = mesh.pos[i+1],mesh.pos[i+2]
            if z>=RIDGE or y<=1.64:
                continue
            # First lengthen the shoulders, then reduce the return above them.
            if y<2.22:
                derivative = (3.348-2.22)/(2.22-1.64)
                dy = (y-1.64)*derivative
            else:
                derivative = -1.
                dy = 3.348-y
            gain = (RIDGE-z)*SLOPE
            mesh.pos[i+1] += gain*dy
            # Inverse transpose of the local slope, preserving specular bevels.
            nx,ny,nz = mesh.nrm[i:i+3]
            ny /= 1+derivative*gain
            nx,ny,nz = norm((nx,ny,nz+ny*SLOPE*dy))
            mesh.nrm[i],mesh.nrm[i+1],mesh.nrm[i+2] = nx,ny,nz
