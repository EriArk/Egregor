# SPDX-License-Identifier: GPL-3.0-or-later
"""A built-in waiting bench, travelling case and one flowering tree."""
from hall.metalwork import *
from west.fittings import foliage


def pad(p, w, h, d, color):
    """Padded roll stitched front-to-back. Most of the volume is quiet fabric."""
    with place(p):
        profile(O, [
            (w-.06,h-.05,.025,-d*.5,0,-1),
            (w-.02,h-.02,.04,-d*.42,.88,-.47,.89),
            (w,h,.04,-d*.18,1,-.05,.99),
            (w,h,.04,d*.185,1,.14,1.05),
            (w-.009,h-.016,.035,d*.346,.84,.54,1.08),
            (w-.034,h-.047,.034,d*.447,.62,.79,1.07),
            (w-.072,h-.088,.033,d*.491,.31,.94,1.03),
            (w-.11,h-.142,.026,d*.5,0,1),
        ], color, CANVAS, 4, True)


def bench():
    # x = 3.46 is the guest's seat reference. The pad top is at y=.336.
    with place((3.47,0,17.91), yaw(-pi*.5)):
        rounded((0,.056,-.005), (2.829,.111,.592), NAVY, ENAMEL, .086,.018)
        rounded((0,.12,-.005), (2.782,.097,.58), WALNUT, WOOD, .067,.016)
        rounded((0,.184,0), (2.79,.049,.607), BRASS, ALLOY, .076,.011)
        plate((0,.124,.281), (2.568,.088,.026), "7d452b", ALLOY, .033,.008)
        for j in range(4):
            x = (j-1.5)*.628
            plate((x,.126,.298), (.592,.044,.014), HONEY, LIGHT, .019,.006)
            rounded((x,.265,.044), (.624,.142,.534), "275865", CANVAS, .043,.047, 5)
            # Welting follows the front corner around to the narrow side seam.
            tube([(x-.311,.234,.232), (x-.305,.234,.268), (x-.296,.234,.291),
                  (x-.263,.234,.303), (x+.263,.234,.303), (x+.296,.234,.291),
                  (x+.305,.234,.268), (x+.311,.234,.232)], .0041, "d29451", CORD, 5)
        with place((0,.514,-.214), pitch(-.142)):
            plate((0,0,-.068), (2.675,.612,.071), WALNUT, WOOD, .085,.017,5)
            plate((0,.272,-.067), (2.612,.041,.081), BRASS, ALLOY, .019,.009)
            for i in range(12):
                x = (i-5.5)*.209
                pad((x,.044,.011), .21,.517,.191,
                    shade("245963", (.984,1.,1.04,1.025)[i%4]))
                for end in (-1,1):
                    rivet((x+end*.062,-.049,.101), .006, "346976")
        for s in (-1,1):
            with place((s*1.308,0,0), yaw(s*pi*.5)):
                # Two contoured walnut cheeks held by a rounded metal guard.
                plate((0,.236,0), (.641,.419,.138), COPPER, ALLOY, .067,.015)
                plate((0,.242,.034), (.607,.368,.095), WALNUT, WOOD, .064,.009)
                plate((s*.2,.536,.003), (.251,.504,.131), BRASS, ALLOY, .107,.012)
                plate((s*.2,.536,.033), (.218,.473,.091), WALNUT, WOOD, .106,.012)
                tube([(-s*.29,.383,.036), (-s*.274,.418,.036), (-s*.226,.436,.036),
                      (s*.012,.44,.036), (s*.054,.462,.036), (s*.078,.514,.036),
                      (s*.086,.711,.036), (s*.1,.76,.036), (s*.14,.781,.036),
                      (s*.212,.795,.036)], .026, BRASS, ALLOY, 9)
                for x in (-.246,.246):
                    for y in (.104,.354):
                        rivet((x,y,.083), .012)
                star((0,.219,.084), .069, False)
    # Fold-out footboard below the seated traveller. His shorter shins leave
    # the soles 160 mm above the deck at the standard .336 bench height.
    with place((3.015,0,17.673),yaw(-pi*.5)):
        for s in (-1,1):
            x = s*.158
            beam((x,.045,-.198),(x,.115,.119),.027,.024,BRASS,ALLOY,.005)
            disc((x,.084,-.149),.043,BRASS,thickness=.061,n=12)
        rounded((0,.128,0),(.471,.043,.341),BRASS,ALLOY,.044,.011)
        rounded((0,.15,0),(.452,.02,.321),NAVY,ENAMEL,.038,.006)
        for i in range(-3,4):
            box((0,.159,i*.042),(.393,.003,.007),STEEL,ALLOY,.001)


