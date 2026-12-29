# SPDX-License-Identifier: GPL-3.0-or-later
"""Field carrier legs. Metres, +Y up, +Z outboard. All clevis pins along X."""
from math import cos, sin, tau
from pathlib import Path
import sys

from bake import bake
from kit import (ALLOY, ENAMEL, LIGHT, SIDES, WHITE, O, Y, Z, beam, box,
                 cyl, ell, face, meshes, pitch, place, tube, turn, yaw)
import winch

# Match the Wayfarer belly, with wider bands of working colour on the C6.
# Tags are finish IDs in one opaque surface. The shader only dyes the enamel.
IVORY, LINER, INK = "efdec7", "344450", "14222b"
BRIGHT, STEEL, COPPER, GOLD = "c8d1d2", "748689", "c47a43", "fbb657"
MINT = "58ffdf"
COAT, STRIPE, RUBBER, SIGHT, SIGNAL, POLISHED, BANDS = range(9, 16)


def band(low, high, radius, colour, mat=ALLOY, n=16):
    cyl((0, low, 0), (0, high, 0), radius, colour, mat, n)


def spindle(p, w, r, c, mat=ALLOY, n=10):
    x, y, z = p
    cyl((x-w, y, z), (x+w, y, z), r, c, mat, n)


def socket():
    """The receiver's ivory cheeks and twin hydraulic accumulators."""
    # The dark cone keys into the existing lift emitter, leaving its rim lit.
    turn(O, [(-.338, .259), (-.19, .327), (-.163, .328),
             (-.103, .293), (.022, .29)], LINER, ALLOY, 20)
    band(-.157, -.116, .328, COPPER)
    band(-.121, -.094, .319, MINT, LIGHT)
    turn(O, [(-1.153, .221), (-1.09, .258), (-.565, .268),
             (-.461, .286), (-.37, .286), (-.318, .303),
             (-.262, .318)], WHITE, COAT, 20)
    for y, r, h, c, mat in [(-.354, .312, .04, INK, RUBBER),
                             (-.404, .302, .054, IVORY, ENAMEL),
                             (-.47, .292, .035, GOLD, STRIPE),
                             (-1.19, .256, .036, LINER, ALLOY),
                             (-1.158, .274, .049, BRIGHT, ALLOY),
                             (-1.112, .268, .035, INK, RUBBER),
                             (-1.073, .265, .074, WHITE, BANDS)]:
        band(y, y+h, r, c, mat)
    for s in SIDES:
        # Curved copper return, black isolation hose and bolted saddle.
        tube([(s*.19, -.279, -.224), (s*.246, -.298, -.249),
              (s*.253, -.373, -.25), (s*.246, -.743, -.192),
              (s*.19, -.838, -.181)], .024, COPPER, ALLOY, 7)
        tube([(s*.161, -.3, -.252), (s*.171, -.436, -.278),
              (s*.162, -.774, -.212), (s*.101, -.873, -.22)], .018, INK, RUBBER, 6)
        with place((s*.287, -.588, 0)):
            box(O, (.157, .687, .28), IVORY, ENAMEL, .048)
            box((s*.075, .005, 0), (.033, .486, .143), LINER, ENAMEL, .015)
            box((s*.091, -.044, 0), (.008, .315, .068), WHITE, STRIPE, 0)
            for y in (-.281, .281):
                face((s*.075, y, 0), (s, 0, 0), .04, BRIGHT, ALLOY, 6, .022)
        cyl((s*.197, -.983, .17), (s*.197, -.487, .17), .068, INK, RUBBER, 10)
        cyl((s*.197, -.885, .17), (s*.197, -.554, .17), .074, COPPER, ALLOY, 10)
    box((0, -.723, .264), (.214, .468, .077), INK, ENAMEL, .026)
    for i in range(3):
        box((0, -.854+.126*i, .302), (.145, .056, .018), WHITE, SIGNAL, .006)


def sleeve():
    """First sleeve. The lower seam is the origin on all sliding stages."""
    band(.033, 1.19, .217, STEEL, POLISHED, 18)
    turn(O, [(.09, .218), (.151, .222), (.313, .222),
             (.354, .216)], IVORY, ENAMEL, 18)
    band(.237, .282, .224, WHITE, STRIPE, 18)
    band(.034, .103, .235, WHITE, COAT)
    band(.0, .039, .218, COPPER)
    band(.435, .472, .219, INK, RUBBER, 18)
    for s in SIDES:
        box((s*.207, .214, 0), (.036, .153, .128), LINER, ALLOY, .016)
        face((s*.221, .214, 0), (s, 0, 0), .036, BRIGHT, ALLOY, 6, .024)


def guide():
    band(.018, 1.19, .167, LINER, ALLOY)
    for s in SIDES:
        box((s*.155, .598, 0), (.029, 1.077, .105), BRIGHT, POLISHED, .008)
    band(.151, .192, .178, WHITE, SIGNAL)
    band(.125, .15, .178, INK, RUBBER)
    band(.017, .131, .191, IVORY, ENAMEL)
    band(-.002, .043, .186, COPPER)
    for i in range(7):
        box((0, .239+.058*i, .166), (.098 if i % 3 == 0 else .052, .018, .007),
            IVORY, ENAMEL, 0)


