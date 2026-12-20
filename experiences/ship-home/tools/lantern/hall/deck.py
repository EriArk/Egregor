# SPDX-License-Identifier: GPL-3.0-or-later
"""Pressure shell, window reveals, upper service bays and the branching deck inlay."""
from hall.metalwork import *

MARINE = "46545f"
LINE = "247977"


def inset(points, level=.01):
    """Flush inlay follows a common centreline. Offsets define real brass edges."""
    for offset, width, color, mat in (
        (-.059, .018, BRASS, ALLOY), (0, .10, LINE, ENAMEL), (.059, .018, BRASS, ALLOY)
    ):
        m = meshes[mat]
        last = []
        for i, (x, z, nx, nz) in enumerate(points):
            row = []
            for edge in (-.5, .5):
                t = offset + edge*width
                row.append(m.vertex((x+nx*t, level, z+nz*t), Y, color, edge, i))
            if last:
                m.connect(last, row)
            last = row


def floor():
    # The substrate closes all panel gaps. Visual bevels rise only five millimetres.
    for w, start, end, columns, rows in ((3.68, 9.18, 13, 2, 3), (8, 13, 26.56, 5, 9)):
        box((0, -.17, (end+start)*.5), (w, .34, end-start), "27343a", FLOOR, 0)
        dx, dz = w/columns, (end-start)/rows
        for i in range(columns):
            x = (i+.5)*dx-w*.5
            for j in range(rows):
                z = start+(j+.5)*dz
                tint = shade(MARINE, (.99, 1.01, 1.04, 1.025)[(i+3*j)%4])
                # Perfectly axial cap normals keep the lamp reflection smooth
                # all the way across the deck. Roll only the outer seven mm.
                rounded((x, -.009, z), (dx-.013, .028, dz-.013), tint, FLOOR, .061, .007, 3)
                for sx in (-1, 1):
                    for sz in (-1, 1):
                        rivet((x+sx*(dx*.5-.083), .005, z+sz*(dz*.5-.08)), .014, "a07c57", Y)
            if i:
                box((x-.5*dx, .002, (start+end)*.5), (.008, .003, end-start), "997045", ALLOY, 0)
        for j in range(1, rows):
            box((0, .0028, start+j*dz), (w-.01, .002, .008), "956944", ALLOY, 0)

    # A pressure-door sill is dark and continuous. The guide lights are small
    # enough for the captain's optional amber route chips to remain distinct.
    for z in (9.32, 13.0):
        for edge in (-1, 1):
            box((0, .009, z+.084*edge), (1.98, .006, .027), BRASS, ALLOY, .002)
        box((0, .008, z), (1.98, .004, .132), DARK, ALLOY, 0)
        for i in range(-7, 8):
            box((i*.095, .0115, z), (.064, .004, .092), STEEL, ALLOY, .001)

    # Blend the main tracks into the paired lines at the lounge threshold.
    for a, b in ((9.42, 12.90), (13.10, 16.38)):
        for x in (-.8, .8):
            inset([(x, a, 1, 0), (x, b, 1, 0)])
    def through(z):
        t = min(1, max(0, (z-16.38)/3.65))
        # Continuous tangent on both approaches to the narrowing portal.
        x = .8 - .30*t*t*(3-2*t)
        slope = .30*6*t*(1-t)/3.65
        nx = 1/sqrt(1+slope*slope)
        return (x, z, nx, slope*nx)

    inset([through(16.38+3.65*i/24) for i in range(25)] + [through(23.91)])
    # Branch to the counter, with a matching brass end cap at the toe rail.
    branch = []
    for i in range(25):
        t = i/24
        slope = 1.72*6*t*(1-t)/3.15
        nx = 1/sqrt(1+slope*slope)
        branch.append((.8+1.72*t*t*(3-2*t),16.38+3.15*t,nx,-slope*nx))
    branch.append((2.52,19.944,1,0))
    inset(branch, .0112)
    for side, z in ((1, 16.38), (-1, 21.34)):
        bend = []
        for i in range(25):
            a = i*pi/48
            bend.append((-2.45+1.65*cos(a), z+side*1.65*sin(a), cos(a), side*sin(a)))
        inset(bend + [(-4, z+side*1.65, 0, side)])
    inset([(-.8, 21.34, 1, 0), (-.8, 23.91, 1, 0)])

    def guide(p, a):
        with place(p, yaw(a)):
            table((0, .011, 0), (.068, .009, .212), BRASS, ALLOY, .025, .003, 2)
            table((0, .016, 0), (.031, .009, .138), HONEY, LIGHT, .011, .003, 2)

    for x in (-.8, .8):
        for z in (9.73, 11.33, 12.68, 14.44, 15.97):
            guide((x, 0, z), 0)
    for z in (17.47, 18.98):
        x, z, nx, nz = through(z)
        guide((x, 0, z), -nz)
    guide((2.52,0,19.588), 0)
    guide((1.66,0,17.955), .687)
    freight_x = through(23.91)[0]
    for x in (-.8, freight_x):
        for z in (21.91, 23.47):
            guide((x, 0, z), 0)
    for x,z in ((-.8,23.946),(freight_x,23.946),(2.52,19.943)):
        table((x,.008,z),(.139,.015,.097),BRASS,ALLOY,.029,.004,3)
        for s in (-1,1):
            rivet((x+s*.043,.016,z),.008,"845534",Y)
    for s, z in ((1, 16.38), (-1, 21.34)):
        a = pi*.26
        guide((-2.45+1.65*cos(a), 0, z+s*1.65*sin(a)), -s*a)
        guide((-2.95, 0, z+s*1.65), pi*.5)


