# SPDX-License-Identifier: GPL-3.0-or-later
"""Shipwright's instrument bench. Metres. X right, Y up the incline, Z out of the face."""
from array import array
from math import cos, sin, pi, tau
from pathlib import Path
from sys import argv

import forge as f

# Finish byte in the common shader. These are opaque, even the lens.
PAINT, BRASS, RUBBER, BONE, POINTER, ENAMEL, SEATED, ROUTE, BRAKE, CABIN = range(10)
GLASS, WICK, TAIL, INSERT = 10, 13, 16, 19  # three ports in each bank
SIGNET, OIL, FRAME, METAL, FROST, SCALE = range(22, 28)
INK, TAR, STEEL = "1b2732", "101724", "597584"
GOLD, BRONZE, COPPER = "e3ac61", "865031", "bc693b"
CREAM, PEARL, BONE_WHITE = "f4dcac", "e7f3ea", "fff0cb"
SIGNALS = ("ff573b", "ffb31d", "25d6ad")
CENTRES = ((-.515, -.062), (0, -.024), (.515, -.062))
BOTH = (-1, 1)
FACE = f.pitch(pi / 2)


def bake(name, builder, *args):
    """One finish attribute across one surface. Stable from the individual casting."""
    f.rand.seed("skyharbour/switchboard/" + name)
    parts = [f.Mesh() for _ in range(28)]
    with f.batch(parts):
        builder(*args)
    out = f.Mesh()
    for tag, part in enumerate(parts):
        if not part.idx:
            continue
        base = len(out.pos) // 3
        out.pos.extend(part.pos)
        out.nrm.extend(part.nrm)
        out.uv.extend(part.uv)
        part.col[3::4] = array("f", [tag / 255.]) * (len(part.col) // 4)
        out.col.extend(part.col)
        out.idx.extend(i + base for i in part.idx)
    assert out.idx and len(out.col) == len(out.uv) * 2
    for k in range(0, len(out.nrm), 3):
        assert abs(f.length(out.nrm[k:k + 3]) - 1.) < .002, (name, k, out.nrm[k:k + 3])
    print(name, end=" ")
    f.save(Path(argv[1]) / ("telegraph_" + name + ".bin"), [[out]])


def lathe(x, y, profile, dye, tag=BRASS, sides=28, caps=True):
    with f.place((x, y, 0), FACE):
        f.turn(f.O, profile, dye, tag, sides, caps)


def slab(p, w, h, d, radius, dye, tag=PAINT, corners=2):
    with f.place(p, FACE):
        f.rounded(f.O, (w, d, h), dye, tag, radius, min(.004, d * .28), corners)


def stud(x, y, z, size=.010, dye=GOLD, slot=True):
    lathe(x, y, [(z - .001, size), (z + .004, size), (z + .006, .73 * size)], dye, BRASS, 9)
    if slot:
        with f.place((x, y, z + .0063), f.roll(f.rr(-pi, pi))):
            f.box(f.O, (1.35*size, .24*size, .001), INK, RUBBER, 0)


def band(z, inner, outer, dye, tag, sweep=360., start=0., n=36):
    """Inset arc with flat, machined ends. Degrees measured from the right."""
    m = f.meshes[tag]
    last = []
    for i in range(n + 1):
        a = (start + i * sweep / n) * pi / 180.
        row = [m.vertex((r * cos(a), r * sin(a), z), f.Z, dye, i / n, r) for r in (inner, outer)]
        if last:
            m.connect(last, row)
        last = row


def stamp(points, depth, dye, tag=BRASS, thickness=.003):
    # Convex die cut, with a thin dark return on the edge.
    m = f.meshes[tag]
    ring = [m.vertex((x, y, depth), f.Z, dye, x, y) for x, y in points]
    for i in range(2, len(points)):
        m.tri(ring[0], ring[i - 1], ring[i])
    for j, (x, y) in enumerate(points):
        a, b = points[j - 1]
        n = f.norm((y - b, a - x, 0))
        if f.dot(n, (a, b, 0)) < 0:
            n = f.scale(n, -1)
        m.quad(*(m.vertex((u, v, depth + z), n, f.shade(dye, .58), u, v) for u, v, z in
                 [(a, b, -thickness), (a, b, 0), (x, y, 0), (x, y, -thickness)]))


def socket(lane):
    # A cast seat, oil-black packing, a knurled ring, captive journal pins.
    lathe(0, 0, [(.003, .197, .3), (.018, .197, .59), (.026, .187), (.026, .180),
                 (.032, .175), (.032, .166), (.019, .161, .49), (.010, .161, .24)], GOLD, BRASS, 40, False)
    lathe(0, 0, [(.005, .164, .32), (.012, .164, .5), (.015, .141)], TAR, RUBBER, 32)
    band(.0265, .1805, .187, TAR, RUBBER)
    band(.027, .181, .186, SIGNALS[lane], TAIL + lane, 342., 9.)
    for i in range(4):
        a = (i + .5) * pi * .5
        stud(.172 * cos(a), .172 * sin(a), .032, .0085, CREAM)
    for s in BOTH:
        f.box((.176 * s, 0, .035), (.038, .058, .047), BRONZE, BRASS, .007)
        f.cyl((s*.140, 0, .057), (s*.194, 0, .057), .018, GOLD, BRASS, 10)
        stud(s * .18, 0, .075, .009, PEARL)
    for k in range(6):
        with f.place(f.O, f.roll((k - 2.5)*.123 + pi/2)):
            f.box((.171, 0, .0327), (.010, .005, .002), INK, RUBBER, 0)


def gauge(side):
    """Captive telltales. Engine load at left, line tension at right."""
    with f.place((.2575 * side, -.050, 0)):
        slab((0, 0, .012), .090, .332, .021, .044, BRONZE, BRASS, 4)
        slab((0, 0, .023), .078, .320, .010, .039, GOLD, BRASS, 4)
        slab((0, 0, .028), .064, .302, .007, .031, INK, RUBBER, 4)
        for end in BOTH:
            stud(0, end*.133, .033, .010, CREAM)
        f.cyl((0, -.11, .031), (0, .11, .031), .012, "427179", OIL, 12)
        for s in BOTH:
            f.box((.018*s, 0, .035), (.003, .215, .006), GOLD, BRASS, 0)
            for i in range(-4, 5):
                f.box((.025*s, .024*i, .032), (.010 if i%2 == 0 else .005, .003, .002), CREAM, BONE, 0)


def repeater():
    # A miniature dock with a straight toothed chain, twin rails and an enamel tide scale.
    slab((0, .236, .011), 1.423, .114, .019, .041, BRONZE, BRASS, 4)
    slab((0, .236, .020), 1.412, .098, .011, .039, GOLD, BRASS, 4)
    slab((0, .236, .025), 1.384, .084, .009, .032, TAR, RUBBER, 4)
    for s in BOTH:
        f.cyl((-.669, .236 + s * .030, .030), (.669, .236 + s * .030, .030), .0055, GOLD, BRASS, 7)
        # A wider strip of milk glass for the progress wick.
        f.box((.373*s, .236, .0295), (.575, .022, .005), "96f6df", ROUTE, 0)
        for k in range(27):
            f.box((s*(.109+.021*k), .235, .0327), (.004, .041 if k%5 == 0 else .021, .002),
                  CREAM if k%5 == 0 else STEEL, BONE, 0)
        stud(.68*s, .236, .029, .011)
    # Flush, between the two progress strips. Recess the sight lines so a
    # closed carriage passes over them without scraping or obscuring the scale.
    slab((0, .236, .0304), .163, .046, .0032, .014, "304552", METAL)
    for s in BOTH:
        with f.place((s*.056,.236,0), f.roll(pi if s < 0 else 0)):
            stamp([(.009,-.013), (.009,.013), (-.010,0)], .0337, GOLD)
    f.box((0,.236,.0327), (.005,.033,.002), CREAM, BONE, 0)


def furniture():
    for i, (x, y) in enumerate(CENTRES):
        with f.place((x, y, 0)):
            socket(i)
    for s in BOTH:
        gauge(s)
    repeater()
    # The brake exposes yellow flags with dark diagonal slots. Beside it,
    # an opal inlay gets a pearl only when the corresponding jaw takes load.
    slab((0, -.254, .012), .388, .072, .019, .032, GOLD, BRASS)
    slab((0, -.254, .022), .374, .059, .008, .027, INK, RUBBER)
    for i in range(3):
        x = (i-1)*.041
        lathe(x, -.254, [(.026,.015),(.029,.016),(.036,.012)], "b1f9ce", INSERT+i, 12)
    for s in BOTH:
        f.box((s*.113, -.254, .027), (.079, .033, .004), "ffad32", BRAKE, .001)
        stud(s*.170, -.254, .026, .009)
        with f.place((s*.2575, -.252, .016)):
            for k in range(3):
                f.box(((k-1)*.024, 0, 0), (.012, .022, .009), GOLD, BRASS, .002)


def paddle(lane):
    # Local zero is the bronze cross-shaft. The centre of the convex lens
    # stays just under the inspection point even at the ends of the throw.
    lathe(0, 0, [(-.003,.126,.40),(.001,.148,.63),(.009,.150),(.015,.145)], INK, PAINT, 36)
    lathe(0, 0, [(.008,.15,.42),(.021,.151),(.030,.144),(.033,.137),(.026,.131,.67)],
          GOLD, BRASS, 40, False)
    # Domed signal glass with a rolled shoulder and recessed opal bezel.
    lathe(0, 0, [(.020,.135,.47),(.029,.135,.77),(.036,.127),(.044,.096),
                 (.048,.054),(.049,.001)], SIGNALS[lane], GLASS + lane, 40)
    band(.0335, .138, .142, CREAM, WICK + lane, 360., 0., 40)
    # Curved brass stirrup and grooved bakelite thumb rest; no free-floating parts.
    for s in BOTH:
        f.tube([(s*.125,-.063,.019), (s*.114,-.091,.033), (s*.095,-.134,.054),
                (s*.078,-.143,.060)], [.016,.013,.013,.013], GOLD, BRASS, 8)
        f.cyl((s*.069,-.143,.060), (s*.093,-.143,.060), .020, GOLD, BRASS, 12)
        stud(s*.125,-.064,.031, .009, PEARL)
    with f.place((0,-.143,.060), f.roll(-pi*.5)):
        f.turn(f.O, [(-.073,.017),(-.064,.021),(-.035,.018),(.035,.018),
                     (.064,.021),(.073,.017)], "532f25", FRAME, 14)
        for s in BOTH:
            f.turn(f.O, [(s*.052,.0207), (s*.057,.0215)], CREAM, BRASS, 14, False)


def cursor():
    """Two sprung ivory calipers. They move as one rather than three flashing bezels."""
    for s in BOTH:
        with f.place(f.O, f.roll(pi if s < 0 else 0)):
            for end in BOTH:
                angles = [end*(.20+.61*j/8) for j in range(9)]
                f.tube([(.203*cos(a), .203*sin(a), .070) for a in angles], .012, BRONZE, BRASS, 7)
                band(.082, .192, .215, BONE_WHITE, POINTER, end*37., end*11., 12)
                a = end * .80
                with f.place((.203*cos(a), .203*sin(a), .077), f.roll(a)):
                    f.box((0,0,0), (.033,.015,.019), GOLD, BRASS, .004)
            # The sliding post fits in the 15.5 mm gap between journal and
            # gauge. Only the pointing lug projects over the journal cap.
            slab((.204,0,.047),.011,.093,.086,.005,BRONZE,BRASS)
            with f.place((.197,0,.089)):
                stamp([(-.024,0),(.014,-.036),(.014,.036)], .004, BONE_WHITE, POINTER)


def coaster():
    """Enamel model in side elevation, on a chain slide. Pad face x=±77, y=29 mm."""
    # Lower flanges sit astride the rails, above the engraved graduations.
    slab((0,0,.04075),.110,.056,.012,.011,BRONZE,BRASS)
    slab((0,0,.052),.148,.048,.020,.021,"e4bd7a",BRASS,4)
    slab((0,0,.064),.127,.043,.014,.020,"fff3d8",BONE,4)
    for s in BOTH:
        f.box((s*.073,0,.056),(.008,.024,.018),GOLD,BRASS,.002)
        for i in (1,2):
            lathe(s*.021*i,.005,[(.070,.007),(.074,.006)],INK,RUBBER,8)
    f.box((0,.024,.056),(.022,.010,.015),GOLD,BRASS,.002)
    slab((0,-.012,.071), .096,.009,.004,.004,"26656c",OIL)
    slab((0,0,.073), .022,.028,.007,.004,"a3ffdb",CABIN)


def shoe():
    # +Y is outward from the contact. The lip starts at zero.
    f.box((0,.010,-.026),(.014,.008,.038),BRONZE,BRASS,.001)
    f.box((0,.005,0),(.032,.010,.017),INK,RUBBER,.002)
    f.box((0,.013,0),(.043,.012,.021),GOLD,BRASS,.003)
    f.box((0,.013,.011),(.031,.008,.004),"78ffba",SEATED,.001)


def float_tip():
    f.box((0,0,0), (.034,.019,.026), GOLD, BRASS,.004)
    f.box((0,0,.013),(.029,.010,.004),BONE_WHITE,BONE,.001)
    f.box((0,0,.016),(.023,.003,.003),"cb4f29", PAINT,0)


def rim_points(w, h, r, n):
    for i, (a, b) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for j in range(n+1):
            angle = (i + j/n)*pi/2
            x, y = cos(angle), sin(angle)
            yield a*(w-r) + x*r, b*(h-r) + y*r, x, y


def case(dye, edging, radius, corners):
    # Floor boards are horizontal. The lip leans one in two and the back of
    # the casting is therefore thicker than the handrail along its front.
    m = f.meshes[PAINT]
    outer = list(rim_points(.842, .304, radius, corners))
    def point(x, y, depth, floor):
        if floor:
            # The wall drops vertically in room space.
            h = .18 + (y + 2*depth)/f.sqrt(5)
            return x, y-h/f.sqrt(5), depth-2*h/f.sqrt(5)
        return x, y, depth
    prev = []
    for w, h, z, side, top, shade, ground in [
            (.991,.964,-.013,.93,-.24,.37,True),
            (1.,1.,-.020,1.,-.18,.54,False),
            (1.,1.,-.009,.99,.10,.76,False),
            (.993,.983,.000,.64,.77,1.1,False),
            (.987,.965,.004,.0,1.,.93,False)]:
        ring = []
        for x, y, a, b in outer:
            v = point(w*x, h*y, z, ground)
            norm = f.norm((side*a, side*b, top - .5*side*b))
            ring.append(m.vertex(v, norm, f.shade(dye, shade), x, y))
        if prev:
            m.connect(prev + prev[:1], ring + ring[:1])
        prev = ring
    mid = m.vertex((0,0,.004), f.Z, dye, 0,0)
    for i in range(len(prev)):
        m.tri(mid, prev[i-1], prev[i])
    # Filled return, cut gasket and rubbed bright bead.
    for w, h, thick, finish, tag in [(1.65,.572,.008,TAR,RUBBER),(1.63,.560,.005,edging,BRASS)]:
        loop = [(x,y,.006) for x,y,a,b in rim_points(w*.5,h*.5,radius*.88,corners)]
        f.tube(loop+loop[:1], thick, finish, tag, 6, closed=True)
    for s in BOTH:
        for k in BOTH:
            stud(s*.689,k*.265,.011,.009,edging)
            stud(s*.344,k*.265,.012,.008,edging)
        # A long exposed feed tube and sealing glands between the bearing wells.
        for q in BOTH:
            y = .142 if q==1 else -.249
            f.cyl((s*.183,y,.018),(s*.34,y,.018), .008, edging,BRASS,8)
            for x in (.19,.333):
                f.cyl((s*(x-.009),y,.018),(s*(x+.009),y,.018),.014,BRONZE,BRASS,8)
        # Enamelled local guild mark with a work-specific die.
        slab((s*.257,.145,.027), .098,.066,.016,.016,edging,BRASS)
        slab((s*.257,.145,.038), .086,.055,.009,.011,PEARL,SIGNET)


def cinder():
    case("8d3327", COPPER, .071, 1)
    for s in BOTH:
        # Riveted shoulders and recessed black fins in a pair of flue saddles.
        slab((s*.778,.0,.014),.100,.481,.020,.027,"552529",PAINT)
        slab((s*.778,.035,.026),.089,.288,.014,.014,TAR,RUBBER)
        for j in range(9):
            f.box((s*.778, -.083+.029*j,.037),(.080,.015,.022),COPPER,BRASS,.004)
        for j in (-.199,.223):
            f.box((s*.771,j,.038),(.123,.056,.055),"ae4630",PAINT,.011)
            for x in (.735,.802):
                stud(s*x,j,.066,.010,GOLD)
        # Copper steam main returns into the casting at both ends.
        f.tube([(s*.808,-.224,.050),(s*.808,-.182,.095),(s*.808,-.141,.108),
                (s*.808,.160,.108),(s*.808,.204,.089),(s*.808,.241,.047)],.018,COPPER,BRASS,10)
        for k in range(3):
            y = .013 + .109*(k-1)
            f.cyl((s*.808,y-.012,.108),(s*.808,y+.012,.108),.023, GOLD,BRASS,10)
        for j in range(4):
            with f.place((s*(.336+.027*j),-.207-.017*j,.008),f.roll(-s*.43)):
                f.box(f.O,(.022,.039,.010),BRONZE,BRASS,.003)
                f.box((0,0,.006),(.010,.027,.005),CREAM,ENAMEL,.001)


def prism():
    case("43437c", PEARL, .124, 1)
    for s in BOTH:
        # Perforated crystal wing. The steps redirect a glint along three kites.
        with f.place((s*.781,.0,.007)):
            stamp([(-.052,0), (-.035,-.148), (0,-.219), (.035,-.148),
                   (.052,0), (.035,.148), (0,.219), (-.035,.148)],.015,"566992",BRASS,.018)
            for j in range(3):
                y = .105*(j-1)
                with f.place((0,y,.016)):
                    size = .040 if j==1 else .032
                    stamp([(-size,0),(0,-.049),(size,0),(0,.049)],.009,INK,METAL,.010)
                    plate = [(0,-.043,.009),(size*.86,0,.009),(0,.043,.009),(-size*.86,0,.009)]
                    top = (0,0,.068 if j==1 else .045)
                    for k in range(4):
                        a, b = plate[k-1], plate[k]
                        n = f.norm(f.cross(f.sub(b,a),f.sub(top,a)))
                        m = f.meshes[FROST]
                        m.tri(*(m.vertex(q,n,("6d86db","7edcfe","afa4ee","cabdfa")[k],q[0],q[1])
                                for q in (a,b,top)))
            for end in BOTH:
                stud(.0,.187*end,.015,.009,PEARL)
        # Chase the inlay around the lower rim, below the descending fork.
        for k in range(3):
            r = .144 + k*.013
            f.tube([(s*.319,-r,.0065),(s*.341,-r-.035,.0065),
                    (s*.366,-r-.062,.0065),(s*.395,-r-.084,.0065)],
                   .0035,PEARL,BRASS if k==1 else ENAMEL,5)
        f.tube([(s*.126,.165,.014),(s*.17,.156,.016),(s*.205,.144,.012)],
               .004,PEARL,BRASS,6)


def sounding():
    case("195668", GOLD, .150, 6)
    for s in BOTH:
        # A pair of old pressure tubes, hose clips and lacquered porcelain insulators.
        x = s*.778
        for k in BOTH:
            lathe(x,.161*k,[(.004,.056),(.013,.059),(.029,.054),(.040,.046)],GOLD,BRASS,20)
            lathe(x,.161*k,[(.035,.043),(.045,.042),(.050,.036)],INK,RUBBER,16)
            for j in range(4):
                a = pi*.5*(j+.5)
                stud(x+.049*cos(a), .161*k+.049*sin(a), .035,.005,CREAM,False)
        for j in BOTH:
            u = x + .023*j
            f.tube([(u,-.165,.043),(u,-.156,.075),(u,-.119,.089),(u,.119,.089),
                    (u,.156,.075),(u,.165,.043)], .014, "aacbba" if j*s>0 else COPPER,BRASS,8)
            for i in range(5):
                h = .021*(i-2)
                f.cyl((u,h-.005,.089),(u,h+.005,.089),.017,PEARL, BONE,10)
        for end in BOTH:
            f.box((x,end*.099,.08),(.091,.019,.049),GOLD,BRASS,.005)
            stud(x,end*.099,.106,.008,GOLD)
        for i in range(4):
            with f.place((s*(.338+i*.026),-.208-.016*i,.013)):
                band(.0,.007,.014,CREAM,ENAMEL,168.,9.,7)


if __name__ == "__main__":
    for builder in (furniture, cinder, prism, sounding, cursor, coaster, shoe, float_tip):
        bake(builder.__name__, builder)
    for i, lane in enumerate(("port", "upper", "starboard")):
        bake(lane, paddle, i)
