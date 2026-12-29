# SPDX-License-Identifier: GPL-3.0-or-later
"""Open timber exchange with a striped rain fly and a warm sales counter."""
from kit import *  # noqa: F401, F403

WEST, EAST = 3.054, 7.19
SOUTH, NORTH = 4.032, 1.98
FRONT, BACK = 1.526, 4.353
LEFT, RIGHT = 2.687, 7.517
MIDDLE = (FRONT+BACK)/2


def stall():
    for x in [WEST, EAST]:
        for z in [NORTH, SOUTH]:
            p = (x, 0, z)
            seat(p, 2.389, .071, CEDAR)
            socket((x, 1.882, z), .103, .072, WHITE, STRIPE)
            beam((x, 1.946, z), (x+(.443 if x == WEST else -.443), 2.353, z),
                 .081, .079, CEDAR)
            beam((x, 1.946, z), (x, 2.361, z+(.443 if z == NORTH else -.443)),
                 .081, .079, CEDAR)
        box((x, 2.347, MIDDLE), (.112, .126, 2.753), TEAK, WOOD)
        for z in [2.285, 3.761]:
            cyl((x, 2.347, z), (x, 2.159, z), .018, BRASS, ALLOY, 6)
            lantern((x, 1.989, z), .869)
    for z in [NORTH, SOUTH]:
        box(((WEST+EAST)/2, 2.308, z), (4.606, .089, .112), INK, ENAMEL)
    for z in [NORTH, SOUTH]:
        box((5.145, 2.357, z), (4.79, .052, .063), BRASS, ALLOY)
    # Mains feed up the post to a weather-vane terminal and the string of lamps.
    beam((WEST, 2.081, 1.427), (WEST, 2.081, NORTH), .053, .052, INK, ENAMEL)
    cyl((WEST, 2.061, 1.427), (WEST, 3.231, 1.427), .031, INK, ALLOY, 7)
    socket((WEST, 3.143, 1.427), .053, .106, BRASS, ALLOY)
    socket((WEST, 3.249, 1.427), .033, .061, MINT, LIGHT)
    # Parcel-shaped cut brass emblem in an enamel medallion at the west gable.
    with place((2.647, 2.493, MIDDLE), roll(pi/2)):
        socket((0, -.088, 0), .303, .114, INK)
        hoop((0, .028, 0), .264, .014, BRASS, ALLOY, 18)
        pts = [(.164*cos(i*pi/3), .036, .164*sin(i*pi/3)) for i in range(6)]
        tube(pts+[pts[0]], .016, MILK, LIGHT, 5, closed=True)
        for i in [0, 2, 4]:
            cyl((0, .036, 0), pts[i], .014, MILK, LIGHT, 6)
    # Store desk facing north; the bay to its west remains walkable.
    with place((6.114, 0, 2.19)):
        box((0, .256, 0), (1.715, .507, .581), INK, ENAMEL, .041)
        for i in range(11):
            box((-.76+i*.152, .28, -.291), (.142, .431, .049),
                TEAK if i % 3 else CEDAR, WOOD, .009)
        for s in SIDES:
            box((.808*s, .271, 0), (.087, .511, .675), BRASS, ALLOY)
        rounded((0, .559, 0), (1.873, .103, .811), IVORY, ENAMEL, .081, .023, 2)
        box((0, .473, -.318), (1.493, .046, .026), MILK, GLOW, .009)
        # Scale with a dial and pan, a woven basket and a row of samples.
        with place((-.61, .611, -.072)):
            socket(O, .137, .071, WHITE, HULL)
            socket((0, .069, 0), .063, .109, BRASS, ALLOY)
            turn((0, .171, 0), [(0, .094), (.047, .177), (.072, .181)],
                 INK, ENAMEL, 10)
            face((0, .133, -.055), scale(Z, -1), .079, IVORY, ENAMEL, 10, .042)
            beam((0, .133, -.101), (.026, .183, -.101), .008, .009, RED, ENAMEL, 0)
        basket((.488, .612, -.077))
        for i in range(3):
            box((-.331+i*.136, .646, -.227), (.123, .069, .178),
                ["b76445", "f29548", "4eafaa"][i], ENAMEL, .011)
    # Planked rear shelf with bottles and folded canvas rolls.
    for x in [3.38, 5.129, 6.856]:
        seat((x, 0, 3.868), 1.406, .043)
    for y in [.277, .844]:
        box((5.124, y, 3.839), (3.611, .079, .434), TEAK, WOOD, .014)
    for x in [3.86, 4.695, 5.556, 6.413]:
        trunk((x, .317, 3.809), .726, .392, .374, WHITE if x < 5 else "de8150")
    for x in [3.617, 3.989, 6.232, 6.638]:
        bottle((x, .884, 3.85), .479, WHITE if x > 5 else "da8045")
    for i in range(3):
        z = 3.83
        y = .976+.185*i
        cyl((4.448, y, z), (5.607, y, z), .092, IVORY if i == 1 else WHITE, FLY, 10)
        for x in [4.584, 5.383]:
            cyl((x, y, z), (x+.061, y, z), .096, COPPER, ALLOY, 10)
    # Half-open delivery cache, outside the route under the canopy.
    trunk((1.963, 0, 3.632), .917, .587, .764, WHITE)
    basket((1.978, .592, 3.647))
    trunk((2.133, 0, 2.814), .792, .414, .695, "dc7847")
    trunk((1.953, 0, -3.235), .775, .588, .868, "fab14b")
    bottle((1.822, 0, -2.436), .624, IVORY)
    bottle((2.212, 0, -2.436), .72, "e06f37")


