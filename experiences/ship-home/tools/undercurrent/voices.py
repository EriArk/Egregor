# SPDX-License-Identifier: GPL-3.0-or-later
"""The roof, mineral shelf, pool and wet path of an Egregore aquifer."""
import numpy as np

from water import RATE, SPACES, TAU, add, band, beads, brush, bubble, clock, noise, rng_for, rock, scatter, smooth, swell

# Duration, lower throat, foam, spray, cavity pitch, bubbles per second.
FALLS = {
    "orchard": (12.53, 168, 1090, 4140, 883, 41),
    "autumn": (13.19, 181, 1430, 4950, 1197, 32),
    "steppe": (14.37, 137, 1820, 5720, 1376, 25),
    "ember": (12.91, 107, 972, 6440, 649, 47),
    "reed": (13.73, 193, 1360, 3860, 957, 42),
    "fen": (14.83, 96, 778, 3450, 554, 52),
    "prism": (15.41, 211, 1770, 6970, 1451, 36),
}


def air(space):
    """Diffuse stereo only. Keep direction-finding frequencies with the falls."""
    rng = rng_for("air/" + space)
    n = round(SPACES[space][0]*RATE)
    load = .59 + .41*swell(rng, n, 2.17)
    mid = .41*noise(rng, n, 62, 276)*load
    mid += .17*noise(rng, n, 238, 1200) * (.21+.73*swell(rng, n, .83))
    # Tall fractures carry two close bands. A lagoon has a short wash at
    # the edge of the pool. A vault breathes through a saddle in the rock.
    modes = {"lagoon": (127, 260, 481), "rift": (134, 151, 326), "vault": (89, 213, 369)}
    for pitch, gain in zip(modes[space], (.19, .112, .074)):
        mid += noise(rng, n, pitch*.941, pitch*1.063) * gain * swell(rng, n, 2.06)
    if space == "lagoon":
        mid += .097*noise(rng, n, 670, 2420) * swell(rng, n, .46)
    elif space == "rift":
        mid += .091*noise(rng, n, 364, 573) * swell(rng, n, 1.25)
    else:
        mid += .151*noise(rng, n, 78, 156) * swell(rng, n, 1.14)
    side = .156*noise(rng, n, 286, 1070) * load + .064*noise(rng, n, 850, 3570)
    for j in range(12):
        t = rng.uniform(0, n/RATE)
        beads(side, rng, t, .142, 5, .142, 733)
        brush(mid, rng, t, rng.uniform(.27, 1.13), .054, 330, 1480)
    mid = scatter(mid, space, .25, True)
    side = scatter(side, space, .41, True, 1)
    upper = band(mid, 189, 6900, True)
    side -= upper * (mid @ side)/(mid @ upper)
    return np.stack((mid+side, mid-side), axis=1)


def cascade(biome):
    """Drapes of fine water with folds in the sheet and ecology at its foot."""
    rng = rng_for("water/" + biome)
    length, low, foam, top, pitch, density = FALLS[biome]
    n = round(length*RATE)
    pull = .37+.46*swell(rng, n, 1.24)+.24*swell(rng, n, .28)
    spray = pull * (.46+.33*swell(rng, n, .46)+.37*swell(rng, n, .045))
    x = noise(rng, n, low*.54, low*2.6) * (.093+.146*pull)
    x += noise(rng, n, 236, 837) * .238*pull
    x += noise(rng, n, 625, foam*1.35) * .269*spray
    x += noise(rng, n, foam*1.13, top) * .175*spray**1.35
    x += noise(rng, n, top*.83, 9870) * .076*spray
    beads(x, rng, 0., length, round(length*density), .49, pitch)
    beads(x, rng, 0., length, round(length*density*.6), .237, pitch*2.18, .58)
    for i in range(13):
        at = rng.uniform(0., length)
        bends = rng.uniform(.103, .524)
        # Intersecting runnels, with the thinner finger arriving behind.
        brush(x, rng, at, bends, .156, 295, 1330, .08)
        brush(x, rng, at+.063, bends*.69, .094, 1260, 5530)
        beads(x, rng, at, bends*.4, 7, .49, pitch*.8)
        if biome == "orchard":
            # A broad leaf briefly catches a rivulet, then tips into the pool.
            rock(x, rng, at+.1, rng.uniform(337, 391), .23, .046)
            beads(x, rng, at+.27, .062, 4, .81, 824)
        elif biome == "autumn":
            brush(x, rng, at+.12, .29, .147, 2110, 5930, .44, 6)
            rock(x, rng, at+.22, 991, .23, .033, .65)
        elif biome == "steppe":
            for j in range(5):
                rock(x, rng, at+.049*j, rng.uniform(642, 1410), .17, .016, .78)
            brush(x, rng, at, .164, .13, 720, 3610, .12, 14)
        elif biome == "ember":
            brush(x, rng, at, 1.04, .127, 3030, 8850, .1, 3)
            beads(x, rng, at+.1, .394, 16, .69, 416)
        elif biome == "reed":
            for j, f in enumerate((370, 263, 335)):
                rock(x, rng, at+.133*j, f*rng.uniform(.92, 1.11), .177, .063, .6)
        elif biome == "fen":
            beads(x, rng, at, .178, 12, .66, 322, 1.35)
            bubble(x, rng, at+.193, rng.uniform(215, 395), .9, 1.75)
        elif biome == "prism":
            rock(x, rng, at, rng.uniform(874, 1091), .105, .18, .53)
            beads(x, rng, at+.094, .14, 9, .61, 1548)
    return x


