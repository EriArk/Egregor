# SPDX-License-Identifier: GPL-3.0-or-later
"""Upper floors for seven climates. Base envelope 3.4 x 2.6 m, +Z to lane.
Each returns the standing seam or lantern crown supporting its own trade vane.
Keep the base flue at (+1.05,-.69) and the Basin's central drain clear."""
from math import pi, cos, sin

from kit import (ALLOY, CORD, CORE, ENAMEL, GOLD, INK, IVORY, LIGHT, MIDDLE, NEAR, O, PLAIN, POT,
                 SIDES, WOOD, add, box, cyl, ell, f, level, norm, pitch, place, quad, roll, rr, shade,
                 tube, turn, yaw)
from pottery import (AQUA, BRONZE, CREAM, HONEY, LINEN, NIGHT, RED, SILK, WALNUT, WHITE, arc, batten, bulb,
                     cabochon, cord, flower, fold, leaf, roundel, spar, spray, window)


def canopy(section, face, rear, plaster, tile, *, glass=False, close=True):
    """An extruded cross section. Close the end planks down to the
    original roof. The cap run is continuous all the way to the drip."""
    z1 = face + .166
    z0 = rear - .122
    with level(CORE):
        roof = CORD if glass else ENAMEL
        for i, (x, h) in enumerate(section[1:]):
            u, k = section[i]
            n = norm((k-h, x-u, 0.))
            quad((u, k, z0), (x, h, z0), (x, h, z1), (u, k, z1),
                 n, shade(tile, rr(.92, 1.07)), roof, x-u, z1-z0)
            for z, s in ((face, 1), (rear, -1)):
                if close:
                    quad((u, 1.706, z), (x, 1.706, z), (x, h, z), (u, k, z),
                         (0, 0, s), plaster, PLAIN, x-u, 1.3)
                end = z1 if s > 0 else z0
                spar((u, k, end), (x, h, end), .093, NIGHT if glass else WALNUT)
        if close:
            for x, y in (section[0], section[-1]):
                batten((x, (1.71+y)*.5, (face+rear)*.5), (.08, y-1.71, face-rear), plaster)
                for z in (face, rear):
                    batten((x, (1.71+y)*.5, z), (.111, y-1.674, .107), WALNUT)
    with level(MIDDLE):
        for i, (x, h) in enumerate(section[1:]):
            u, k = section[i]
            cyl((u, k, z1+.054), (x, h, z1+.054), .016, GOLD, ALLOY, 5)
            if close and not glass:
                quad((u, k-.056, z0), (x, h-.056, z0), (x, h-.056, z1), (u, k-.056, z1),
                     norm((h-k, u-x, 0)), WALNUT, WOOD)
            for j in range(1, 5):
                z = z0 + j*(z1-z0)/5
                spar((u, k+.008, z), (x, h+.008, z), .029, GOLD if glass else shade(tile, .69), ENAMEL)
        for x, h in section:
            cyl((x, h+.006, z0), (x, h+.006, z1), .024, BRONZE if glass else tile, ALLOY, 6)
    with level(NEAR):
        if close:
            for x, y in (section[0], section[-1]):
                for j in range(3):
                    batten((x, y-.107-j*.18, (face+rear)*.5), (.092, .031, face-rear), shade(plaster, .65))


def blossom_box(p, length, colour, foliage="6b913b"):
    with place(p):
        with level(CORE):
            batten(O, (length, .136, .227), "ae4929", POT)
        with level(MIDDLE):
            batten((0, .062, .016), (length+.06, .046, .239), GOLD, ALLOY)
            for s in SIDES:
                x = s*(length*.5-.077)
                spar((x, -.22, -.117), (x, -.06, .084), .049)
            for j in range(10):
                x = (j/9-.5) * (length-.09)
                leaf((x, .072, .016), (rr(-.112, .106), rr(.097, .189), .093), .055,
                     shade(foliage, rr(.81, 1.22)))
            for j in range(6):
                x = (j/5-.5) * (length-.13)
                flower((x, .132+.042*sin(j*1.62), .107), .079 if j%2 else .061, colour)
        with level(NEAR):
            spray((length*.39, .083, .136), -.328, foliage, colour)


