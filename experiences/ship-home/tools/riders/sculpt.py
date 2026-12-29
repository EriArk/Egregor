# SPDX-License-Identifier: GPL-3.0-or-later
"""Original Frontier hand luggage. Metres, Y up, presentation side +Z.

The centre of the two grips is the pose datum. Preserve their X offsets
in Guest.GRIP so the same piece can be carried to the car and back.
"""
from math import cos, pi, sin, tau
from pathlib import Path
import sys

from bake import bake
import kit as k


GOLD, DARK, WHEAT, SEA = "ffbd58", "342338", "ffedc0", "158780"
HIDE, STITCH, SILVER = "703623", "ffd79c", "d6efed"


def triangle(a, b, c, dye, tag=k.CANVAS, up=k.Z):
    m = k.meshes[tag]
    n = k.norm(k.cross(k.sub(b, a), k.sub(c, a)))
    if k.dot(n, up) < 0:
        n = k.scale(n, -1)
    m.tri(*(m.vertex(p, n, dye, 0, 0) for p in (a, b, c)))


def nail(p, radius=.003, dye=GOLD):
    k.face(p, k.Z, radius, dye, k.ALLOY, 7, .003)


def handles(width, reach, dye=HIDE):
    for s in k.SIDES:
        x = s * reach
        k.tube([(s * width, 0, -.048), (x - s*.006, 0, -.048), (x, 0, -.042),
                (x, 0, .042), (x - s*.006, 0, .048), (s * width, 0, .048)],
               .006, GOLD, k.ALLOY, 6)
        k.cyl((x, 0, -.037), (x, 0, .037), .011, dye, k.WOOD, 8)


def leaf(start, tip, width, dye):
    # Cupped leaves with a pale central vein. The two sides catch different light.
    axis = k.sub(tip, start)
    across = k.scale(k.norm(k.cross(axis, (.03, 1, 1))), width)
    heart = k.add(k.mix(start, tip, .52), (0, .012, .006))
    for s in k.SIDES:
        lobe = k.madd(heart, across, s)
        seam = k.add(heart, (0, -.005, -.004))
        triangle(start, seam, lobe, dye, k.LEAF, (0, 1, 1))
        triangle(tip, seam, lobe, k.shade(dye, 1.14), k.LEAF, (0, 1, 1))
    k.tube([start, k.add(heart, (0, -.004, -.003)), tip],
           [.0017, .0014, .0003], "bee276", k.LEAF, 3)


def poppy(root, head, scale, dye, tilt):
    k.tube([root, k.add(k.mix(root, head, .48), (.01, 0, -.008)), head],
           .003, "5a9b46", k.LEAF, 6)
    with k.place(head, k.pitch(tilt)):
        for i in range(6):
            with k.place(k.O, k.yaw(i * tau / 6)):
                # Overlapping, scooped silk petals and a short broken rim.
                lo = (-.011*scale, .006*scale, .013*scale)
                hi = (.012*scale, .004*scale, .011*scale)
                a = (-.013*scale, .018*scale, .027*scale)
                b = (.009*scale, .017*scale, .03*scale)
                triangle(k.O, lo, hi, "af2541", k.LEAF, k.Y)
                k.panel(lo, hi, b, a, dye, k.LEAF)
                triangle(a, b, (0, .014*scale, .032*scale), "ffbd7d", k.LEAF, k.Y)
        k.ell((0, .007, 0), (.011, .008, .011), "ffce45", k.LEAF, 8, 4, .24)
        k.cyl((0, .013, 0), (0, .017, 0), .005, DARK, k.PLAIN, 7)


