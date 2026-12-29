# SPDX-License-Identifier: GPL-3.0-or-later
"""Outboard trail lift for both hulls. +Z is the way down to the first step."""
from kit import (ALLOY, ENAMEL, LIGHT, SIDES, WHITE, Z, beam, box,
                 cyl, face, hoop, panel, rounded, tube)

COAT, STRIPE, RUBBER, SIGHT, SIGNAL, POLISHED, BANDS, TREAD = range(9, 17)
IVORY, LINER, INK = "efdec7", "344450", "14222b"
BRIGHT, STEEL, COPPER, GOLD = "bdc6cb", "748689", "bf7346", "ffb742"
MINT = "58ffdf"


def boom():
    """From an emitter saddle to the centre of the four-fall hoist."""
    box((0, 0, .493), (.244, .171, .957), LINER, ALLOY, .028)
    for s in SIDES:
        box((s*.121, .005, .399), (.054, .184, .515), IVORY, ENAMEL, .016)
        box((s*.147, .021, .466), (.012, .089, .29), WHITE, BANDS, 0)
        for z in (.216, .636):
            face((s*.147, 0, z), (s, 0, 0), .038, BRIGHT, ALLOY, 6, .014)
        beam((s*.077, -.297, .091), (s*.077, -.032, .484), .068, .085, WHITE, COAT)
        cyl((s*.137, -.026, .564), (s*.137, -.026, .973), .028, COPPER, ALLOY, 7)


def head():
    """Four cable returns, with a recessed downlight between the drums."""
    rounded((0, 0, 0), (.588, .257, .419), WHITE, COAT, .092, .029, 2)
    cyl((0, -.129, 0), (0, -.171, 0), .183, INK, RUBBER)
    cyl((0, -.169, 0), (0, -.178, 0), .145, "ffdda4", LIGHT, 16)
    for s in SIDES:
        for t in SIDES:
            beam((s*.119, -.006, t*.091), (s*.584, -.006, t*.367),
                 .124, .131, LINER, ALLOY, .016)
            box((s*.561, -.015, t*.35), (.18, .169, .224), IVORY, ENAMEL, .022)
            face((s*.649, -.016, t*.35), (s, 0, 0), .064, COPPER, ALLOY, 10, .024)
            face((s*.67, -.016, t*.35), (s, 0, 0), .036, INK, ENAMEL, 6, .011)
        box((s*.55, -.03, 0), (.098, .112, .589), WHITE, COAT, .01)
        box((s*.598, -.023, 0), (.015, .043, .347), WHITE, SIGNAL, 0)
    box((0, -.007, .206), (.376, .122, .037), WHITE, BANDS, .012)


def cable():
    cyl((0, 0, 0), (0, 1, 0), .015, STEEL, POLISHED, 6)


def car():
    """Lift deck at y=0. Raised rails, short boarding gate and rear call sign."""
    rounded((0, -.085, 0), (1.244, .127, 1.021), LINER, ALLOY, .119, .024, 3)
    rounded((0, -.047, 0), (1.284, .067, 1.03), WHITE, COAT, .117, .016, 3)
    rounded((0, -.017, 0), (1.193, .034, .995), INK, TREAD, .094, .012, 2)
    hoop((0, .002, 0), .362, .009, GOLD, ALLOY, 28, 5)
    hoop((0, .002, 0), .317, .006, IVORY, ENAMEL, 28, 5)
    for s in SIDES:
        beam((s*.182, .003, .118), (0, .003, -.039), .037, .009, IVORY, ENAMEL, 0)
        beam((s*.182, .003, -.008), (0, .003, -.165), .037, .009, MINT, LIGHT, 0)
        box((s*.47, .003, 0), (.036, .006, .777), GOLD, ENAMEL, 0)
        for t in SIDES:
            x, z = .561*s, .35*t
            cyl((x, -.035, z), (x, .671, z), .032, BRIGHT, POLISHED, 8)
            cyl((x, .012, z), (x, .131, z), .054, WHITE, COAT, 10)
            cyl((x, .121, z), (x, .167, z), .051, COPPER, ALLOY, 10)
            cyl((x, .58, z), (x, .68, z), .055, LINER, ALLOY, 10)
            cyl((x, .662, z), (x, .73, z), .042, GOLD, ALLOY, 10)
            cyl((x, .635, z), (x, .66, z), .058, WHITE, SIGNAL, 10)
        # A guard the Chubrik can see over, with enamel pressed over its edge.
        box((s*.565, .287, 0), (.069, .294, .672), WHITE, COAT, .026)
        box((s*.6, .244, 0), (.018, .067, .539), IVORY, ENAMEL, .008)
        box((s*.611, .251, 0), (.012, .028, .401), WHITE, SIGNAL, .004)
        tube([(s*.561, .639, -.35), (s*.561, .639, .35)], .034, COPPER, ALLOY, 8)
        cyl((s*.561, .639, -.17), (s*.561, .639, .17), .042, INK, RUBBER, 9)
        box((s*.536, -.029, .479), (.136, .094, .086), GOLD, ALLOY, .012)
        face((s*.47, -.028, .503), (s, 0, 0), .038, STEEL, ALLOY, 8, .144)
    box((0, .316, -.414), (1.131, .404, .106), IVORY, ENAMEL, .032)
    box((0, .281, -.36), (1.028, .208, .022), WHITE, COAT, .01)
    for i in range(5):
        box(((i-2)*.163, .281, -.345), (.037, .14-.036*abs(i-2), .012), WHITE, SIGNAL, 0)
    tube([(-.561, .636, -.349), (-.472, .656, -.421),
          (.472, .656, -.421), (.561, .636, -.349)], .031, COPPER, ALLOY, 8)
    box((0, .649, -.414), (.477, .136, .128), INK, RUBBER, .026)
    box((0, .649, -.349), (.414, .065, .016), WHITE, SIGNAL, .006)


def ramp():
    """One metre in local Z, extended by the hinge solver. A thin ground lip."""
    # All prominent treads are below 8 mm. Keep both ends free of a vertical step.
    # The walk plane is 28 mm above the drawn terrain. Carry the tapered
    # nose through that gap, including with the steepest permitted pitch.
    h, w, lip = .071, .49, .045
    panel((-w, 0, 0), (w, 0, 0), (w, 0, 1), (-w, 0, 1), LINER, TREAD)
    panel((-w, -h, 0), (w, -h, 0), (w, -lip, 1), (-w, -lip, 1),
          INK, ALLOY, (0, -1, 0))
    panel((-w, 0, 1), (w, 0, 1), (w, -lip, 1), (-w, -lip, 1), COPPER, ALLOY, Z)
    panel((-w, 0, 0), (w, 0, 0), (w, -h, 0), (-w, -h, 0), INK, RUBBER, (0, 0, -1))
    for s in SIDES:
        x = s*w
        panel((x, -h, 0), (x, 0, 0), (x, 0, 1), (x, -lip, 1),
              COPPER, ALLOY, (s, 0, 0))
        box((s*.45, -.0005, .489), (.08, .014, .979), WHITE, BANDS, 0)
        box((s*.389, -.0005, .498), (.016, .012, .914), MINT, LIGHT, 0)
        box((s*.196, -.044, .198), (.091, .077, .384), WHITE, COAT, .011)
    for i in range(9):
        z = .055+.106*i
        for s in SIDES:
            # The ridges lean up the ramp, towards the return point.
            beam((s*.358, .001, z+.042), (0, .001, z), .035, .009,
                 IVORY if i in (0, 8) else STEEL, ALLOY, 0)
