# SPDX-License-Identifier: GPL-3.0-or-later
"""A daylight court glimpsed past the low sill. Every bed is outside the hull."""
from math import cos, sin, tau

from studio import (BARK, CHESTNUT, ENAMEL, HONEY, LEAF, LIT, MALT, MILK, MINT, MOTES, O,
                    OAK, PLAIN, SIDES, SKY, TEAL, WATER, WOOD, add, bob, box, choose,
                    cross, ell, face, fern, foliage, lantern, mix, norm, place, polygon,
                    roll, rr, slab, strand, sub, tapered, tube, turn, yaw)

# Foliage in shadow, half light, sun, reflected sky and flowers. Shape and habit
# follow the shore survey as well as the season.
BIOMES = {
    "orchard": ("216651", "529941", "93c844", "daeb89", "ffa1a9"),
    "autumn": ("933743", "cf3e27", "ff7833", "ffbf32", "ffd462"),
    "fen": ("164658", "1e7867", "4db184", "a1e0a6", "6ffff1"),
    "reed": ("207464", "769745", "cdd55b", "fff69f", "ffb45e"),
    "steppe": ("813b37", "b45231", "dd853a", "ffd652", "ffe0ae"),
    "ember": ("362d47", "883a49", "ef452d", "ff9932", "ffde66"),
    "prism": ("364197", "4078cd", "41ccdf", "9bfdfa", "f6b4ec"),
}


def court():
    # A painted horizon well past the two rows of miniature trees. Its top,
    # bottom and cheeks also close the view from next to the masonry reveals.
    slab((0, 3.27, -10.228), (12.37, 10.31, .228), MILK, SKY)
    for s in SIDES:
        slab((s*6.13, 3.27, -7.033), (.231, 10.31, 6.47), MILK, SKY)
        slab((s*4.951, 2.463, -4.601), (2.409, 5.316, .231), TEAL, PLAIN)
    slab((0, 7.97, -7.08), (12.37, .213, 6.31), MILK, SKY)
    slab((0, .343, -7.35), (12.408, .297, 6.486), TEAL, WATER)
    # A low, receding brick channel around the water. Full parallax between
    # window lattice, flowering herbs, boughs, stream and distant hill-glass.
    for i in range(-8, 9):
        box((.447*i, .576, -4.708), (.443, .439, .608), choose([CHESTNUT, TEAL, BARK]), PLAIN)
        box((.447*i, .782, -4.722), (.442, .104, .643), MALT)
    for s in SIDES:
        box((s*3.233, .581, -6.626), (3.31, .346, 2.303), TEAL, PLAIN, .059)
        box((s*3.11, .804, -6.626), (1.825, .44, 1.503), BARK, PLAIN, .043)
        tube([(0, 4.029, -4.769), (s*3.799, 3.077, -4.769)], .123, BARK, WOOD, 8)
        for k in range(6):
            x = s*(2.374+k*.367)
            z = -5.63-k*.42
            y = .882+k*.114
            box((x, .521, z), (1.51, 2*y-1.042, .462), TEAL, PLAIN)
            box((x, y, z), (1.553, .084, .501), "b57852", PLAIN)
        for j in range(3):
            spindle_x = s*(1.877+j*.684)
            spindle_z = -6.05-j*.8
            with place((spindle_x, .455, spindle_z)):
                turn(O, [(0, .097), (.711, .083), (.755, .138), (.834, .119)], MALT, WOOD, 9)
                lantern((0, .812, 0), .119, "basin")
                if j<2:
                    tube(strand((0, .637, 0), (s*.684, .637, -.8), .244), .025, OAK, WOOD, 5)
        # The angled sill below the sash closes even the steepest downward sightline.
        slab((s*2.142, .306, -4.286), (4.311, .866, .289), MALT, WOOD)
    for j in range(13):
        x, z = rr(-1.47, 1.47), rr(-7.81, -5.478)
        turn((x, .496, z), [(0, .117), (.018, .123)], "538d72", LEAF, 8)
        if j%3:
            ell((x, .559, z), (.068, .066, .068), "ffc0ba", LIT, 6, 4)
    # Individually seeded dust motes, all in the same draw as the channel.
    for j in range(47):
        p = (rr(-3.441, 3.441), rr(.904, 3.23), rr(-6.341, -4.953))
        with place(p):
            face(O, rr(.012, .032), rr(.019, .038), HONEY if j%3 else MINT, MOTES)


