# SPDX-License-Identifier: GPL-3.0-or-later
"""Tensioned field shelters and the survey repeater, in walking metres."""
from kit import *  # noqa: F401, F403


def tent(style):
    # Tunnel, steep alpine ridge and bowed, slightly lifted eaves. The three
    # rib patterns share the same pegs, transport skid and door hardware.
    peak = (2.05, 2.46, 2.19)[style]
    half = 1.27

    def skin(t, z):
        t_abs = abs(t)
        x = (1-(1-t_abs)**1.65) * (1.074 if t > 0 else -1.074)
        top = [1-t_abs**2.05, (1-t_abs)**.72, 1-.60*t_abs-t_abs**5*.40][style]
        seam = (.033+.034*t_abs)*sin(z/half*pi*2)**2
        return x*(1-seam*.24), .089+(peak-.089)*top-seam, z

    box((0, .044, 0), (2.139, .088, 2.558), INK, ENAMEL, .016)
    stations = [-1, -.88, -.77, -.68, -.65, -.55, -.42, -.30, -.26,
                -.17, 0, .17, .26, .30, .42, .55, .65, .68, .77, .88, 1]
    for j in range(12):
        z = half*(j/6-1)
        dz = half/6
        for i, t in enumerate(stations[:-1]):
            u = stations[i+1]
            m = abs((u+t)/2)
            c, mat = (IVORY, CANVAS) if .26 < m < .68 else (WHITE, FLY)
            if .65 < m < .68 or .26 < m < .30 or m > .88:
                c, mat = WHITE, TRIM
            panel(skin(t, z), skin(u, z), skin(u, z+dz), skin(t, z+dz), c, mat)

    for z in [-half, -half/2, 0., half/2, half]:
        ring = [skin(t, z) for t in stations]
        tube(ring, .028, INK, ENAMEL, 6)
        for s in SIDES:
            p = skin(s, z)
            socket((p[0], 0, z), .043, .17, BRASS, ALLOY)
    for s in SIDES:
        for z in (-half, 0, half):
            anchor = (1.288*s, .051, z*1.077)
            tube([anchor, skin(.52*s, z)], .011, ROPE, CORD, 5)
            socket((anchor[0], 0, anchor[2]), .037, .089, BRASS, ALLOY)
        # Inset front and end walls keep the rolled fly and edge stitching proud.
        z = s*(half-.023)
        for i, t in enumerate(stations[:-1]):
            a, b = skin(t, z), skin(stations[i+1], z)
            panel(a, b, (b[0], .084, z), (a[0], .084, z),
                  "efd0a1", CANVAS, scale(Z, s))
        # A lit porthole in the back and a round vent above the zip.
        point = (0, 1.61 if s < 0 else 1.12, s*(half+.002))
        with place(point, pitch(pi*s/2)):
            r = .109 if s < 0 else .307
            face(O, Y, r, MILK, GLOW, 14)
            hoop((0, .015, 0), r, .023, WHITE, HULL, 16)
            beam((-r, .021, 0), (r, .021, 0), .028, .018, COPPER, ALLOY, .004)

    z = -half-.012
    # Closed zip, with a rolled rain fly lashed above it. No false doorway.
    for s in SIDES:
        panel((0, .09, z), (.556*s, .09, z), (.409*s, 1.35, z),
              (0, 1.35, z), WHITE, FLY, scale(Z, -1))
        beam((.564*s, .09, z), (.409*s, 1.35, z), .044, .039, IVORY, CANVAS)
        cyl((.37*s, 1.386, z-.045), (.45*s, 1.386, z-.045), .081, COPPER, ALLOY, 9)
    box((0, .713, z-.011), (.028, 1.252, .026), INK, ENAMEL, .006)
    box((.019, 1.12, z-.028), (.024, .091, .027), BRASS, ALLOY, .006)
    cyl((-.58, 1.386, z-.045), (.58, 1.386, z-.045), .072, IVORY, CANVAS, 9)
    for s in SIDES:
        tube([(.762*s, .952, z), (.803*s, 1.049, z-.112), (.803*s, .961, z-.201)],
             .017, BRASS, ALLOY, 6)
        lantern((.803*s, .839, z-.201), .59)