def gauge():
    """Physical dial. The needle and calibrated scale use UVs in the glass."""
    face((0, .119, .136), Z, .119, LINER, ENAMEL, 18, .074)
    face((0, .119, .203), Z, .105, GOLD, ALLOY, 20, .015)
    with place((0, .119, .216), pitch(tau*.25)):
        turn(O, [(0., .103), (.003, .103), (.006, .099), (.006, .094),
                 (.003, .092), (0., .092)], COPPER, ALLOY, 20, caps=False)
    m = meshes[SIGHT]
    edge = []
    for k in range(20):
        x, y = cos(k*tau/20), sin(k*tau/20)
        edge.append(m.vertex((x*.093, .119+y*.093, .22), Z, WHITE, .5+x*.5, .5+y*.5))
    for k in range(2, len(edge)):
        m.tri(edge[0], edge[k-1], edge[k])


def damper():
    """Hard-chrome final ram, metering block and upper scissors pin."""
    band(-.136, 1.19, .11, BRIGHT, POLISHED)
    turn(O, [(-.124, .112), (-.094, .135), (-.026, .141),
             (.011, .168), (.171, .168), (.217, .123)],
         WHITE, COAT, 16)
    band(-.143, -.118, .121, INK, RUBBER)
    band(-.112, -.089, .143, COPPER)
    band(.196, .231, .143, INK, RUBBER)
    band(.23, .258, .133, BRIGHT, ALLOY)
    band(.282, .316, .114, WHITE, SIGNAL)
    box((0, 0, .129), (.076, .101, .116), INK, ENAMEL, .022)
    spindle((0, 0, .155), .074, .027, BRIGHT)
    gauge()


def ankle():
    """Spherical trunnion centred at the origin. Slide through the lower seal."""
    ell(O, (.145, .143, .145), STEEL, POLISHED, 14, 7)
    band(.075, .524, .078, BRIGHT, POLISHED, 12)
    band(.104, .163, .109, COPPER, ALLOY, 12)
    for i in range(3):
        band(.169+i*.027, .19+i*.027, .089, INK, RUBBER, 12)
    box((0, .126, .111), (.126, .096, .146), IVORY, ENAMEL, .022)
    spindle((0, .126, .155), .073, .046, COPPER)


def link():
    """A pair of interleaving torque links. The next pair shares the end pin."""
    spindle(O, .112, .037, STEEL)
    for s in SIDES:
        a, b = (s*.083, 0, 0), (s*.051, .246, 0)
        beam(a, b, .026, .067, WHITE, STRIPE, .009)
        cyl((s*.069, 0, 0), (s*.097, 0, 0), .05, IVORY, ENAMEL, 10)
        cyl((s*.037, .246, 0), (s*.066, .246, 0), .047, LINER, ALLOY, 10)
        face((s*.112, 0, 0), (s, 0, 0), .023, GOLD, ALLOY, 6, .009)


def shoe():
    """The gasket contacts the visible mesh. Ball centre 272 mm above that."""
    turn(O, [(0., .367), (.009, .426), (.041, .467), (.068, .47),
             (.091, .416)], INK, RUBBER, 24)
    band(.072, .107, .453, COPPER, ALLOY, 24)
    turn(O, [(.096, .446), (.118, .455), (.149, .418),
             (.159, .331), (.18, .222)], WHITE, COAT, 24)
    turn(O, [(.162, .274), (.188, .25), (.193, .205),
             (.217, .181), (.257, .152)], IVORY, ENAMEL, 18)
    band(.236, .269, .169, LINER, RUBBER, 16)
    band(.259, .278, .166, BRIGHT, ALLOY, 16)
    for i in range(6):
        with place(O, yaw(tau*i/6)):
            box((0, .109, .409), (.148, .107, .129), IVORY, ENAMEL, .017)
            box((0, .121, .475), (.104, .043, .01), WHITE, SIGNAL, .004)
            face((0, .157, .385), Y, .032, LINER, ALLOY, 6, .017)
            face((0, .173, .385), Y, .017, GOLD, ALLOY, 6, .003)


def distant():
    """Normalised leg silhouette for the distant hull. The solver supplies height."""
    # One turned section. Reducing a stack of separate barrels at this
    # range can erase the narrow shaft and leave a suspended receiver.
    turn(O, [(0., .41, .72), (.034, .456), (.059, .17, .61),
             (.474, .181, .76), (.665, .216), (.698, .282, .84),
             (1., .292)], WHITE, COAT, 6)


if __name__ == "__main__":
    for part in (socket, sleeve, guide, damper, ankle, link, shoe, distant,
                 winch.boom, winch.head, winch.cable, winch.car, winch.ramp):
        bake(Path(sys.argv[1]), "skid_" + part.__name__, part)