def vent(p, w=1.05, length=1.69):
    # Facing down, with the slats recessed behind the rolled brass surround.
    with place(p, pitch(pi*.5)):
        plate((0, 0, -.055), (w, length, .113), TEAL, ENAMEL, .148, .017, 4)
        plate((0, 0, .001), (w-.132, length-.126, .024), DARK, ENAMEL, .091, .009, 4)
        rim((0, 0, .017), w-.134, length-.128, .082, .018, .019, COPPER, ALLOY, .007, 4)
        for i in range(9):
            y = (length-.39)*(i/8-.5)
            with place((0, y, .015), pitch(-.48)):
                box(O, (w-.251, .087, .037), "244349", ENAMEL, .009)
                box((0, .034, .02), (w-.268, .016, .014), "72624a", ALLOY, .004)
        plate((w*.5-.09, 0, .022), (.031, length-.373, .019), "ade7e9", LIGHT, .013, .006, 2)


def luminaire(p, w=1.12, d=.45):
    with place(p):
        rounded(O, (w, .057, d), NAVY, ENAMEL, d*.44, .017, 5)
        rounded((0, -.035, 0), (w-.022, .049, d-.022), BRASS, ALLOY, d*.44, .015, 5)
        rounded((0, -.055, 0), (w-.106, .076, d-.113), MILK, LIGHT, d*.40, .032, 5)
        for s in (-1, 1):
            x = w*.244*s
            tube([(x, -.042, -d*.403), (x, -.092, -d*.33), (x, -.094, d*.33), (x, -.042, d*.403)],
                 .006, BRASS, ALLOY, 6)