def spray(p, r, colors, count=27, maple=False):
    for i in range(count):
        a = i*2.4
        d = rr(.49, 1.21)*r
        u = (d*cos(a), rr(-.36, .77)*r, d*sin(a))
        q = add(p, u)
        color = choose(colors)
        if maple:
            root = mix(p, q, .45)
            for j in (-1, 0, 1):
                leaf = add(root, (d*cos(a+.47*j)*.59, u[1]*.61, d*sin(a+.47*j)*.59))
                foliage(root, leaf, .173*r, color, LEAF, .12*r)
        else:
            foliage(p, q, .258*r, color, LEAF, .354*r)


def petals(p, r, c):
    for j in range(5):
        a = j*tau/5
        foliage(p, add(p, (cos(a)*r, sin(a)*r, .15*r)), .31*r, c, LEAF, .11*r)
    bob(add(p, (0, 0, .153*r)), r*.317, HONEY, LIT)


def tree(p, h, side, climate, colors):
    # Crooked, spiralling forks and pendant willow boughs. Splay the crown
    # outwards so the host always has a patch of horizon behind their head.
    willow = climate=="fen"
    maple = climate=="autumn"
    root = p
    knee = add(root, (side*.139*h, .277*h, -.087*h))
    fork = add(root, (side*.057*h, .55*h, .051*h))
    tip = add(root, (side*.214*h, .88*h, -.097*h))
    tapered([root, knee, fork, tip], [.092*h, .066*h, .039*h, .021*h], BARK, WOOD, 8)
    for j in range(10):
        a = j*2.4
        t = j/10
        p = mix(knee, fork, t*2) if t<.5 else mix(fork, tip, t*2-1)
        d = rr(.247, .398)*h
        q = add(p, (d*cos(a), h*rr(.142, .261), .7*d*sin(a)))
        elbow = add(mix(p, q, .62), (0, -.083*h, 0))
        tapered([p, elbow, q], [.038*h, .024*h, .007*h], CHESTNUT, WOOD, 6)
        for sign in SIDES:
            end = add(q, (.116*h*cos(a+.92*sign), .081*h, .097*h*sin(a+.92*sign)))
            tapered([elbow, q, end], [.019*h, .015*h, .003*h], MALT, WOOD, 5)
            palette = colors[1:4] if j>4 else colors[:3]
            if willow:
                for u in range(4):
                    start = add(end, (.039*h*(u-1.5), 0, rr(-.071, .071)*h))
                    bottom = add(start, (.107*h*cos(a), -rr(.178, .47)*h, -.019*h))
                    for i in range(7):
                        anchor = mix(start, bottom, i/7)
                        target = add(anchor, ((1 if i%2 else -1)*.049*h, -.132*h, .029*h))
                        foliage(anchor, target, .024*h, palette[(i+u)%3])
            else:
                ell(end, (.149*h, .098*h, .147*h), palette[1], LEAF, 7, 4, .35)
                spray(add(end, (0, .021*h, 0)), .19*h, palette, 13 if maple else 27, maple)
                if j%3:
                    petals(add(end, (0, .019*h, .165*h)), .047*h, colors[4])


