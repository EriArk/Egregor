# SPDX-License-Identifier: GPL-3.0-or-later
"""Observation salon. Metres measured from the finished parquet and glazed centre."""
from math import cos, pi, sin, tau

from foundry import (
    ALLOY, CANVAS, ENAMEL, LIGHT, LIT, O, WOOD, Y, box, cyl, hoop, meshes, norm,
    pitch, place, shade, tube, turn, yaw,
)
from west.fittings import planter, star
from west.lounge import cup, lamp
from west.profiles import plate, table
from .apron import _clip
from .observatory import celestial_map, orrery, telescope_base
from .pilot_house import A, B, UPPER
from .sections import (
    BRASS, BURNISHED, COPPER, CREAM, DARK, HONEY, PETROL, SHELL, SIDES,
    bolt, loft, plan,
)

LEVEL = (UPPER[0], 3.348, UPPER[2])
ORRERY = (1.405, 0, .043)
SEAT = "235862"
WALNUT = "834526"
PARCHMENT = "f1dbac"
VELLUM = "d7b674"


def _parquet():
    """Two perpendicular courses of 4:1 herringbone blocks at 45 degrees.

    The diagonal index modulo eight chooses the long edge so blocks never
    overlap. Cut the outer row to the true curved glazing. The lift cut is
    shared with the structural slab and made after assembling the terminal.
    """
    loft(A, B, [(-.019, 2.355), (-.004, 2.355)], "4e3024", WOOD, 12, True)
    m = meshes[WOOD]
    unit, s = .249, .5**.5
    outline = []
    for x, z, u, v in plan(A, B, 12):
        x, z = x+2.331*u, z+2.331*v
        outline.append(((x+z)*s, (z-x)*s))
    with place(O, yaw(-pi*.25)):
        for j in range(-43, 44):
            for i in range(-43, 44):
                if (i+j) % 4:
                    continue
                long = (i+j) % 8 == 0
                dx, dz = (unit*4, unit) if long else (unit, unit*4)
                x, z = i*unit, j*unit
                poly = _clip(_clip(outline, 0, x+.0013, 1), 0, x+dx-.0013, -1)
                poly = _clip(_clip(poly, 1, z+.0013, 1), 1, z+dz-.0013, -1)
                if len(poly) < 3:
                    continue
                seed = (i*17 + j*59 + i*j*31) % 89 / 89
                timber = shade("905432" if long else "915735", .874+seed*.249)
                cx, cz = (sum(axis)/len(poly) for axis in zip(*poly))
                last = []
                for h, bevel, tone in ((-.006, 1., .67), (0, .987, 1.)):
                    row = []
                    for a, b in poly:
                        u, v = (a-x, b-z) if long else (b-z, a-x)
                        p = (cx+(a-cx)*bevel, h, cz+(b-cz)*bevel)
                        n = norm((a-cx, .48, b-cz)) if h else Y
                        row.append(m.vertex(p, n, shade(timber, tone), u*.627+seed, v*1.42+seed*5))
                    if last:
                        m.connect(last+[last[0]], row+[row[0]])
                    last = row
                for k in range(2, len(last)):
                    m.tri(last[0], last[k-1], last[k])
    # Brass fillets and a narrow band of ebonised pearwood inside the seats.
    for r, width, y, c, mat in (
        (1.901, .036, .003, BRASS, ALLOY), (1.864, .087, .003, "482d29", WOOD),
        (1.776, .021, .003, BRASS, ALLOY), (1.729, .009, .003, BRASS, ALLOY),
        (.136, .011, .003, COPPER, ALLOY), (.092, .024, .003, BRASS, ALLOY),
    ):
        loft(A, B, [(y, r), (y, r-width)], c, mat, 12)


def _ring(y, r, width, c, mat=ALLOY, n=64):
    turn(O, [(y, r), (y, r-width)], c, mat, n, False)