def ceiling():
    # y=2.68 is the underside of the upper module. The hall itself is a
    # continuous pressure shell with narrow joints between porcelain panels.
    for w, z0, z1, n, columns in ((3.68, 9.18, 13, 3, 2), (8., 13, 26.56, 9, 6)):
        box((0, 2.639, (z0+z1)*.5), (w, .082, z1-z0), "725744", ENAMEL, 0)
        dz, dx = (z1-z0)/n, w/columns
        for i in range(columns):
            for j in range(n):
                x, z = (i+.5)*dx-w*.5, z0+(j+.5)*dz
                box((x, 2.58, z), (dx-.006, .061, dz-.006), IVORY, ENAMEL, .009)
                for s in (-1, 1):
                    rivet((x+(.5*dx-.073)*s, 2.549, z-.5*dz+.075), .014, "c3a582", (0,-1,0))
    for sign in (-1, 1):
        for x, z0, z1 in ((1.08, 9.52, 12.8), (1.07, 13.2, 26.36), (2.95, 13.2, 26.36)):
            x *= sign
            mid = (z0+z1)*.5
            box((x, 2.5, mid), (.126, .119, z1-z0), TEAL, ENAMEL, .027)
            box((x-sign*.048, 2.449, mid), (.023, .024, z1-z0-.04), BRASS, ALLOY, .008)
            for z in range(int(z0)+1, int(z1), 2):
                rivet((x, 2.441, z), .019, BRASS, (0,-1,0))
        # The long light trough has a small unlit interval above each pier.
        for a,b,n in ((9.6, 12.76, 3), (13.32, 16.70, 3), (17.13, 20.32, 3), (21.12, 26.16, 4)):
            if a>17 and a<20 and sign<0:
                continue
            x = sign*(1.417 if a<13 else 3.481)
            box((x, 2.502, (a+b)*.5), (.254, .114, b-a), COPPER, ALLOY, .023)
            for i in range(n):
                z = a+(i+.5)*(b-a)/n
                rounded((x, 2.45, z), (.165, .057, (b-a)/n-.102), MILK, LIGHT, .052, .016, 3)
        for z in (14.85, 18.67, 23.59):
            with place((0, 0, z), yaw(pi if sign<0 else 0)):
                vent((1.957, 2.461, 0))
        for z in (13.38, 16.932, 20.38, 23.62, 26.12):
            box((sign*1.94, 2.516, z), (1.82, .086, .128), TEAL, ENAMEL, .01)
            if z != 23.62:
                box((sign*.645, 2.52, z), (.816, .076, .088), TEAL, ENAMEL, .01)
            for x in (1.067, 2.95):
                table((x*sign, 2.44, z), (.151, .053, .172), TEAL, ENAMEL, .037, .012, 3)
                rivet((x*sign, 2.412, z), .019, BRASS, (0,-1,0))
    for z in (13.38, 16.932, 20.38, 26.12):
        rounded((0, 2.525, z), (.619, .078, .147), TEAL, ENAMEL, .067, .013, 4)
        for x in (-.233,.233):
            box((x, 2.50, z), (.028,.079,.142), COPPER, ALLOY, .009)
        for x in (-.17,.17):
            rivet((x,2.484,z), .017, BRASS, (0,-1,0))
    for z in (11.12, 14.91, 18.56, 22.63, 25.43):
        luminaire((0, 2.525, z))


def pane(width):
    """Local x runs along the station side. Interior points toward +Z."""
    centre = 1.46
    height = 1.68
    radius = .29
    for direction in (0, pi):
        with place((0, centre, 0), yaw(direction)):
            corners((0, 0, .061), width, height, radius, TEAL)
            rim((0, 0, .072), width, height, radius, .058, .076, NAVY, ENAMEL, .016)
            rim((0, 0, .089), width+.074, height+.074, radius+.037,
                .034, .036, BRASS, ALLOY, .013)
    # One double-sided glass sheet without the extra overdraw of a glass box.
    m = meshes[GLASS]
    m.quad(*[m.vertex((x*width*.5, centre+y*height*.5, 0),
                          Z, "68acb4", .5+.5*x, .5+.5*y)
                 for x,y in ((-1,-1),(1,-1),(1,1),(-1,1))])
    # Sloped sill. Below, the small recessed grille returns cabin air.
    box((0, .31, 0), (width, .62, .148), IVORY, ENAMEL, 0)
    box((0, 2.49, 0), (width, .38, .148), TEAL, ENAMEL, 0)
    box((0, .125, .081), (width, .246, .049), NAVY, ENAMEL)
    box((0, .246, .108), (width, .032, .035), BRASS, ALLOY, .009)
    box((0, .526, .093), (width, .100, .169), "9a634d", WOOD, .012)
    box((0, .563, .177), (width-.067, .024, .025), BRASS, ALLOY, .008)
    box((0, .494, .177), (width-.067, .014, .025), COPPER, ALLOY, .005)
    for index in range(1, int(width/.95)+1):
        x = width*(index/(int(width/.95)+1)-.5)
        plate((x, .535, .149), (.077,.112,.088), BRASS, ALLOY, .018, .008, 2)
        rivet((x, .528, .194), .013, "835334")
    for dx in (-1., 1.):
        for y in (.69, 2.229):
            rivet((dx*(width*.5-.093), y, .066), .016)