def hatch(p, r, bars=True):
    with place(p):
        with level(CORE):
            cabochon(O, r+.067, NIGHT, ENAMEL, 14, .058)
            cabochon((0, 0, .037), r, AQUA, CORD, 16)
        with level(MIDDLE):
            roundel((0, 0, .049), r, .027, GOLD, 16)
            if bars:
                for direction in (0, pi*.5):
                    with place((0, 0, .054), roll(direction)):
                        batten(O, (r*1.91, .029, .022), IVORY)
        with level(NEAR):
            for i in range(8):
                a = i*pi*.25
                cabochon(((r+.047)*cos(a), (r+.047)*sin(a), .026), .009, HONEY, n=5)


def vents(x, face, y):
    # Short lit louvres on the ends that face arriving pedestrians.
    with level(MIDDLE):
        for s in SIDES:
            with place((s*(x+.049), y, (face-.24)*.5), yaw(s*pi/2)):
                batten(O, (.627, .249, .037), NIGHT, ENAMEL)
                for j in range(4):
                    batten((0, .059*j-.087, .029), (.561, .032, .023), HONEY, LIGHT)
                with f.hanging(LINEN):
                    for side in SIDES:
                        batten((side*.249, 0, .046), (.052, .256, .043), SILK, ENAMEL)
                    batten((0, .139, .047), (.727, .048, .12), WHITE, ENAMEL)
                batten((0, -.134, .041), (.662, .048, .12), WALNUT)


def orchard():
    # A steep curved apple-house gable and broad shuttered window. The
    # flowering box projects above the ground-floor kitchen, not the door.
    x = .421
    with place((x, 0, 0)):
        canopy([(-1.062, 2.61), (-.776, 2.674), (-.405, 2.947), (0, 3.59),
                (.405, 2.947), (.776, 2.674), (1.062, 2.61)], 1.094, -.362, "f0cc88", "177461")
        with level(CORE):
            window((0, 2.662, 1.116), .94, .619, "286958", 3)
            with place((0, 2.666, -.411), yaw(pi)):
                window(O, .804, .539, WALNUT)
            for s in SIDES:
                with place((s*.665, 2.581, 1.139), yaw(-s*.191)):
                    batten(O, (.276, .526, .082), RED, ENAMEL)
            cyl((0, 3.591, -.488), (0, 3.591, 1.305), .062, BRONZE, ENAMEL, 8)
        with level(MIDDLE):
            tube(arc((0, 2.962, 1.173), .392, .237), .032, WALNUT, WOOD, 5)
            for i in range(5):
                a = (i+1)*pi/6
                spar((0, 2.96, 1.136), (.392*cos(a), 2.966+.22*sin(a), 1.136), .024, GOLD, ALLOY)
            for s in SIDES:
                for j in range(6):
                    with place((s*.665, 2.412+j*.074, 1.197), pitch(-.277)):
                        batten(O, (.241, .046, .046), "d77737", ENAMEL)
                spar((s*.992, 2.34, 1.08), (s*.85, 2.628, 1.202), .064)
                spray((s*.965, 2.597, 1.224), -.64, "7f9b36", "fff2cb")
            flower((0, 3.316, 1.258), .132, "ffcf61")
        vents(1.062, 1.094, 2.402)
        blossom_box((0, 2.273, 1.264), 1.379, "ff8b72")
    return x, 3.615