def _rose():
    """Flush eight-point compass. A pearl marks each thirty-degree division."""
    # A continuous enamel bed separates the gilded compass from the relief
    # of the herringbone. Concentric rows pick up the plinth contact evenly.
    turn(O, [(.0015, r) for r in (1.927, 1.728, 1.575, 1.36, 1.19, 1.08, .932, .816)],
         "1c484b", ENAMEL, 72, False)
    for radius, w, col, mat in ((1.927, .013, BRASS, ALLOY), (1.863, .026, BRASS, ALLOY),
                                (1.838, .107, DARK, ENAMEL), (1.733, .014, COPPER, ALLOY),
                                (1.623, .018, BRASS, ALLOY), (1.184, .041, COPPER, ALLOY),
                                (1.111, .019, BRASS, ALLOY)):
        _ring(.003, radius, w, col, mat, 72)
    for j in range(72):
        with place(B=yaw(j*tau/72)):
            if j % 6:
                box((0, .006, 1.786), (.009, .004, .064 if j%3 else .086), BRASS, ALLOY, 0)
            else:
                bolt((0, .008, 1.787), Y, .036, CREAM, 9)
                for sign in SIDES:
                    box((sign*.076, .006, 1.785), (.012, .004, .085), BRASS, ALLOY, 0)
    for j in range(8):
        with place(B=yaw(j*pi/4)):
            m = meshes[ALLOY]
            for side in SIDES:
                reach = 1.449 if j%2 else 1.691
                tint = BRASS if side == 1 else BURNISHED
                points = ((0, .949), (side*.186, .981), (side*.094, 1.16), (0, reach))
                m.quad(*[m.vertex((x, .005, z), Y, tint, x, z) for x, z in points])
        with place(B=yaw((j+.5)*pi/4)):
            m = meshes[ENAMEL]
            m.quad(*[m.vertex((x, .005, z), Y, DARK, x, z)
                     for x, z in ((-.072,1.407), (0,1.288), (.072,1.407), (0,1.528))])
            bolt((0, .006, 1.407), Y, .028)


def _lining():
    # Transom, lower pressure sill and the return underneath the handrail.
    # Work from top to bottom so the normals and the baked light face in.
    loft(A, B, [(.126, 2.389), (.131, 2.326), (.107, 2.213), (.057, 2.181),
                (0, 2.182)], PETROL, n=12)
    loft(A, B, [(.116, 2.227), (.099, 2.174), (.072, 2.169)], BRASS, ALLOY, 12)
    loft(A, B, [(2.211, 1.807), (2.176, 1.883), (2.121, 2.046), (2.041, 2.119),
                (1.998, 2.197)], PETROL, n=12)
    loft(A, B, [(2.14, 1.948), (2.139, 1.994), (2.121, 2.039)], BRASS, ALLOY, 12)
    loft(A, B, [(2.165, 1.901), (2.141, 1.954)], "ffc67e", LIT, 12)
    loft(A, B, [(2.191, 1.851), (2.23, 1.933)], "d5bc98", ENAMEL, 12, True)
    # Coaxial recesses in the plaster, with seams tangent to the curved bay.
    for r, w, color in ((1.764, .022, COPPER), (1.611, .071, PETROL),
                        (1.533, .018, BRASS), (.518, .011, BRASS), (.292, .011, COPPER)):
        loft(A, B, [(2.182, r-w), (2.182, r)], color, ALLOY, 12)
    loft(A, B, [(2.19, .113), (2.153, .136), (2.142, .195), (2.153, .234),
                (2.191, .256)], PETROL, n=12)
    loft(A, B, [(2.144, .174), (2.14, .196), (2.145, .217)], BRASS, ALLOY, 12)
    for side in SIDES:
        for i in (-3, -1, 1, 3):
            z, x = i*B/5, i*A/5
            # The lift opening is clear of the end-wall ribs.
            tube([(x, 2.171, side*(B+1.924)), (x, 2.171, side*(B+.182))],
                 .026, COPPER, ALLOY, 6)
            tube([(side*(A+1.924), 2.171, z), (side*(A+.182), 2.171, z)],
                 .026, COPPER, ALLOY, 6)
            bolt((x, 2.137, side*(B+.183)), (0,-1,0), .043, BRASS, 9)
            bolt((side*(A+.183), 2.137, z), (0,-1,0), .043, BRASS, 9)
        for end in SIDES:
            for j in range(3):
                a = j*pi/4
                tube([(side*(A+r*cos(a)), 2.171, end*(B+r*sin(a)))
                      for r in (.183, 1.924)], .025, COPPER, ALLOY, 6)
    # Each station in the promenade has a little pool of reflected light.
    for x, z in [(-2.475, -5.78), (2.475, -5.78), (-2.475, 5.78), (2.475, 5.78),
                 (-4.88, -2.75), (-4.88, 2.75), (4.88, -2.75), (4.88, 2.75)]:
        with place((x, 2.191, z)):
            _pendant(.527)
    for z in (-3.419, 3.419):
        with place((.185, 2.191, z)):
            _pendant(.798)
    for side in SIDES:
        with place((.347, 2.189, side*5.32), pitch(pi)):
            turn(O, [(0, .174), (.032, .178), (.047, .159), (.051, .135)], BRASS, ALLOY, 18)
            turn(O, [(.042, .133), (.055, .129), (.069, .103)], CREAM, LIGHT, 18)