def camp():
    # Survey pickup boxes and air bottles stay outside both the access lane
    # and the sleeping modules' guys, leaving the zipper ends accessible.
    for p, w, h, d, dye in [
        ((2.315, 0, 2.55), .91, .46, .81, "cf5933"),
        ((2.315, .47, 2.55), .77, .416, .66, IVORY),
        ((2.24, 0, 3.458), .832, .526, .73, WHITE),
        ((7.471, 0, 3.523), .83, .547, 1.23, "f2a842"),
        ((8.503, 0, 3.523), .97, .585, 1.23, WHITE),
        ((8.503, .596, 3.523), .78, .413, .793, IVORY),
        ((9.632, 0, -3.191), .83, .66, 1.32, WHITE),
    ]:
        trunk(p, w, h, d, dye)
    for j in range(4):
        bottle((7.256+.414*j, 0, 2.61), .767, IVORY if j % 2 else "e06f37")

    # Three-sided lattice keeps the wind area down. Power and signal cables
    # go to a visible field battery and the operator's radio desk.
    with place((3.38, 0, -2.94)):
        socket(O, .47, .15, IRON)
        socket((0, .141, 0), .38, .14, BRASS, ALLOY)

        def post(i, t):
            return (cos(tau*i/3)*(.36-.215*t), .23+2.826*t,
                    sin(tau*i/3)*(.36-.215*t))

        for i in range(3):
            cyl(post(i, 0), post(i, 1), .058, INK, ENAMEL, 9)
            for j in range(5):
                a, b = j/5, (j+1)/5
                cyl(post(i, a), post(i+1, a), .033, BRASS, ALLOY, 6)
                cyl(post(i+j%2, a), post(i+1-j%2, b), .027, IVORY, ENAMEL, 6)
        socket((0, 2.848, 0), .213, .198, INK)
        socket((0, 3.046, 0), .157, .061, MINT, LIGHT)
        trunk((-.784, 0, -.015), .48, .59, .64, WHITE)
        tube([(-.821, .551, .01), (-.728, .8, .144), (-.331, .87, .147),
              (-.173, 1.42, .031), (-.02, 2.931, 0)], .026, INK, CORD, 7)
        tube([(.038, 2.93, 0), (.023, 1.541, .05), (.244, .745, .068),
              (.394, .392, .048), (.482, .372, .043), (.544, .42, .04),
              (.548, .499, .04)], .021, RED, CORD, 6)
        cyl((.548, .448, .04), (.548, .494, .04), .037, BRASS, ALLOY, 8)
        with place((.667, 0, 0)):
            seat(O, .476)
            rounded((0, .557, 0), (.393, .183, .723), INK, ENAMEL, .063, .028, 2)
            box((0, .661, .086), (.297, .039, .353), BRASS, ALLOY, .009)
            m = meshes[TRACE]
            m.quad(*(m.vertex((u*.26-.13, .683, v*.312-.07), Y, WHITE, u, v)
                     for u, v in [(0, 0), (1, 0), (1, 1), (0, 1)]))
            for i in range(6):
                box((-.078+.026*i, .65, -.218), (.011, .018, .142), IRON, ALLOY, .004)
            for z in (-.178, -.26):
                socket((.066, .647, z), .034, .077, BRASS, ALLOY)
        # Folding aerial carries a small streamer with no lettering.
        cyl((-.844, .47, -.12), (-.844, 2.55, -.12), .026, BRASS, ALLOY, 7)
        with place((-.844, 2.25, -.12), yaw(pi)):
            pennon(O, .771, .304)
        socket((-.844, 2.49, -.12), .051, .102, MILK, LIGHT)


def dish():
    # Pivot is 3.107 m above the base. The flared lip, rear ribs and
    # collector struts turn as a unit without touching the fixed aerial.
    socket(O, .18, .17, BRASS, ALLOY)
    cyl((0, .17, 0), (0, .551, 0), .087, IRON, ALLOY, 10)
    with place((0, .472, 0), roll(.926)):
        def bowl(r, angle):
            return r*cos(angle), .61*r*r+.028, r*sin(angle)

        for i in range(20):
            a, b = tau*i/20, tau*(i+1)/20
            for r in [0, .226, .452, .678]:
                s = r+.226
                c, mat = (WHITE, HULL) if i % 5 == 0 else (IVORY, ENAMEL)
                panel(bowl(r, a), bowl(s, a), bowl(s, b), bowl(r, b), c, mat)
            if i % 2 == 0:
                tube([bowl(.226*j, a) for j in range(5)], .021, INK, ALLOY, 5)
            if i % 5 == 0:
                cyl(bowl(.834, a), (0, .815, 0), .02, BRASS, ALLOY, 6)
        hoop((0, .527, 0), .904, .041, BRASS, ALLOY, 20)
        socket((0, -.091, 0), .172, .172, INK)
        socket((0, .75, 0), .105, .14, WHITE, HULL)
        socket((0, .89, 0), .074, .059, MINT, LIGHT)