def autumn():
    # Two staggered lofts and a drying line of preserved fruit.
    for j, (x, base, height) in enumerate([(-.896, .674, 3.198), (.481, 1.032, 3.684)]):
        a = .511 if not j else .739
        with place((x, 0, 0)):
            vents(a, base, height-.764)
            canopy([(-a, height-.534), (-a*.63, height-.236), (-a*.58, height-.056),
                    (a*.58, height-.056), (a*.63, height-.236), (a, height-.534)],
                   base, -.259, "f1a85f", "943733" if j else "47694d")
            with level(CORE):
                window((0, height-.591, base+.031), a*1.32, .563 if j else .482, "774037", 2)
                batten((0, height-.025, .219), (a*1.23, .11, 1.17 if not j else 1.737), WALNUT)
            with level(MIDDLE):
                for s in SIDES:
                    for i in range(3):
                        batten((s*a*(1.-i*.159), height-.55+.173*i, base+.152), (.156, .172, .119), "a4402a", POT)
                    batten((s*a*.83, height-.635, base+.092), (.065, .632, .106), "497056", ENAMEL)
                cabochon((0, height-.177, base+.054), .071, HONEY, LIGHT, n=9)
                batten((0, height-.92, base+.092), (a*1.972, .067, .193), WALNUT)
                if j:
                    for i in range(4):
                        spray((a*(i/2-.75), height-.928, base+.158), -.33, "bf6230", "ffce52")
    with level(MIDDLE):
        line = cord((-1.37, 2.634, .717), (1.166, 2.783, 1.217), .326, .012, WALNUT, 20)
        for j, p in enumerate(line[1:-1]):
            ell(add(p, (0, -.047, 0)), (.053, .07, .059), "c73517" if j%3 else HONEY, POT, 6, 4)
        spray((1.144, 3.124, 1.228), -.803, "c16828", "ffe2a2")
    return .481, 3.704


def steppe():
    # A square louvred wind tower and a low, taut wool shelter.
    x = -.95
    with level(CORE):
        box((x, 2.711, -.095), (.76, 1.833, .79), "d18f52", PLAIN, .064)
        for y in (3.061, 3.679):
            batten((x, y, -.098), (.889, .114, .944), NIGHT, ENAMEL)
        for j in range(4):
            with place((x, 0, -.095), yaw(j*pi*.5)):
                batten((0, 3.359, .4), (.608, .504, .028), INK)
                for i in range(4):
                    with place((0, 3.192+i*.122, .435), pitch(-.457)):
                        batten(O, (.608, .072, .111), GOLD, ALLOY)
        batten((.48, 2.27, .496), (1.866, .767, 1.189), "ddad6b", PLAIN)
        window((.48, 2.554, 1.091), 1.576, .432, "254953", 5)
        for s in SIDES:
            spar((.48+s*.88, 2.274, 1.108), (.48+s*.88, 3.157, 1.108), .075)
    canopy([(-.51, 3.142), (-.082, 2.951), (.48, 2.85), (1.07, 2.932), (1.461, 3.086)],
           1.196, -.061, SILK, CREAM, close=False)
    with level(MIDDLE):
        for j in range(6):
            a = j*.314-.479
            b = a+.304
            def edge(t):
                return (t, 2.85+.269*abs(t-.48), 1.357)
            fold(edge(a), edge(b), .124, curve=.012, scallop=.071)
        for s in SIDES:
            cord((s*.892+.48, 3.119, 1.138), (s*1.52, 1.968, .627), .146)
            bulb((.48+s*.873, 2.458, 1.257), .089, HONEY)
            for j in range(4):
                spar((x+s*.294, 2.51+j*.114, .316), (x+s*.018, 2.379+j*.114, .316), .032, CREAM)
    return x, 3.741