def _pendant(r):
    """An open halo drops on three stays, leaving the ceiling visible inside."""
    turn(O, [(-.066, .103), (-.047, .151), (-.039, .214), (0, .222)],
         COPPER, ALLOY, 14)
    turn(O, [(-.101, .041), (-.088, .069), (-.049, .094)], HONEY, LIGHT, 12)
    for j in range(3):
        with place(B=yaw(j*tau/3)):
            cyl((0, -.043, .13), (0, -.138, r-.033), .012, BRASS, ALLOY, 5)
            bolt((0, -.153, r), Y, .023)
    turn(O, [(-.153, r-.062), (-.172, r-.032), (-.164, r+.011),
             (-.123, r+.025), (-.108, r+.017), (-.105, r-.059),
             (-.127, r-.069), (-.153, r-.062)], COPPER, ALLOY, 28, False)
    hoop((0, -.161, 0), r-.024, .029, CREAM, LIGHT, 32, 6)
    hoop((0, -.124, 0), r+.022, .009, BRASS, ALLOY, 28, 5)


def _chair():
    """Swivelling club chair. Local front faces +Z, seat top is .364 above floor."""
    turn(O, [(.004, .164), (.017, .189), (.036, .19), (.048, .116), (.068, .082),
             (.181, .066), (.215, .137), (.238, .172)], COPPER, ALLOY, 14)
    turn(O, [(.056, .089), (.074, .09), (.091, .072)], BRASS, ALLOY, 14, False)
    table((0, .244, 0), (.654, .111, .581), WALNUT, WOOD, .161, .029, 3)
    table((0, .267, 0), (.66, .037, .592), BRASS, ALLOY, .164, .013, 3)
    table((0, .316, .038), (.541, .096, .514), SEAT, CANVAS, .091, .036, 4)
    # The curved back wraps around both arms. The profile rolls down to
    # elbow height towards the front, with a separate walnut outer shell.
    stations = []
    for j in range(23):
        a = (j/11-1)*2.038
        x, z = sin(a), -cos(a)
        h = .465 + .369*((1+cos(a))/2)**1.83
        stations.append((x, z, h))
    for mat, col, layers in (
        (WOOD, WALNUT, [(.327, .253, .0, .71), (.343, .29, .0, 1.),
                        (.336, -.034, 1., 1.03), (.315, -.01, 1., .96)]),
        (CANVAS, SEAT, [(.323, -.019, 1., .83), (.307, .001, 1., 1.04),
                        (.27, .0, 1., 1.05), (.247, -.026, 1., 1.),
                        (.233, -.073, 1., .98), (.224, .376, .0, .87),
                        (.231, .302, .0, .73)]),
    ):
        m = meshes[mat]
        last = []
        for j, (x, z, h) in enumerate(stations):
            row = []
            for i, (radius, y, k, tone) in enumerate(layers):
                prev, nxt = layers[max(0, i-1)], layers[min(len(layers)-1, i+1)]
                nx, ny = (nxt[1]+h*nxt[2])-(prev[1]+h*prev[2]), prev[0]-nxt[0]
                seam = .013 if j%2 == 0 and mat == CANVAS and i > 2 else 0.
                p = ((radius+seam)*x, y+k*h, (radius+seam)*z-.012)
                n = norm((x*nx, ny, z*nx))
                row.append(m.vertex(p, n, shade(col, tone*(.92 if seam else 1.)), j*.058, p[1]))
            if last:
                m.connect(last, row)
            last = row
    tube([(.326*x, h-.018, .326*z-.012) for x, z, h in stations], .012, BRASS, ALLOY, 6)
    for j in range(2, 22, 2):
        x, z, h = stations[j]
        bolt((.342*x, .315, .342*z-.012), (x, 0, z), .011, BRASS, 5)
    # Solid chamfered end blocks cap the exposed layers at the hand rest.
    for side in SIDES:
        with place((side*.253, .377, .118), yaw(-side*.462)):
            plate(O, (.113, .229, .061), WALNUT, WOOD, .043, .012, 2)
            plate((0, .014, .026), (.094, .183, .032), BURNISHED, ALLOY, .036, .009, 2)
            bolt((0, .056, .042), (0, 0, 1), .016)
    with place((0, .599, -.357), yaw(pi)):
        star(O, .067, False)
    # The hinged stretcher puts the soles of a seated reader at y = .184.
    for side in SIDES:
        x = side*.154
        tube([(x, .219, .119), (x, .144, .198), (x, .132, .243), (x, .139, .445)],
             .019, BURNISHED, ALLOY, 6)
        cyl((x, .183, .152), (x+side*.044, .183, .152), .042, BRASS, ALLOY, 9)
    table((0, .153, .396), (.456, .039, .307), BRASS, ALLOY, .063, .008, 2)
    table((0, .174, .396), (.427, .017, .28), DARK, ENAMEL, .057, .006, 2)
    for j in range(-3, 4):
        box((0, .183, .396+.038*j), (.352, .003, .007), BRASS, ALLOY, 0)