def accent(space, drape):
    """One droplet breaking into smaller beads, or a short run down the wall."""
    rng = rng_for(("sheet/" if drape else "drop/")+space)
    x = np.zeros(round(2.67*RATE))
    base = {"lagoon": 526., "rift": 874., "vault": 695.}[space]
    if drape:
        brush(x, rng, .026, 1.04, .064, 566, 3170, .09)
        brush(x, rng, .145, .69, .053, 1872, 6070, .28, 9)
        beads(x, rng, .04, .713, 61, .198, base*1.44)
        bubble(x, rng, .811, base*.82, .71, 1.48)
        beads(x, rng, .831, .24, 8, .278, base*1.24)
    else:
        for start, scale, amount in [(.014, 1., .93), (.069, 1.56, .38), (.648, .77, .62)]:
            brush(x, rng, start, .045, .12*amount, 1140, 7130, .063)
            bubble(x, rng, start+.003, base*scale, amount, 1.48)
            beads(x, rng, start+.045, .085, 6, .29*amount, base*1.51)
            rock(x, rng, start+.009, base*.432, .083*amount, .192, .38)
    return scatter(x, space, .64 if drape else .76)


# The fifth of the stone answers the pool's fourth. The host may transpose
# both gestures together to an open fifth of the current Paper Suns chord.
ROOT = 440.*2**(-16./12)  # F3


def sing(space, water):
    rng = rng_for(("spring/" if water else "vein/") + space)
    x = np.zeros(round(3.89*RATE))
    if water:
        # Finger through the surface. A crest splits into two ridges.
        brush(x, rng, .013, .39, .073, 173, 892, .14)
        brush(x, rng, .058, .428, .042, 784, 4110, .21, 6)
        beads(x, rng, .03, .37, 73, .169, 578)
        beads(x, rng, .33, .423, 32, .103, 1256)
        bubble(x, rng, .036, ROOT*2.73, .41, 1.83)
        bubble(x, rng, .441, ROOT*1.58, .31, 2.1)
        # The bowed water answers downwards, a little under pitch as
        # each ridge forms. The next wave inherits the previous note.
        for at, ratio, amp, hold in [(.117, 2., .32, .615), (.411, 1.5, .285, .83),
                                     (.984, 1., .299, .92), (1.15, 2., .142, .82)]:
            t = clock(hold+1.39)
            envelope = smooth(t/.144) * np.exp(-1.21*t/hold) * smooth((t[-1]-t)/.71)
            phase = TAU*ROOT*ratio*t + .97*np.exp(-t*15) + .11*np.sin(TAU*4.91*t)
            y = np.sin(phase) + .334*np.sin(2.004*phase+.21) + .139*np.sin(2.997*phase-.4)
            y += .076*noise(rng, len(t), 237, 2000)
            add(x, at, amp*envelope*y)
        beads(x, rng, 1.11, .19, 7, .098, 1071)
    else:
        # One fingertip across a fan of soft-edged crystals. Irregular
        # travel between the blades, then a gentler return with the nail.
        brush(x, rng, .011, .301, .052, 380, 2170, .42, 5)
        brush(x, rng, .143, .46, .027, 1750, 5240, .19)
        for at, ratio, gain, life in [(.034, 1., .416, .39), (.107, 1.5, .324, .372),
                                       (.186, 2., .374, .445), (.302, 3., .212, .37),
                                       (.832, 2., .22, .518), (1.017, 1.5, .147, .473)]:
            brush(x, rng, at-.005, .044, gain*.124, 702, 3510, .1)
            rock(x, rng, at, ROOT*ratio, gain, life, .86)
        rock(x, rng, .056, ROOT*.5, .141, .44, .4)
    return scatter(x, space, {"lagoon": .335, "rift": .421, "vault": .51}[space])


def afterglow():
    # The return that escapes at a completed entrance. Only the common
    # rock response and low water survive the bend to the surface.
    x = np.zeros(round(5.26*RATE))
    for at, water, strength in ((.04, False, 1.), (.793, True, .74)):
        y = sing("vault", water)
        add(x, at, strength * scatter(y, "lagoon", .86))
    return band(scatter(x, "vault", .83), 111, 1640)


def foot(index):
    """Wet slate. Off-centre heel, pressure, trapped air, then the lifted toe."""
    rng = rng_for("sole/" + str(index))
    land = index == 3
    x = np.zeros(round((.714 if land else .48)*RATE))
    rate = (.049, .063, .072, .081)[index]
    weight = (148., 164., 128., 98.)[index]
    for at, amount in [(.009, 1.), (rate, .74)]:
        brush(x, rng, at, .127, amount*.352, 72, 288, .086)
        brush(x, rng, at+.007, .082, amount*.181, 376, 1131, .17)
        rock(x, rng, at, weight, amount*.43, .034, .51)
        beads(x, rng, at+.006, .068, 12 if land else 8, .106, 770)
    for i in range(11 if land else 6):
        rock(x, rng, rng.uniform(.014, .177), rng.uniform(549, 1677), .052, .012, .62)
    brush(x, rng, .073, .136, .038, 1245, 4760, .17, 16)
    if land:
        beads(x, rng, .054, .215, 31, .165, 937)
        brush(x, rng, .083, .226, .152, 250, 1510, .11)
        rock(x, rng, .038, 92., .51, .077, .46)
    else:
        bubble(x, rng, .125, rng.uniform(366, 716), .083, .74)
    return scatter(x, "lagoon", .28)