def basket(at):
    with place(at):
        turn(O, [(0., .133), (.136, .187), (.172, .188)], TEAK, WOOD, 11)
        for y in [.04, .15]:
            hoop((0, y, 0), .145+y*.309, .012, ROPE, CORD, 11, 4)
        for i in range(7):
            t = tau*i/6
            p = (.112*cos(t), .205, .109*sin(t)) if i < 6 else (0, .249, 0)
            ell(p, (.064, .062, .062), ["ff654a", "f79833", "e5433c"][i % 3],
                PLAIN, 7, 4, .28)
            cyl(add(p, (0, .054, 0)), add(p, (.017, .083, 0)), .008, INK, WOOD, 4)


def canopy(biome):
    # Same rectangular footprint. Curved crown, butterfly shade, sharp rain
    # ridge, staggered vents and petal eaves produce distinct street profiles.
    def height(x, z):
        u = abs((z-MIDDLE)/(MIDDLE-FRONT))
        f = (x-LEFT)/(RIGHT-LEFT)
        t = sin(f*pi)**2
        if biome == "fen":
            h = .573*(1-u)**2+.263*(1-t)
        elif biome == "reed":
            h = .933*(1-u)+.197*t
        elif biome == "prism":
            h = .683*(1-u)+.257*abs(2*(u*2 % 1)-1)-.165*t
        elif biome == "orchard":
            h = .709*(1-u*u)+.084*t
        elif biome == "autumn":
            h = .656*(1-u**1.56)+.202*(1-t)
        elif biome == "ember":
            h = min(.375, 1.174*(1-u))+.074*t
        else:
            h = .437*u*u+.211*(1-t)
        return 2.471+h-.026*sin(12*pi*f)**2

    def cloth(x, k):
        z = FRONT+k*(BACK-FRONT)/12
        return x, height(x, z), z

    for i in range(12):
        c, finish = (IVORY, CANVAS) if i % 3 == 1 else (WHITE, FLY)
        x0, x1 = LEFT+(RIGHT-LEFT)*i/12, LEFT+(RIGHT-LEFT)*(i+1)/12
        xs = [x0, (x0+x1)*.5, x1]
        for k in range(12):
            for a, b in zip(xs, xs[1:]):
                panel(cloth(a, k), cloth(b, k), cloth(b, k+1), cloth(a, k+1), c, finish)
        tube([cloth(x0, k) for k in range(13)], .015, BRASS, ALLOY, 5)
        for k in [0, 12]:
            a, b = cloth(x0, k), cloth(x1, k)
            s = -1 if k == 0 else 1
            hem = []
            for j in range(5):
                p = mix(a, b, j/4)
                q = add(p, (0, -.16-.102*sin(j*pi/4), .035*s))
                if j:
                    panel(mix(a, b, (j-1)/4), p, q, hem[-1], c, finish, scale(Z, s))
                hem.append(q)
            tube(hem, .016, WHITE, TRIM, 5)
    for x in [LEFT, RIGHT]:
        tube([cloth(x, k) for k in range(13)], .043, BRASS, ALLOY, 6)
        for i in range(12):
            a, b = cloth(x, i), cloth(x, i+1)
            panel(a, b, (x, 2.389, b[2]), (x, 2.389, a[2]), WHITE, TRIM, X)
        box((x, 2.383, MIDDLE), (.067, .059, BACK-FRONT), BRASS, ALLOY)


def folio():
    """Handheld manifest reader, including a small mechanical scroll wheel."""
    rounded(O, (.306, .039, .193), INK, ENAMEL, .019, .007, 2)
    box((.014, .021, 0), (.214, .005, .167), "163948", ENAMEL, .002)
    for side in SIDES:
        box((.145*side, .0, .0), (.019, .045, .172), COPPER, ALLOY, .006)
        box((.042*side, -.021, 0), (.047, .01, .135), WHITE, STRIPE, .002)
    for i, width in enumerate((.09, .118, .051, .102)):
        z = .048 - .032*i
        box((.087 - width*.5, .026, z), (width, .004, .011), MINT, GLOW, .001)
        box((-.061, .026, z), (.016, .004, .011), MILK, GLOW, .001)
    cyl((-.115, .019, -.026), (-.115, .019, .026), .015, BRASS, ALLOY, 9)