def botanist():
    # Slatted teal trug, two terracotta pots and a woodcut sprout on its badge.
    handles(.106, .142, "873936")
    k.box((0, -.055, 0), (.226, .018, .134), HIDE, k.WOOD, .004)
    for s in k.SIDES:
        k.box((.105*s, -.011, 0), (.014, .087, .129), "2f6560", k.WOOD, .004)
        for j in range(2):
            k.box((0, -.032+.042*j, .065*s), (.223, .036, .009),
                  ["206462", "32a183"][j], k.WOOD, .003)
        for sx in k.SIDES:
            k.box((.098*sx, -.013, .071*s), (.018, .089, .007), "eb9657", k.WOOD, .002)
        for y in (-.035, .012):
            nail((.098*s, y, .074))
        with k.place((.052*s, 0, 0)):
            k.turn(k.O, [(-.046, .031), (.03, .046), (.032, .051), (.047, .051),
                         (.05, .046), (.044, .043)], "d46739", k.POT, 12)
            k.hoop((0, .034, 0), .05, .0027, WHEAT, k.POT, 12, 4)
            k.cyl((0, .043, 0), (0, .046, 0), .043, "41252a", k.PLAIN, 12)
            for i in range(7):
                a = tau*i/7 + .57*s
                leaf((0, .043, 0), (.072*cos(a), .094 + .041*sin(i*2.8+s),
                                   .071*sin(a)), .019, ["277255", "81bd49", "3c9960"][i%3])
    poppy((-.052, .043, 0), (-.079, .165, 0), 1.18, "fb5140", 1.35)
    poppy((-.035, .043, 0), (-.021, .121, .037), .82, "ff8b26", 1.04)
    poppy((.044, .043, 0), (.058, .145, .006), 1., "ffd456", 1.15)
    leaf((.049, .049, -.02), (.015, .185, -.029), .024, "55993e")
    leaf((.047, .05, -.02), (.116, .149, -.015), .02, "65b357")
    nail((0, -.008, .07), .03)
    nail((0, -.008, .073), .024, "206462")
    for s in k.SIDES:
        with k.place((.007*s, -.005+.003*s, .076), k.roll(-.8*s)):
            k.ell(k.O, (.005, .011, .003), WHEAT, k.CANVAS, 7, 3)
    k.cyl((0, -.022, .078), (0, -.005, .078), .002, WHEAT, k.PLAIN, 5)


def spanner(p, angle, size):
    with k.place(p, k.roll(angle)):
        k.box((0, size*.44, 0), (.018, size, .012), SILVER, k.ALLOY, .004)
        k.box((0, size*.44, .006), (.008, size*.69, .002), "488399", k.ENAMEL, .001)
        with k.place(k.O, k.pitch(pi/2)):
            k.hoop(k.O, .012, .005, SILVER, k.ALLOY, 10, 5)
        with k.place((0, size, 0), k.roll(-.32)):
            k.tube([(-.021, .019, 0), (-.019, -.002, 0), (-.01, -.012, 0),
                    (.009, -.012, 0), (.019, -.002, 0), (.02, .02, 0)],
                   .0085, SILVER, k.ALLOY, 7)


def fitter():
    # Hinged red enamel chest. Open rack behind a high, leather-bound handle.
    handles(.12, .154, DARK)
    k.rounded((0, -.022, 0), (.248, .088, .141), "a73625", k.ENAMEL, .018, .009, 2)
    k.box((0, .019, 0), (.245, .012, .145), DARK, k.ENAMEL, .005)
    k.rounded((0, .045, .016), (.25, .048, .114), "fc6030", k.ENAMEL, .014, .009, 2)
    k.box((0, .027, -.059), (.225, .045, .023), "37464c", k.ENAMEL, .006)
    spanner((-.058, .03, -.052), .26, .109)
    spanner((-.037, .031, -.049), -.18, .084)
    for s in k.SIDES:
        x = .082*s
        k.box((x, .016, .074), (.035, .066, .01), DARK, k.ENAMEL, .004)
        k.box((x, .016, .081), (.026, .044, .008), GOLD, k.ALLOY, .003)
        k.cyl((x-.016, .031, .087), (x+.016, .031, .087), .005, SILVER, k.ALLOY, 7)
        nail((x, .009, .085), .004, DARK)
        k.box((.101*s, -.055, 0), (.025, .019, .148), "eaa250", k.ALLOY, .004)
        k.box((.047*s, .07, .011), (.034, .01, .025), GOLD, k.ALLOY, .003)
    k.tube([(-.047, .069, .011), (-.042, .106, .011), (-.031, .112, .011),
            (.031, .112, .011), (.042, .106, .011), (.047, .069, .011)],
           .009, DARK, k.CORD, 7)
    k.cyl((-.032, .112, .011), (.032, .112, .011), .012, HIDE, k.WOOD, 8)
    with k.place((0, -.008, .073), k.pitch(pi/2)):
        k.hoop(k.O, .023, .008, WHEAT, k.ALLOY, 16, 6)
        for i in range(8):
            with k.place(k.O, k.yaw(i*tau/8)):
                k.box((0, 0, .032), (.014, .011, .014), WHEAT, k.ALLOY, .002)
        k.cyl((0, -.006, 0), (0, .009, 0), .007, GOLD, k.ALLOY, 6)