def _atlas(color, opened=False):
    """Bound charts with engraved copper corners and a fold-out navigation plate."""
    if not opened:
        for y in (.005, .045):
            box((0, y, 0), (.176, .009, .236), color, CANVAS, .004)
        box((0, .026, 0), (.163, .033, .218), PARCHMENT, ENAMEL, .005)
        box((-.083, .024, 0), (.017, .047, .241), color, CANVAS, .006)
        for z in (-.079, .079):
            box((-.082, .025, z), (.022, .052, .016), BRASS, ALLOY, .002)
        for x in (-.057, .057):
            box((x, .051, 0), (.003, .002, .2), BRASS, ALLOY, 0)
        with place((0, .051, 0), pitch(-pi/2)):
            star(O, .039, False)
        return
    for side in SIDES:
        with place((side*.086, 0, 0)):
            box((0, .005, 0), (.169, .009, .251), color, CANVAS, .003)
            box((0, .014, 0), (.163, .016, .232), PARCHMENT, ENAMEL, .005)
            for z in (-.084, .088):
                box((0, .024, z), (.139, .002, .004), COPPER, ALLOY, 0)
            if side == 1:
                for j in range(8):
                    box((.011 if j==7 else 0, .024, .057-.016*j),
                        (.111 if j<7 else .079, .002, .003), "956341", WOOD, 0)
            else:
                box((0, .024, 0), (.128, .002, .149), DARK, ENAMEL, 0)
                nodes = [(-.044, .028, .049), (-.01, .028, .031), (-.019, .028, -.018),
                         (.037, .028, -.042), (.043, .028, .03)]
                tube(nodes, .0015, BRASS, ALLOY, 4)
                for p in nodes:
                    bolt(p, Y, .004, CREAM)