def reed():
    # Cambered deckhouse, hoops of an overturned cutter and a catch of
    # cork-net floats. Keep the upturned stems open to the sky.
    section = [(x*.507, 3.036+.059*x*x) for x in range(-3, 4)]
    canopy(section, .98, -.286, "478c82", "954329")
    with level(CORE):
        for s in SIDES:
            tube([(s*1.109, 3.329, 1.11), (s*1.391, 3.444, 1.11),
                  (s*1.532, 3.619, 1.11), (s*1.509, 3.726, 1.11)],
                 [.072, .102, .078, .034], "a85931", WOOD, 7)
        batten((0, 2.316, 1.017), (3.099, .144, .139), WALNUT)
        for i in range(5):
            s = i-2
            batten((s*.7, 2.641, 1.029), (.094, .703+.137*abs(s), .106), NIGHT, ENAMEL)
    for i in range(4):
        x = (i-1.5)*.707
        hatch((x, 2.717+.067*(i-1.5)**2, 1.052), .223 if i in (0, 3) else .202)
    with level(MIDDLE):
        for j in range(4):
            batten((0, 2.145-j*.093, 1.001), (2.988, .053, .046), "e19155", WOOD)
        for s in SIDES:
            line = cord((s*1.499, 3.307, 1.125), (s*.116, 2.361, 1.117), .274, .014, "dfaa62")
            for j in range(1, 12):
                with place(line[j], roll(s*.383)):
                    cyl((0, -.147, 0), (0, .009, 0), .008, GOLD, ALLOY, 5)
                    ell((0, -.109, 0), (.049, .086, .049), RED if j%2 else IVORY, POT, 7, 4)
            for i in range(3):
                spar((s*1.484, 3.45-i*.093, 1.032), (s*1.082, 3.243-i*.093, 1.032),
                     .041, CREAM)
            with place((s*1.501, 2.671, .28), yaw(s*pi/2)):
                window((0, 0, .062), .769, .501, WALNUT, 2)
    return .0, 3.056


def fen():
    # Eight-sided lantern room. The ribbed shell ends in a rain cap.
    x, z = .312, -.12
    profile = [(2.858, 1.173), (2.953, 1.121), (3.171, .786), (3.253, .491),
               (3.408, .228), (3.586, .127)]
    with place((x, 0, z)):
        with level(CORE):
            turn(O, [(1.711, .854), (2.287, 1.012), (2.36, 1.036),
                     (2.398, .912)], "344654", WOOD, 8)
            turn(O, [(2.329, .926), (2.887, .926)], "679b94", CORD, 8)
            turn(O, profile, "326d66", ENAMEL, 16)
            for y, r in [(2.378, 1.057), (2.846, 1.168), (3.511, .184)]:
                turn(O, [(y-.04, r), (y+.033, r)], GOLD, ALLOY, 16)
        with level(MIDDLE):
            for i in range(8):
                with place(B=yaw(i*pi/4)):
                    spar((0, 2.319, .942), (0, 2.878, .942), .087)
                    tube([(0, y, r) for y, r in profile], .027, BRONZE, ALLOY, 6)
                    spar((.009, 2.649, .936), (.64, 2.649, .668), .02, IVORY)
                    if i in [1, 2, 3, 5, 6, 7]:
                        spray((0, 2.865, 1.153), -.67-(i%3)*.122, "62a16b", "c9bcf3")
            for j in range(12):
                with place(B=yaw(j*pi/6)):
                    spar((0, 2.212, .937), (0, 2.366, 1.042), .054)
        with level(NEAR):
            for i in range(8):
                with place(B=yaw((i+.5)*pi/4)):
                    tube(arc((0, 2.619, .894), .281, .213, 7), .018, GOLD, ALLOY, 5)
                    cyl((0, 2.879, 1.081), (0, 2.592, 1.081), .009, GOLD, ALLOY, 5)
                    bulb((0, 2.529, 1.081), .068, "b4ffbd")
    with level(CORE):
        batten((-.76, 2.068, .584), (.96, .526, .963), "45605c", WOOD)
        batten((-.76, 2.317, .571), (1.08, .081, 1.137), "954328", ENAMEL)
    hatch((-.782, 2.131, 1.137), .153)
    blossom_box((.293, 2.282, .991), 1.153, "dcb6ff", "3d8356")
    return x, profile[-1][0]


