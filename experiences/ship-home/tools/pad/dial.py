# SPDX-License-Identifier: GPL-3.0-or-later
"""Quarter of a 17.6 m deck. Independent pigment, relief and lamp channels.

All measures are in metres. Reflect only the metalwork at runtime, keeping
the inscription and the two different hull footprints in ship coordinates.
"""
from math import pi

import numpy as np
from scipy.ndimage import gaussian_filter

N = 2048  # two samples along each axis, then reduce for upload
SPAN = 8.8
# Four coverage values, not RGB. Steel, brass, local lacquer and porcelain.
IRON = (.38, 0, 0, 0)
INK = (.135, 0, 0, 0)
STEEL = (.77, 0, 0, 0)
SILVER = (.51, 0, 0, .235)
GOLD = (.04, .97, 0, 0)
BRONZE = (.05, .69, 0, 0)
POTTERY = (0, 0, 0, .92)
DYE = (.03, 0, .86, 0)
BARK = (.035, .73, 0, 0)


def dial(path):
    t = (np.arange(N, dtype='f4') + .5) * (SPAN / N)
    x, z = np.meshgrid(t, t)
    r = np.hypot(x, z)
    a = np.arctan2(x, z)
    u = np.minimum(x, z)
    v = np.maximum(x, z)
    enamel = np.empty((N, N, 4), 'f4')
    height = np.zeros_like(x)
    wood = np.zeros_like(x)
    glow = np.zeros_like(x)

    def lay(test, colour, h=None, timber=0, light=0):
        enamel[test] = colour
        if h is not None:
            height[test] = h
        wood[test] = timber
        glow[test] = light

    def rim(d, width, colour, h=None, light=0):
        lay(np.abs(d) < width*.5, colour, h, light=light)

    def cut(d, width=.024, where=True):
        d = np.abs(d)
        lay((d < width*.5+.011) & where, SILVER, .002)
        lay((d < width*.5) & where, INK, -.014)

    def screw(d, radius=.033):
        lay(d <= radius+.012, INK, -.008)
        lay(d <= radius, GOLD, .003)
        lay(d <= radius*.435, IRON, -.003)

    # The central ceramic rose. Sixteen rays end in round brass pivots.
    lay(r >= 0, STEEL)
    lay(r < 2.28, IRON)
    for radius, width, colour, h in [
            (2.21, .15, INK, -.017), (2.25, .035, GOLD, .003),
            (2.14, .03, BRONZE, 0.), (2.05, .068, DYE, -.002),
            (1.86, .024, GOLD, 0.), (1.45, .028, BRONZE, -.006)]:
        rim(r-radius, width, colour, h)
    spoke = np.abs((a + pi/8) % (pi/4) - pi/8)
    across, along = r*np.sin(spoke), r*np.cos(spoke)
    short = r*np.sin(pi/8-spoke)
    lay((short < .135*(1.42-r)) & (r > .36), DYE, .002)
    spear = .239 * (1.87-along)
    lay(across < spear, GOLD, .002)
    lay((across < spear*.82) & (r > .38), BRONZE, .007)
    lay((across < .058*(1.68-r)) & (r > .38), POTTERY, .002)
    screw(np.hypot(across, along-1.975), .053)
    lay(r < .625, INK, -.012)
    rim(r-.612, .047, GOLD, .003)
    lay(r < .55, DYE, .006)
    rim(r-.47, .036, POTTERY, .009)
    lay(np.maximum(x, z)*.42+np.minimum(x, z) < .17, GOLD, .011)
    lay(r < .088, POTTERY, .012, light=.52)

    # Replaceable scuff panels encircle the rose. Each has two heat
    # expansion joints and a narrow inspection grille at its outer end.
    phase = (a*8/pi) % 1.
    bay = np.abs(phase-.5)*pi/8
    s = r*np.sin(bay)
    q = r*np.cos(bay)
    inner = (r > 2.28) & (r < 4.925)
    lay((r > 3.57) & (r < 4.925), (.644, 0, 0, 0))
    centerline = (pi/16-bay)*r
    cut(centerline, .021, inner)
    cut(r-3.57)
    screw(np.hypot(centerline-.084, np.minimum(np.abs(np.abs(r-3.57)-.082), np.abs(r-2.37))))
    screw(np.hypot(centerline-.091, r-4.80))
    lay((centerline < .059) & (r > 2.524) & (r < 3.382), BRONZE, -.002)
    hatch = np.maximum(np.maximum(s-.42, np.abs(q-4.53)-.132),
                       s+np.abs(q-4.53)-.474)
    lay(hatch < .042, SILVER, .002)
    lay(hatch < .016, INK, -.021)
    lay((hatch < -.011) & ((s+.023) % .077 < .028), STEEL, -.004)
    lay((np.abs(r-3.735) < .043) & (centerline > .22), GOLD)
    for i in range(3):
        lay((np.abs(s-.086*i) < .021) & (np.abs(q-2.662) < .106-.019*i), POTTERY)

    # Raised outer brake drum and service track. The four arrival marks
    # and their bounce light are projected at the live drive spacings.
    lay(r >= 4.925, IRON)
    for radius, width, colour, h in [
            (4.96, .066, INK, -.015), (5.033, .083, GOLD, .003),
            (5.144, .09, STEEL, .001), (5.245, .039, SILVER, 0),
            (5.815, .065, INK, -.012), (5.958, .215, DYE, .001),
            (6.117, .094, POTTERY, .002), (6.202, .061, BRONZE, -.005)]:
        rim(r-radius, width, colour, h)
    cut(centerline, .035, (r > 5.092) & (r < 6.06))
    lay((r > 5.15) & (r < 5.789) & (centerline < .18), STEEL, -.002)
    screw(np.hypot(centerline-.085, r-5.475), .036)
    lay((r > 5.245) & (r < 5.679) & (np.abs(centerline-.244) < .026), BRONZE)
    # Each of four principal axes carries an ivory alignment arrow.
    for j in [5.378, 5.602]:
        lay((np.abs(v-j-.69*u) < .049) & (u < .286), POTTERY, .002)

    # The timber is sealed in curved shoes. The brass strips retain the
    # slats, and the studs at either end sit inside the cassette.
    outside = (r > 6.24) & (r < 7.933)
    lay(outside, BARK, -.002, timber=1)
    board = (a*40/pi) % 1
    enamel[:, :, 1][outside] *= (1. + .072*np.cos(np.floor(a*40/pi)*13.173))[outside]
    groove = (.5-np.abs(board-.5))*r*(pi/40)
    cut(groove, .016, outside)
    cut(centerline, .042, outside)
    lay((centerline < .044) & outside, BRONZE, -.004)
    screw(np.hypot(groove-.062, np.abs(r-7.08)-.746), .021)
    # Two oblong access locks on the diagonal doors.
    diagonal = (r > 6.24) & (r < 7.933) & (np.abs(a-pi/4) < pi/8)
    casing = np.maximum(np.maximum(s-.875, np.abs(q-7.)-.655), s+np.abs(q-7.)-1.365)
    lay((casing < .056) & diagonal, INK, -.012)
    lay((casing < .03) & diagonal, GOLD, .003)
    lay((casing < 0) & diagonal, STEEL, .002)
    lay((casing < -.095) & diagonal, IRON, -.004)
    lay((casing < -.13) & diagonal, DYE, -.002)
    screw(np.where(diagonal, np.hypot(s-.715, np.abs(q-7.)-.495), 5.), .042)
    slot = np.maximum(np.maximum(s-.476, np.abs(q-7.)-.144),
                      s+np.abs(q-7.)-.549)
    lay((slot < .035) & diagonal, SILVER, .002)
    lay((slot < 0.) & diagonal, INK, -.014)
    lay((s < .324) & (np.abs(q-7.) < .046) & diagonal, GOLD, -.002)
    for side in [-1, 1]:
        lay((np.abs(q-7.+side*.351) < .029) & (s < .352) & diagonal, POTTERY)
    # Unmirrored hull and habitat stamps drop into these four enamel cartouches.
    panel = np.maximum(np.maximum(u-1.726, np.abs(v-6.992)-.594),
                       u+np.abs(v-6.992)-2.136)
    for distance, colour, h in [(.077, INK, -.013), (.048, GOLD, .002),
                                (0., IRON, 0.), (-.05, INK, -.002)]:
        lay(panel < distance, colour, h)
    screw(np.hypot(u-1.58, np.abs(v-6.992)-.344), .036)

    # The luminous reading edge, ruled like the drum of a sextant.
    lay(r >= 7.933, IRON)
    for radius, width, colour, h in [
            (7.955, .057, INK, -.012), (8.024, .081, GOLD, 0),
            (8.118, .094, DYE, -.003), (8.264, .155, STEEL, -.002),
            (8.409, .059, INK, -.014), (8.594, .276, DYE, -.003),
            (8.755, .076, BRONZE, -.004)]:
        rim(r-radius, width, colour, h)
    division = np.abs((phase*16+.5) % 1. - .5)
    sub = np.abs((phase*4+.5) % 1. - .5)
    lay((r > 8.209) & (r < 8.331) & (division < .078), INK, -.008)
    lay((r > 8.135) & (r < 8.335) & (sub < .047), POTTERY, .002)
    cut(centerline, .036, r > 8.067)
    screw(np.hypot(centerline-.097, r-8.59), .041)
    lay((np.abs(r-8.59) < .044) & (centerline > .233), INK, -.008)
    lit = (np.abs(r-8.59) < .024) & (centerline > .287) & (s > .56)
    lay(lit, (.15, 0, 0, .63), -.005, light=.96)
    lay((np.abs(r-8.59) < .153) & (s < .53), IRON, -.014)
    for i in range(3):
        lay((np.abs(s-.148*i)<.04) & (np.abs(r-8.587) < .119), BRONZE)

    # Bake the millimetre steps into slope and cavity, preserving a flush
    # walking surface at y = 0. Avoid baking the sky or angle of the sun.
    dz, dx = np.gradient(gaussian_filter(height, 1.75), SPAN / N)
    occlusion = np.clip(gaussian_filter(height, 7.2)-height, 0., .018)
    enamel *= (1.-occlusion*33.)[:, :, None]
    relief = np.stack((.5-.53*dx, .5-.53*dz, wood, glow), axis=2)
    for name, array in [('ink', enamel), ('relief', relief)]:
        filtered = array.reshape(N//2, 2, N//2, 2, 4).mean(axis=(1, 3))
        np.clip(filtered*255+.5, 0, 255).astype("u1").tofile(path/(name+'.raw'))