def _table(pair):
    turn(O, [(.009, .22), (.027, .239), (.052, .214), (.064, .102), (.117, .072),
             (.463, .053), (.493, .08), (.521, .188)], BRASS, ALLOY, 16)
    turn(O, [(.105, .083), (.122, .085), (.434, .067), (.467, .069)], PETROL, ENAMEL, 16, False)
    turn(O, [(.509, .301), (.521, .363), (.549, .385), (.575, .384), (.584, .363)],
         COPPER, ALLOY, 24)
    turn(O, [(.544, .383), (.55, .389), (.57, .389), (.579, .38)], BRASS, ALLOY, 24, False)
    turn(O, [(.577, .365), (.587, .362), (.59, .35)], "985732", WOOD, 24)
    _ring(.592, .328, .007, BRASS, ALLOY, 24)
    lamp((-.026, .593, -.169))
    with place((-.216, .592, .051), yaw(-.386)):
        cup(O, SHELL)
    with place((.105, .592, .107), yaw(-.143)):
        _atlas(("206061", "864221", "533b62")[pair%3], pair%3 == 1)
    for side in SIDES:
        with place((side*.785, 0, 0), yaw(-side*pi/2)):
            _chair()


def _folio_case():
    """A low open folio shelf avoids obstructing the curve of the panorama."""
    table((0, .052, 0), (1.462, .091, .516), DARK, ENAMEL, .086, .019, 2)
    table((0, .102, 0), (1.416, .036, .495), COPPER, ALLOY, .074, .011, 2)
    box((0, .387, -.192), (1.366, .599, .061), WALNUT, WOOD)
    for x in (-.654, 0, .654):
        box((x, .369, 0), (.047, .559, .45), WALNUT, WOOD)
        for y in (.153, .597):
            bolt((x, y, .225), (0, 0, 1), .014)
    for y in (.371, .637):
        table((0, y, 0), (1.411, .046, .491), WALNUT, WOOD, .048, .014, 2)
        box((0, y, .244), (1.296, .011, .013), BRASS, ALLOY, .004)
        box((0, y-.027, .176), (1.264, .012, .013), HONEY, LIT, .003)
    table((0, .678, 0), (1.471, .071, .519), PETROL, ENAMEL, .077, .023, 3)
    table((0, .716, 0), (1.424, .026, .493), BRASS, ALLOY, .068, .009, 3)
    for row, y in enumerate((.121, .399)):
        for side in SIDES:
            for i in range(8):
                x = side*(.097+i*.067)
                if i == 7 and row == 1:
                    continue
                c = ("985138","2c5953","b78950","813937","42586a","70453c")[(i+row+side)%6]
                h = .174 + .041*sin(.74*(i+3*row+side))**2
                box((x, y+h*.5, .092), (.058, h, .197), c, CANVAS, .006)
                box((x, y+h*.671, .193), (.043, .014, .008), BRASS, ALLOY, 0)
    with place((.21, .73, -.031), yaw(.101)):
        _atlas("945139", True)
    lamp((-.502, .731, .02))


def _niches():
    # The two fore and two aft booths face across X. The side booths
    # rotate as a unit, preserving the same seat points and cushion height.
    for side in SIDES:
        for end in SIDES:
            with place((side*2.475, 0, end*5.78), yaw(pi if end > 0 else 0)):
                _table(2*side + end + 4)
            with place((side*4.88, 0, end*2.75), yaw(-side*pi/2)):
                _table(side+2*end+3)
            with place((side*4.576, 0, end*5.371), yaw((side+2*end)*.306)):
                planter(O, 275+side+end*2, True)
        with place((5.22*side, 0, 0), yaw(-side*pi/2)):
            _folio_case()


def watch_shell():
    # The finished floor, glass returns and halo fittings stay on the same
    # shell at all distances. Only small furnishings fade off at cruise range.
    with place(LEVEL):
        _parquet()
        _lining()
        with place(ORRERY):
            celestial_map()
            orrery()


def watch():
    with place(LEVEL):
        with place(ORRERY):
            _rose()
        _niches()
        for side in SIDES:
            with place((0, 0, side*5.899), yaw(pi if side > 0 else 0)):
                telescope_base()