def prism():
    # A folded, faceted sun room. The crest splits above the rain race.
    section = [(-1.391, 2.651), (-1.064, 3.118), (-.743, 3.421), (-.13, 2.999),
               (.333, 3.517), (.726, 3.783), (1.31, 3.149), (1.424, 2.604)]
    canopy(section, .982, -.228, "395d74", "5fbed1", glass=True)
    with level(CORE):
        for j, (x, y) in enumerate(section[1:]):
            u, h = section[j]
            right = (x, y-.062, 1.013)
            left = (u, h-.062, 1.013)
            quad((u, 2.273, 1.013), (x, 2.273, 1.013), right, left, (0, 0, 1),
                 ["67c8cf", "4992ae", "777ba7"][j%3], CORD)
            spar(left, (u, 2.199, 1.047), .063, NIGHT, ENAMEL)
            spar((u, 2.276, 1.08), (x, 2.276, 1.08), .116, NIGHT, ENAMEL)
        batten((0, 2.727, 1.043), (2.691, .049, .063), BRONZE, ALLOY)
    with level(MIDDLE):
        for i, (x, h) in enumerate([(-.742, 2.384), (.655, 2.43)]):
            for j in range(5):
                u = x+(j-2)*.261
                top = 3.131-.171*abs(j-2)+i*.213
                spar((x, h, 1.104), (u, top, 1.104), .025, CREAM)
                with place((u, top, 1.109), roll(pi*.25)):
                    batten(O, (.101, .101, .031), HONEY if not i else "8af9f3", LIGHT)
            cabochon((x, h, 1.107), .165, HONEY, LIGHT, 12, .054)
            roundel((x, h, 1.167), .163, .016, GOLD)
        for s in SIDES:
            with place((s*1.416, 2.371, .297), yaw(s*pi/2)):
                window((0, 0, .044), .836, .423, "405c7b", 3)
        for i, (x, y) in enumerate(section[1:-1]):
            if i == 2:
                continue
            cabochon((x, y, 1.219), .071, "93ffea", LIGHT, n=6)
        # Slim drops catch the gutters, never closing their opening.
        for s in SIDES:
            x = 1.336*s
            tube([(x, 2.556, 1.188), (x, 2.384, 1.22),
                  (x*.74, 2.178, 1.239), (x*.234, 2.027, 1.216)], .034, GOLD, ALLOY, 7)
    return .726, 3.817


def ember():
    # A rounded masonry bakehouse with twin ceramic flues and a deep
    # circular reading window in the vault. The gutter remains open below.
    x = .576
    with level(CORE):
        turn((x, 0, .177), [(1.756, .657), (2.119, .831), (2.334, .857),
             (2.407, .814), (3.047, .8), (3.127, .902)], "ae482a", POT, 16)
        turn((x, 0, .177), [(3.09, .908), (3.167, .96), (3.264, .742),
             (3.371, .297), (3.537, .246)], NIGHT, ENAMEL, 16)
        cyl((x, 3.365, -.12), (x, 3.62, -.12), .083, GOLD, ALLOY, 9)
        for j in range(2):
            p = (-.742-j*.529, 0, .153+j*.407)
            y = 3.643-j*.522
            turn(p, [(1.721, .251), (2.227, .251), (2.54, .198), (y-.211, .173),
                     (y-.144, .217), (y, .226)], "813b28", POT, 9)
            turn(p, [(y-.127, .221), (y-.069, .235)], HONEY, LIGHT, 9)
            turn(p, [(y, .275), (y+.091, .224), (y+.186, .091)], NIGHT, ENAMEL, 9)
    hatch((x, 2.717, 1.023), .352, False)
    with level(MIDDLE):
        for y, r in [(2.389, .856), (3.094, .91), (3.186, .909), (3.483, .276)]:
            turn((x, 0, .177), [(y-.024, r), (y+.024, r)], GOLD, ALLOY, 16)
        for j in range(-2, 3):
            height = .294*(1.-.146*j*j)
            batten((x+j*.128, 2.717, 1.083), (.024, height*2., .043), BRONZE, ALLOY)
        batten((x, 2.736, 1.087), (.663, .034, .038), GOLD, ALLOY)
        for s in SIDES:
            with place((x, 0, .177), yaw(s*1.31)):
                hatch((0, 2.708, .821), .191)
        for j in range(2):
            with place((-.742-j*.529, 0, .153+j*.407)):
                for y in [2.367, 2.708, 2.985-j*.141]:
                    cyl((0, y, 0), (0, y+.045, 0), .238, GOLD, ALLOY, 9)
        spar((-.749, 2.581, .179), (.018, 2.646, .179), .093, BRONZE, ALLOY)
    return x, 3.627