def spires(p, h, side, climate, colors):
    basalt = climate=="ember"
    mesa = climate=="steppe"
    for j in range(10):
        a = j*2.4
        d = (j/10)**.5
        y = h*(1.-.6*d)*rr(.77, 1.13)
        k = h*rr(.091, .184)
        width = y*.236 if not (mesa or basalt) else k
        q = add(p, (.387*d*h*cos(a), -.353, .315*d*h*sin(a)))
        with place(q, yaw(a)), place(B=roll(-d*(.09 if mesa or basalt else .599))):
            tint = "413749" if basalt else colors[j%2]
            if basalt or mesa:
                n = 7 if basalt else 10
                turn(O, [(0, width*1.19), (y*.66, width), (y*.92, width*.921), (y, width*.82)],
                     tint, PLAIN, n)
                if j%2:
                    for f in (.69, .794, .949):
                        turn(O, [(y*f, width*1.021), (y*f+.041, width*1.033)],
                             colors[2] if mesa else "74414a", PLAIN, n)
                fern((0, y, 0), k*(1.153 if mesa else 1.72), colors[1:4])
                if basalt:
                    for t in range(4):
                        ell((.041*t, y+.036, 0), (.059, .058, .059), colors[3], LIT, 6, 4)
            else:
                # Independently cut facets, with an opaline vein on each point.
                with place(B=yaw(rr(0, tau))):
                    for i in range(5):
                        u = (cos(tau*i/5)*width, y*.779, sin(tau*i/5)*width)
                        v = (cos(tau*(i+1)/5)*width, y*.779, sin(tau*(i+1)/5)*width)
                        tip = (0, y, 0)
                        foot = (u[0], 0, u[2])
                        n = norm(cross(sub(foot, u), sub(v, u)))
                        polygon([u, v, (v[0], 0, v[2]), foot], colors[i%3], ENAMEL, n)
                        polygon([u, v, tip], colors[2+i%3], LIT if i==1 else ENAMEL,
                                norm(cross(sub(tip, u), sub(v, u))))
                    tube([(0, 0, width*.55), (0, y*.777, width*1.061), (0, y, 0)],
                         .015, MINT, LIT, 5)


def rushes(p, h, side, climate, colors):
    for i in range(22):
        a = i*2.4
        x = rr(-.728, .728)
        start = add(p, (x, -.087, .6*sin(a)))
        k = h*rr(.46, 1.)
        elbow = add(start, (.212*cos(a), k*.474, .214*sin(a)))
        top = add(start, (.441*cos(a), k, .348*sin(a)))
        tapered([start, elbow, top], [.029, .019, .012], colors[1], LEAF, 5)
        for q in range(5):
            foot = mix(start, elbow, .22*q)
            foliage(foot, add(foot, (.509*cos(a+q), .481+.2*q, .417*sin(a+q))),
                    .084, choose(colors[:3]), LEAF, .198)
        if climate=="reed":
            ell(top, (.063, .196, .066), colors[4], LEAF, 6, 5, .56)
        else:
            cone = add(top, (.018, .182, 0))
            for j in range(6):
                q = mix(top, cone, j/6)
                foliage(q, add(q, (.087*(1-2*(j%2)), .132, .013)), .046, colors[4])


def garden(climate):
    colors = BIOMES[climate]
    habit = tree if climate in ("orchard", "autumn", "fen") else (rushes if climate=="reed" else spires)
    for s in SIDES:
        habit((s*3.133, 1.016, -6.626), 2.523+.343*s, s, climate, colors)
        if climate=="steppe":
            rushes((s*2.188, .8, -5.635), 1.365, s, climate, colors)
        for k in range(6):
            p = (s*(2.374+k*.367), .891+k*.114, -5.63-k*.42)
            fern(p, rr(.375, .772), colors[:3])
        # High vines soften the crown without crossing faces at the table.
        for j in range(8):
            x = s*(.799+j*.377)
            start = (x, 3.812-.251*abs(x), -4.538)
            h = rr(.244, .593)+(.35 if climate=="fen" else 0)
            tail = add(start, (rr(-.19, .19), -h, -.063))
            tube([add(start, (0., .217, -.199)), start, tail], .017, colors[0], LEAF, 4)
            for k in range(9):
                p = mix(start, tail, k*.125)
                foliage(p, add(p, (.113*(1-2*(k%2)), -.16, -.037)), .057,
                        choose(colors[:3]), LEAF, .037)
                if k==7 and j%2:
                    bob(p, .039, colors[4], LIT)
    for i in range(31):
        p = ((i-15)*.226, .822, rr(-4.833, -4.621))
        h = rr(.122, .349)*(.58 if abs(i-15)<6 else 1.)
        fern(p, h, colors[:3])
        q = add(p, (.097, h, .051))
        if i%4:
            tube([p, q], .01, colors[0], LEAF, 4)
            petals(q, rr(.042, .086), colors[4])
