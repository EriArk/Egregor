# SPDX-License-Identifier: GPL-3.0-or-later
"""Ten ground responses and a single, quiet set of travel clothes."""
import numpy as np

from contact import RATE, band, body, cavities, chips, clock, drift, pulse, put, unit, window


def grass(s):
    """Stems comb out under the toe, a few dry nodes fold and snap back."""
    s.pad(.22, .77)
    r = s.rng
    straw, bed = s.empty(), s.empty()
    for at, load in s.hits:
        pulse(bed, r, at, .115, load, 260, 932)
        pulse(bed, r, at+.004, .143, load*.44, 1326, 5350, .19)
        # The first few fibres bend together, the rest drag behind the heel.
        for _ in range(r.integers(7, 14)):
            u = r.uniform(0., .093)
            pulse(straw, r, at+u, r.uniform(.006, .029), load, 881, r.uniform(2350, 7430))
        chips(straw, r, at, .073, 19, 2140, .00131, 1.45*load, True)
    pulse(bed, r, s.toe+.051, .116, .25, 679, 3270, .37)
    s.add(bed, .49)
    s.add(straw, .31 if s.soft else .45)


def leaves(s):
    """Folded damp litter expels air. The edge peels free after the heel."""
    s.pad(.09, .63)
    r = s.rng
    folds, suction = s.empty(), s.empty()
    for at, load in s.hits:
        for _ in range(r.integers(6, 10)):
            lag = r.uniform(.001, .064)
            f = r.uniform(368, 1344)
            pulse(folds, r, at+lag, r.uniform(.014, .049), load, f, 2.1*f)
        chips(folds, r, at, .066, 17, 1470, .0026, 1.1*load, True)
        pulse(suction, r, at+.007, .083, load, 172, 588, .18)
        cavities(suction, r, at+.013, .084, 9, 431, 1.16*load)
    lift = s.toe + r.uniform(.066, .115)
    pulse(suction, r, lift, .074, .42, 450, 1529, .28)
    cavities(suction, r, lift+.009, .048, 7, 583, .79)
    s.add(folds, .61)
    s.add(suction, .46)


def sand(s):
    """Very fine sliding grains over a yielding, nearly dead foundation."""
    s.pad(.07, .55)
    r = s.rng
    slide, shear = s.empty(), s.empty()
    for at, load in s.hits:
        pulse(slide, r, at, .152, load, 364, 1024, .19)
        pulse(slide, r, at+.019, .156, .84*load, 819, 2120, .35)
        pulse(slide, r, at+.031, .117, .35*load, 1874, 4583, .36)
        # A wedge under the toe slips in progressively smaller avalanches.
        start = at
        for i in range(10):
            start += r.uniform(.004, .014)
            pulse(shear, r, start, r.uniform(.011, .025), load, 973, 3400.+241*i)
    pulse(slide, r, s.toe+.052, .124, .37, 424, 1856, .19)
    s.add(slide, .81)
    s.add(shear, .25)


def basalt(s):
    """Angular grit jams, breaks, and rolls down between the stones."""
    s.pad(.7, .65)
    r = s.rng
    grit, pebbles = s.empty(), s.empty()
    for at, load in s.hits:
        pulse(grit, r, at, .101, load, 391, 1679)
        chips(pebbles, r, at, .084, 18, 877, .0066, load)
        chips(grit, r, at+.012, .097, 31, 1920, .0022, load*1.54, True)
    start = s.toe + .051
    for i in range(7 if s.land else 4):
        start += r.uniform(.012, .047)
        chips(pebbles, r, start, .025, 3, r.uniform(735, 1931), .0061, .64*.84**i)
    s.add(grit, .54)
    s.add(pebbles, .59)


def water(s):
    """Heel displaces a sheet over sand. A thin crown collapses behind it."""
    s.pad(.16, .43)
    r = s.rng
    lip, wake = s.empty(), s.empty()
    for at, load in s.hits:
        pulse(lip, r, at, .121, load, 103, 375, .07)
        pulse(lip, r, at+.009, .132, .72*load, 230, 1394, .16)
        pulse(lip, r, at+.023, .155, .50*load, 916, 5231, .23)
        cavities(wake, r, at, .095, 34, 328, load)
        cavities(wake, r, at+.015, .141, 54, 931, load*.68)
    delay = s.toe + r.uniform(.032, .069)
    cavities(wake, r, delay, .29 if s.land else .141, 66 if s.land else 36, 886, .79)
    pulse(lip, r, delay, .218 if s.land else .116, .55, 491, 2010)
    s.add(lip, .65)
    s.add(wake, .72)


PLANK = [(113, .51, .048), (176, .93, .041), (284, 1., .032), (398, .60, .021),
         (539, .42, .026), (713, .33, .014), (1113, .22, .009)]
GRATE = [(132, .56, .054), (256, .8, .041), (467, .68, .047), (696, .77, .062),
         (836, .81, .045), (1220, .62, .038), (1953, .41, .027), (3169, .23, .018)]
LINER = [(89, .71, .050), (139, .97, .044), (232, .74, .034), (337, .55, .025),
         (483, .33, .020), (874, .18, .016), (1223, .15, .009)]
SLAB = [(99, .71, .025), (154, .85, .024), (222, .6, .020), (298, .99, .012),
        (464, .78, .012), (712, .47, .009), (962, .37, .007), (1429, .21, .005)]
SHEET = [(199, .57, .021), (368, .61, .023), (775, .55, .032), (1157, .58, .024),
         (1730, .40, .029), (2582, .43, .021), (3739, .24, .014)]