def flank(sign, z0, z1, window=False):
    with place((3.926*sign, 0, (z0+z1)*.5), yaw(-.5*pi*sign)):
        span = z1-z0
        if window:
            pane(span)
        else:
            box((0, 1.34, 0), (span, 2.68, .148), IVORY if span>.48 else TEAL, ENAMEL, 0)
            box((0, .115, .086), (span, .228, .064), NAVY, ENAMEL, .007)
            box((0, .235, .111), (span, .028, .048), BRASS, ALLOY, .007)
            if span<.62:
                plate((0, 1.28, .078), (.133, 2.53, .107), TEAL, ENAMEL, .055, .016, 3)
                for y in (.512, 2.18):
                    box((0, y, .097), (.152, .118, .113), BRASS, ALLOY, .014)
                    rivet((0, y, .156), .018)


def sidewalls():
    for s, panels in (
        (1, (13., 13.23, 16.82, 17.06, 20.49, 21., 26.24, 26.56)),
        (-1, (13., 13.23, 15.16, 17.10, 20.57, 24.68, 26.24, 26.56)),
    ):
        for i in range(len(panels)-1):
            if not (s<0 and i==3):
                flank(s, panels[i], panels[i+1], i%2 == 1)

    # Shallow inward coves sweep from the tops of the windows to the ceiling.
    for side in (-1, 1):
        for z in (13.22, 16.937, 20.585, 26.22):
            with place((0, 0, z), yaw(pi if side<0 else 0)):
                tube([(3.795, 1.98, 0), (3.792, 2.15, 0), (3.754, 2.279, 0),
                      (3.68, 2.391, 0), (3.55, 2.464, 0), (3.432, 2.484, 0),
                      (2.95, 2.484, 0)], .081, TEAL, ENAMEL, 10)
                turn((3.795, 0, 0), [(.005,.082),(.114,.081),(.177,.069),
                     (1.929,.067),(2.021,.081)], TEAL, ENAMEL, 14)
                for y in (.233,.556,1.98):
                    turn((3.795,y,0), [(-.044,.077),(-.037,.089),(-.025,.092),
                         (.025,.092),(.037,.089),(.044,.077)], BRASS, ALLOY, 14)
                with place((3.721,1.724,0), yaw(-pi*.5)):
                    star(O, .048, False)
                    for y in (.116,-.116,-.236):
                        rivet((0,y,-.005), .014)
    # Far wall behind the salvage furnace. The upper grille faces the aisle.
    with place((0, 0, 26.44), yaw(pi)):
        box((0, 1.34, 0), (7.72, 2.68, .24), IVORY, ENAMEL, 0)
        box((0, .134, .125), (7.689, .268, .092), NAVY, ENAMEL)
        box((0, .274, .169), (7.689, .027, .035), BRASS, ALLOY, .007)
        for side in (-1, 1):
            with place((2.583*side, 1.302, .124)):
                plate(O, (1.62, 1.849, .055), COPPER, ALLOY, .186, .009)
                plate((0, 0, .026), (1.59, 1.82, .064), IVORY, ENAMEL, .174, .012)
                plate((0, -.41, .063), (1.27, .59, .039), DARK, ENAMEL, .058, .008)
                for j in range(6):
                    box((0, -.614+j*.082, .088), (1.17, .028, .045), STEEL, ALLOY, .007)
                sconce((0, .368, .068))
    with place((0, 0, 26.22), yaw(pi)):
        arch(O, 3.019, 2.284, .488, .112, False)