def suitcase():
    with place((2.931, 0, 16.606), yaw(-1.957)):
        leather = "914427"
        trim = "582b21"
        # Split lid, brass brackets and a real upright handle.
        plate((0,.199,0), (.473,.361,.234), leather, WOOD, .052,.015, 7)
        for x in (-.207, .207):
            for z in (-.078,.078):
                cyl((x,.002,z), (x,.036,z), .017, NAVY, ENAMEL, 7)
        rim((0,.199,.073), .469,.354,.053,.008,.023, BRASS, ALLOY,.003,5)
        plate((0,.204,.117), (.446,.327,.013), trim, WOOD, .045,.005,5)
        plate((0,.204,.124), (.424,.305,.014), "ac5e35", WOOD, .036,.005,5)
        for s in (-1,1):
            x = s*.152
            rounded((x,.199,.009), (.038,.372,.267), trim, WOOD, .012,.009)
            for y in (.131,.166,.201,.325):
                rivet((x,y,.143), .005,"a47039",sides=6)
            plate((x,.267,.147), (.064,.076,.019), BRASS, ALLOY, .012,.005)
            plate((x,.267,.157), (.044,.054,.009), trim, WOOD, .008,.004)
            box((x,.277,.166), (.046,.013,.012), GILT, ALLOY, .004)
            for y in (.056,.343):
                plate((s*.211,y,.114), (.058,.057,.024), BRASS, ALLOY, .015,.006)
                rivet((s*.21,y,.128),.006)
            table((s*.072,.389,0), (.057,.018,.073), BRASS, ALLOY, .013,.005)
            cyl((s*.072,.389,0), (s*.072,.421,0), .013, BRASS, ALLOY, 9)
        tube([(-.072,.419,0),(-.065,.452,0),(-.041,.46,0),(.041,.46,0),
              (.065,.452,0),(.072,.419,0)], .014, trim, WOOD, 10)
        with place((-.045,.2,.138), roll(.146)):
            plate(O,(.102,.07,.009), "e9c589", CANVAS,.009,.002)
            star((0,0,.006), .025, False)


def leaf(at, direction, elevation, size, color):
    # Each leaf has a central fold and a slightly downturned tip.
    with place(at, yaw(direction)), place(O, pitch(-elevation)):
        m = meshes[LEAF]
        last = []
        for i, breadth in enumerate((.007,.224,.27,.21,.011)):
            t = i*.25
            row = []
            for s in (-1,0,1):
                point = (breadth*s*size, size*(.19*sin(pi*t)-abs(s)*.091*sin(pi*t)), size*t)
                normal = norm((s*.39, 1, -.565*cos(pi*t)))
                tone = shade(color, (.78+.30*t)*(1.15 if not s else 1))
                row.append(m.vertex(point, normal, tone, s*.5+.5, t))
            if last:
                m.connect(last, row)
            last = row


def flower(p, a, size):
    # Star-shaped white blossoms with a small honey centre face the windows
    # and the aisle. Distinctive against the cool void behind the glazing.
    with place(p, yaw(a)), place(O, pitch(-.281)):
        for i in range(5):
            with place(O, roll(tau*i/5)):
                ell((0,.459*size,0), (.335*size,.565*size,.18*size), "ffefd5", ENAMEL, 7,4,.13)
        ell((0,0,size*.15), (.299*size,.299*size,.223*size), "e9ad32", ENAMEL, 8,4)


def tree():
    # The southwest-facing escutcheon is legible from the doorway. Keep the
    # canopy inside the alcove beside the counter rather than across the hatch.
    rng = Random(63301)
    with place((3.383,0,19.708), yaw(-2.377)):
        turn(O, [(.001,.224),(.014,.246),(.055,.244),(.07,.232)], NAVY, ENAMEL, 28)
        turn(O, [(.041,.233),(.074,.239),(.51,.243),(.54,.257)], "7e432c", WOOD, 28)
        turn(O, [(.044,.237),(.054,.247),(.091,.247),(.097,.237)], BRASS, ALLOY, 28)
        turn(O, [(.511,.241),(.518,.26),(.566,.261),(.581,.247),(.581,.227)],
             BRASS, ALLOY, 28)
        turn(O, [(.557,.228),(.574,.225)], "3d311f", POT, 18)
        star((0,.33,.247), .088)
        foliage((0,.553,0),.163,.113,176)
        # The high curved trunk and spreading upper branches keep the silhouette
        # of a tree instead of a single sphere of leaves.
        trunk = [(0,.557,0),(-.032,.738,.009),(-.019,.819,.02),
                 (.045,.975,.001),(.031,1.075,0),(-.032,1.285,.036),(-.041,1.49,.068)]
        tube(trunk,[.047,.041,.039,.032,.024,.02,.012],"804526",WOOD,9)
        for j in range(17):
            a = j*2.39996
            k = j%3+3
            dx, dz = sin(a),cos(a)
            spread = .355-(k-3)*.036 + rng.uniform(-.047,.028)
            p0 = trunk[k]
            p1 = add(p0, (.088*dx,.1,.088*dz))
            p2 = (spread*.64*dx,p1[1]+rng.uniform(.012,.152),spread*.64*dz)
            p3 = (spread*dx,p2[1]+.119,spread*dz)
            tube([p0,p1,p2,p3],[.018,.014,.012,.008],"85472a",WOOD,6)
            for i in (-1,0,1):
                direction = a+i*1.13
                anchor = p3 if i==0 else p2
                q = (.098*sin(direction),rng.uniform(.118,.243),.098*cos(direction))
                end = add(anchor,q)
                tube([anchor, madd(anchor,q,.43),end],[.009,.006,.003],"9d6636",WOOD,5)
                for n in range(10):
                    leaf(madd(anchor,q,(n+.1)/10), direction+n*2.4,
                         rng.uniform(-.389,.895), rng.uniform(.111,.174),
                         rng.choice(("688e2d","9fbd4b","4b7427","799d35","477133")))
                if (i+j)%3==0:
                    flower(end, direction, rng.uniform(.041,.061))
            # Small blossom clusters follow the lit, aisle-facing branches.
            if dz>-.3 and j%2==0:
                twig = add(p3,(.036,.064,.112))
                tube([p3,twig],.004,"7b522e",WOOD,5)
                flower(twig, .29*sin(a), .061)
                flower(add(twig,(-.078,.078,-.023)), -.392, .043)