def strike(s, modes, weight, flex, spread=1.):
    # Structural path through the floor in parallel with the airborne tread.
    # The short edge stirs more than the low, broad compression alone.
    edge = s.empty()
    for at, load in s.hits:
        pulse(edge, s.rng, at, .022, load, 193, 2280 if s.soft else 4550, .047)
    pressure = unit(s.edge) + (.55 if s.soft else .94)*unit(edge)
    scale = s.scale * s.rng.uniform(.965, 1.037)*spread
    ring = body(pressure, modes, scale, s.rng.uniform(.79, 1.08))
    # The spring under the sole carries small bends in the deck. The
    # stiffer sheets return the faster edge of the force to the air.
    ring = band(ring, flex, 7530)
    s.add(unit(ring) + (.17 if s.soft else .29)*unit(edge), weight)


def timber(s):
    s.pad(.56, .49)
    r = s.rng
    strike(s, PLANK, .87, 181, r.uniform(.86, 1.15))
    seam = s.empty()
    pulse(seam, r, s.toe, .063, .82, 465, 2250)
    # Twisting at one fastener excites a short, irregular stick-slip sound.
    at = r.uniform(.023, .064)
    for _ in range(r.integers(6, 21)):
        pulse(seam, r, at, .005, .56, 456, 1464)
        at += r.uniform(.0012, .0068)
    s.add(seam, r.uniform(.19, .33))
    s.scatter([(.009, .14), (.0175, -.108), (.031, .088), (.055, -.058)])


def copper(s):
    s.pad(.78, .56)
    r = s.rng
    strike(s, GRATE, .83, 393)
    loose = s.empty()
    # A loose bar answers the frame. Avoid a coherent pitched tail.
    for at, load in s.hits:
        gap = r.uniform(.012, .034)
        chips(loose, r, at+gap, .021, 6, 1596, .010, load)
        chips(loose, r, at+gap*1.8, .025, 4, 1300, .0066, load*.45)
    s.add(loose, .38 if not s.soft else .22)
    s.scatter([(.0056, .112), (.012, -.14), (.026, .083), (.059, .035)])


def ship(s):
    s.pad(.35, .72)
    strike(s, LINER, .63, 108)
    r = s.rng
    rub = s.empty()
    pulse(rub, r, .008, .073, .66, 356, 1129)
    pulse(rub, r, s.toe+.013, .092, .49, 845, 2163)
    s.add(rub, .22)
    s.scatter([(.0045, .21), (.0077, -.18), (.014, .11), (.023, .103), (.032, -.069)])


def stone(s):
    s.pad(.93, .63)
    strike(s, SLAB, .79, 225)
    r = s.rng
    scrape = s.empty()
    for at, load in s.hits:
        pulse(scrape, r, at, .053, load, 517, 1302, .079)
        pulse(scrape, r, at+.016, .047, load*.52, 1640, 4039)
    pulse(scrape, r, s.toe+.039, .088, .26, 974, 2198, .19)
    s.add(scrape, .30)
    s.scatter([(.014, -.12), (.029, .091), (.049, .054), (.074, -.032)])


def glass(s):
    """Unbroken translucent sheet. Short shear at the sole, frost at the lip."""
    s.pad(.93, .72)
    strike(s, SHEET, .51, 472)
    r = s.rng
    skitter = s.empty()
    for at, load in s.hits:
        pulse(skitter, r, at, .047, load, 1125, 2820)
        chips(skitter, r, at+.002, .071, 17, 2245, .0022, load*.82, True)
    t = clock(.099)
    rate = r.uniform(375, 537)*(1.16 - .58*t/.099 + .37*drift(t, r, 43.))
    slips = np.diff(np.floor(np.cumsum(rate)/RATE), prepend=0.)
    edge = band(slips, 703, 2709)
    put(skitter, s.toe+.006, unit(edge)*window(t, .027, .067), .68)
    s.add(skitter, .47)
    s.scatter([(.0081, .14), (.022, -.08), (.047, .049)])


SURFACES = (grass, leaves, sand, basalt, water, timber, copper, ship, stone, glass)


def detail(r, i, ms):
    """Single, interruptible near layer. Only one detail can accompany a contact."""
    t = clock(ms/1000.)
    x = np.zeros_like(t)
    if i < 9:
        # Heavy herringbone cloth follows the loading of the knee. Individual
        # folds catch in clusters, then a padded buckle settles into its seat.
        heavy = i >= 6
        at = r.uniform(.019, .042)
        for swipe in range(2 if heavy else 1):
            start = at + swipe*.113
            speed = r.uniform(.086, .127)
            pulse(x, r, start, speed, .59, 156, 469, .24)
            pulse(x, r, start+.007, speed, .81, 457, 1242, .39)
            pulse(x, r, start+.023, speed, .36, 1332, 3448, .42)
            for _ in range(6):
                pulse(x, r, start+r.uniform(.016, .074), .012, .32, 1402, 5650, .33)
        if heavy or i in (2, 5):
            lock = np.zeros_like(x)
            at += .124 if heavy else .053
            pulse(lock, r, at, .018, 1., 342, 1701)
            pulse(lock, r, at+r.uniform(.017, .028), .013, .67, 486, 2240)
            spring = body(lock, [(260, .7, .012), (589, 1., .008), (987, .61, .006),
                                 (1623, .4, .004)], r.uniform(.91, 1.08))
            x += (.27 if heavy else .151) * unit(spring)
            x += .79*lock
    elif i < 12:
        pulse(x, r, .013, .088, 1., 330, 1020)
        cavities(x, r, .019, .12, 16, 653, 1.6)
        cavities(x, r, .057, .132, 9, 1191, 1.2)
    else:
        chips(x, r, .017, .157, 12, 1223, .0038, .77)
        pulse(x, r, .031, .096, .49, 724, 2053)
        chips(x, r, .009, .074, 21, 1873, .0018, .93, True)
    return x