def rose(r):
    for i in range(8):
        with k.place(k.O, k.roll(tau*i/8)):
            point = (0, r*(1. if i%2 == 0 else .61), 0)
            triangle(k.O, point, (-.19*r, .19*r, 0), "ed4d40", k.ENAMEL)
            triangle(k.O, point, (.19*r, .19*r, 0), WHEAT, k.ENAMEL)
    nail(k.O, .18*r)


def cartographer():
    # Walnut survey board, concertina sea chart and brass compass.
    handles(.126, .163, "13546a")
    k.box((0, -.039, 0), (.26, .039, .134), HIDE, k.WOOD, .009)
    for s in k.SIDES:
        k.box((.125*s, -.016, 0), (.015, .075, .132), GOLD, k.ALLOY, .004)
    k.cyl((-.125, -.032, .069), (.125, -.032, .069), .018, "17768a", k.CANVAS, 12)
    for s in k.SIDES:
        k.cyl((s*.094, -.032, .069), (s*.106, -.032, .069), .02, GOLD, k.ALLOY, 10)
        k.cyl((s*.122, -.032, .069), (s*.131, -.032, .069), .014, WHEAT, k.CANVAS, 10)
    # Ink follows the folds. Sea and high tide, three little summits,
    # a dotted way through the pass and a cross at the rendezvous.
    for j in range(3):
        h = .148
        with k.place(((j-1)*.082, -.019, .012), k.yaw(.41 if j%2 else -.41)):
            k.box((0, h*.5, 0), (.09, h, .004), ["ffebaf", "edc98f", "fff3cc"][j], k.CANVAS, .001)
            for y in (.007, h-.007):
                k.box((0, y, .002), (.087, .003, .001), "bc8140", k.CANVAS, 0)
            for s in k.SIDES:
                if j == s+1:
                    k.box((.039*s, h*.5, .002), (.003, h-.014, .001), "bc8140", k.CANVAS, 0)
            for i in range(6):
                t = i+j*6
                x = -.045+.015*i
                a = .054-.019*cos(t*.82)
                b = .054-.019*cos((t+1)*.82)
                k.panel((x, .011, .0024), (x+.015, .011, .0024), (x+.015, b, .0024),
                        (x, a, .0024), "3bb4ba", k.CANVAS, k.Z)
                k.panel((x, a-.009, .0026), (x+.015, b-.009, .0026), (x+.015, b, .0026),
                        (x, a, .0026), "1c7495", k.CANVAS, k.Z)
                if i%2 == 0:
                    k.box((x+.011, .019+.012*(i//2%2), .0029), (.013, .003, .001),
                          WHEAT, k.CANVAS, 0)
                if 4 <= t < 16:
                    k.face((x+.006, a+.012+.002*t, .003), k.Z, .0038, "b33934", k.CANVAS, 6, .001)
            if j < 2:
                for i in range(2):
                    x = -.014+i*.027
                    y = .081+.019*(1-j)
                    p = (x, y+.034-.01*i, .004+.001*i)
                    a, b = (x-.022, y, p[2]), (x+.022, y, p[2])
                    triangle(a, p, b, "3b726a")
                    triangle(k.mix(a, p, .61), p, k.mix(b, p, .61), "fffcea")
            else:
                for s in k.SIDES:
                    with k.place((.019, .068, .005), k.roll(.73*s)):
                        k.box(k.O, (.006, .029, .002), "ce3731", k.CANVAS, 0)
    nail((-.075, .012, .055), .041, HIDE)
    k.cyl((-.075, .012, .04), (-.075, .012, .078), .037, GOLD, k.ALLOY, 20)
    nail((-.075, .012, .078), .031, "113550")
    with k.place((-.075, .012, .082), k.roll(-.27)):
        rose(.029)


def baguette(at, slope, height, dye):
    with k.place(at, k.roll(slope)):
        k.turn(k.O, [(0, .022, .63), (.032, .032, .86), (height-.034, .034),
                     (height-.015, .028, 1.03), (height-.004, .018), (height, .003)],
               dye, k.PLAIN, 12, True, (1, .89))
        for i in range(3):
            with k.place((0, height-.034-.033*i, .027), k.roll(-.51)):
                k.ell(k.O, (.024, .007, .006), "b15522", k.PLAIN, 8, 3)
                k.ell((0, .002, .003), (.019, .005, .005), "ffeda9", k.PLAIN, 8, 3)


def baker():
    # A woven oval basket with lace-edged gingham falling over one side.
    handles(.101, .151, "ca7728")
    k.turn(k.O, [(-.065, .099, .66), (-.027, .118), (.026, .126)],
           "a75a27", k.WOOD, 24, True, (1, .62))
    for j in range(6):
        y = -.056+.015*j
        radius = .105 + .021*(1-((5-j)*.2)**1.45)
        def strand(i):
            t = tau*i/32
            r = radius + .002*cos(16*t+pi*j)
            return r*cos(t), y, r*.62*sin(t)
        k.tube([strand(i) for i in range(33)], .0057,
               ["ffa944", "ef9743"][j%2], k.WOOD, 5, closed=True)
    for i in range(20):
        a = i*tau/20
        k.tube([(r*cos(a), y, .62*r*sin(a)) for y, r in [(-.062,.101),(-.024,.12),(.024,.127)]],
               .0045, "c86d27", k.WOOD, 5)
    k.tube([(.127*cos(i*tau/24), .026, .079*sin(i*tau/24)) for i in range(25)],
           .009, "ffbc63", k.WOOD, 6, closed=True)
    for s in k.SIDES:
        k.box((s*.121, .005, 0), (.014, .031, .101), HIDE, k.WOOD, .004)
    baguette((.003, .02, -.027), -.34, .174, "ffb041")
    baguette((-.047, .02, -.025), .27, .142, "e78829")
    for x, z in ((.076, .01), (-.055, .027), (.016, .038)):
        k.ell((x, .042, z), (.047, .044, .034), "f99430", k.PLAIN, 11, 6, .34)
        for s in k.SIDES:
            with k.place((x+.011*s, .08, z+.011), k.pitch(.71)):
                k.ell(k.O, (.0047, .004, .019), "ffda82", k.PLAIN, 6, 3)
    def cloth(i, j):
        x = -.021 + i*.017
        z = .078-.077*x*x*47
        y = .004*cos(2.55*i)
        return [(x, .033+y, z-.043), (x, .044+y, z),
                (x, .025+y, z+.015), (x, -.033+.011*sin(i)+y, z+.013)][j]
    for i in range(6):
        for j in range(3):
            k.panel(cloth(i,j), cloth(i+1,j), cloth(i+1,j+1), cloth(i,j+1),
                    "fff4d8", k.PENNANT, k.Y if j == 0 else k.Z)
    k.tube([cloth(i, 3) for i in range(7)], .003, WHEAT, k.CANVAS, 5)


def courier():
    # Saddle leather, piped flap and buckle, envelopes under a diagonal seal,
    # blue vacuum flask in a side pocket. Both ends have their own fittings.
    handles(.109, .148, "912e20")
    k.rounded((0, -.003, 0), (.234, .126, .132), "7b3224", k.CANVAS, .024, .012, 2)
    k.box((0, .059, 0), (.204, .012, .105), DARK, k.CANVAS, .005)
    for j in range(3):
        with k.place((-.028+.017*j, .073+.016*j, .036-.028*j), k.roll(.13-.22*j)):
            k.box(k.O, (.127, .081, .008), ["ffedbb", "68bec4", "fff5dc"][j], k.CANVAS, .003)
            for s in k.SIDES:
                k.beam((.061*s, .036, .005), (0, -.004, .005), .003, .003, "ba845a", k.CANVAS, 0)
            nail((0, -.003, .006), .012, "dd4234")
    k.rounded((0, .022, .058), (.224, .066, .032), "c3532d", k.CANVAS, .015, .006, 2)
    k.tube([(-.105, .026, .072), (-.103, -.001, .072), (-.089, -.006, .074),
            (.089, -.006, .074), (.103, -.001, .072), (.105, .026, .072)],
           .0021, STITCH, k.CORD, 5)
    for s in k.SIDES:
        x = .071*s
        k.box((x, -.002, .076), (.023, .12, .009), "582131", k.CANVAS, .004)
        k.box((x, .003, .082), (.036, .031, .006), GOLD, k.ALLOY, .003)
        k.box((x, .003, .086), (.022, .018, .004), HIDE, k.CANVAS, .001)
        nail((x, -.035, .08), .004)
    # Raised letter stamp, no text or language baked into the icon.
    k.box((0, .016, .076), (.074, .048, .007), WHEAT, k.CANVAS, .003)
    for s in k.SIDES:
        k.beam((.034*s, .036, .08), (0, .008, .08), .003, .003, "a05c37", k.CANVAS, 0)
    nail((0, .009, .081), .009, "ed4839")
    with k.place((.076, .036, 0), k.roll(-.083)):
        k.turn(k.O, [(0, .025), (.012, .031), (.096, .031), (.106, .024)],
               "1d9da7", k.ENAMEL, 12)
        k.cyl((0, .102, 0), (0, .126, 0), .027, SILVER, k.ALLOY, 12)
        for h in (.032, .081, .119):
            k.hoop((0, h, 0), .031 if h < .1 else .027, .0027, GOLD, k.ALLOY, 12, 5)


def astronomer():
    # A pocket orrery. The horizon rests on two forks. Meridian, moon orbit
    # and equator have different inclinations around the blue enamel world.
    handles(.094, .135, "304070")
    k.rounded((0, -.019, 0), (.212, .069, .126), "232551", k.ENAMEL, .02, .01, 2)
    for h in (-.046, .009):
        k.box((0, h, 0), (.21, .01, .13), GOLD, k.ALLOY, .004)
    for s in k.SIDES:
        k.tube([(.074*s, .012, 0), (.088*s, .043, 0), (.093*s, .106, 0)],
               [.016, .01, .006], GOLD, k.ALLOY, 8)
        nail((.092*s, .101, .003), .01)
        for j in range(3):
            nail(((.042+.015*j)*s, -.016, .062), .003, WHEAT)
    nail((0, -.017, .063), .032, GOLD)
    nail((0, -.017, .066), .028, "3c3373")
    with k.place((0, -.017, .07)):
        rose(.026)
    with k.place((0, .102, 0)):
        with k.place(k.O, k.pitch(pi/2)):
            k.hoop(k.O, .089, .0063, GOLD, k.ALLOY, 28, 7)
            for i in range(20):
                with k.place(k.O, k.yaw(tau*i/20)):
                    k.box((0, .002, .085), (.004, .008, .019 if i%5 == 0 else .013),
                          WHEAT, k.ALLOY, 0)
        with k.place(k.O, k.roll(-.49)):
            k.cyl((0, -.09, 0), (0, .092, 0), .0035, GOLD, k.ALLOY, 8)
            k.ell(k.O, (.043, .043, .043), "3388be", k.ENAMEL, 16, 9, .46)
            for h in (-.021, 0, .021):
                k.hoop((0, h, 0), .044 if h == 0 else .038, .002, "69fff4", k.LIGHT, 16, 4)
            k.hoop(k.O, .063, .003, SILVER, k.ALLOY, 20, 5)
            k.ell((.061, 0, .014), (.011,)*3, "ff6854", k.ENAMEL, 9, 5)
            k.ell((0, .093, 0), (.01,)*3, WHEAT, k.LIGHT, 8, 4)
        with k.place(k.O, k.roll(.36)):
            with k.place(k.O, k.pitch(.22)):
                k.hoop(k.O, .084, .0035, GOLD, k.ALLOY, 24, 5)
                k.ell((-.072, -.008, .043), (.014,)*3, "ffd368", k.LIGHT, 10, 6)


if __name__ == "__main__":
    for make in (botanist, fitter, cartographer, baker, courier, astronomer):
        bake(Path(sys.argv[1]), "rider_" + make.__name__, make)
