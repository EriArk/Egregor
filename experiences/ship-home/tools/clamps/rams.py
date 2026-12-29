# SPDX-License-Identifier: GPL-3.0-or-later
"""One telescoping unit. In this file +Y is the pad's outward normal.
Its datum is the plane of the ferry's .37 m radius landing boss.
"""
from shop import *

PIN, JOURNAL, PITCH = 1.14, 2.53, .741
INNER, OUTER = .417, .511


def telltale(bank):
    """The watcher looks along a ram axis. Repeat the remote shape on its
    end cap, with a second ring showing physical load on the sleeve."""
    with level(CORE):
        trim((0, .006, 0), .359, .012, INK, IRON, 16, True)
        hoop_band(.015, .36, .043, .009, GILT, ALLOY)
        with signal(PRESSURE + bank):
            hoop_band(.016, .285, .058, .006, EGG, LIGHT)
        with signal(PORT + bank):
            if bank == 0:
                trim((0, .019, 0), .152, .02, LIGHTS[bank], LIGHT, 12, True)
            elif bank == 1:
                with place((0, .019, 0), yaw(.25*pi)):
                    bar(O, (.248, .02, .248), LIGHTS[bank], LIGHT)
            else:
                for s in SIDES:
                    bar((0, .019, s*.086), (.253, .02, .099), LIGHTS[bank], LIGHT)
    with level(MIDDLE):
        for j in range(8):
            with place(B=yaw(j*pi*.25)):
                bar((0, .025, .317), (.029, .009, .075), COPPER)


def barrel(family, bank):
    """An open cylinder and two stub trunnions. Keep the internal bore
    free for the upper end of the sleeve, even at full retraction."""
    accent, shade_, lamp = FAMILY[family]
    n = 12 if family != "prism" else 8
    with level(CORE):
        # A .263 m bore radius leaves .243 m between the flats and
        # the axis even on Prism's octagons. The moving flutes reach
        # .234 m. The pin stops at 1.961 and the end stops at 2.840.
        ring(.29, [(-.027, 1.972), (.039, 1.972), (.057, 2.028), (.041, 2.202),
                   (.021, 2.241), (.021, 2.77), (-.027, 2.812)], PAINT, HULL, n)
        hoop_band(2.81, .364, .101, .036, INK, IRON, n)
        if bank == 1:
            trim((0, 2.852, 0), .359, .012, INK, IRON, n, True)
        hoop_band(2.034, .371, .108, .046, GILT, ALLOY, n)
        for s in SIDES:
            cyl((s*.275, JOURNAL, 0), (s*.565, JOURNAL, 0), .078, BRONZE, ALLOY, 8)
            bar((s*.321, JOURNAL, 0), (.098, .254, .27), DARK)
        trim((0, 2.369, 0), .319, .123, accent, ENAMEL, n)
        trim((0, 2.757, 0), .342, .048, EGG, ENAMEL, n)
    with level(MIDDLE):
        for y in (2.087, 2.186, 2.286, 2.679):
            trim((0, y, 0), .353, .034, COPPER, ALLOY, n)
        for s in SIDES:
            for i in range(3):
                with place(B=yaw(i*.424-.424 + (0 if s > 0 else pi))):
                    bar((0, 2.462, .32), (.048, .57, .048), shade_, ENAMEL)
        lugs(1.988, .31, .31, 8, .025, (0, -1, 0))
    with level(NEAR):
        for j in range(5):
            with place(B=yaw((j-2)*.21)):
                with place((0, 2.113, -.35), roll(-.54)):
                    bar(O, (.039, .108, .016), EGG, ENAMEL)
        for s in SIDES:
            screw((s*.564, JOURNAL, 0), (s, 0, 0), .054)
    if bank != 1:
        with place((0, 2.846, 0)):
            telltale(bank)


def shoe(family):
    """The front .326 m radius elastomer puck is the ONLY contact.
    The polished rod telescopes inside the translating sleeve."""
    accent, dark, lamp = FAMILY[family]
    n = {"prism": 8, "cinder": 12, "sounding": 16}[family]
    with level(CORE):
        # Recessed drainage grooves leave the central disc and the two
        # bearing rings in the same plane.
        turn(O, [(0, .124), (.008, .135), (.008, .151), (0, .163), (0, .245),
                 (.008, .255), (.008, .268), (0, .28), (0, .326), (.037, .326),
                 (.074, .281), (.103, .302)], SOOT, RUBBER, 20)
        turn(O, [(.083, .303), (.102, .36), (.151, .362),
                 (.213, .30), (.259, .247)], PAINT, HULL, n)
        trim((0, .772, 0), .135, 1.072, "d6e7f9", ALLOY, 12, True)
        with signal(BOOT):
            trim((0, .141, 0), .368, .063, lamp, LIGHT, n)
        trim((0, .239, 0), .293, .057, GILT, ALLOY, n)
        trim((0, .255, 0), .196, .063, INK, RUBBER, 10, True)
    with level(MIDDLE):
        trim((0, .052, 0), .325, .013, dark, ENAMEL, 18)
        trim((0, .106, 0), .372, .016, COPPER, ALLOY, n)
        for y, r in [(.32, .146), (.354, .148), (1.168, .141)]:
            trim((0, y, 0), r, .022, BRONZE, ALLOY, 12)
        for j in range(n):
            with place(B=yaw(tau*j/n)):
                stay((0, .11, .368), (0, .25, .284), .027, GILT, ALLOY)
                if family == "prism":
                    jewel((0, .19, .396), .046, .16, accent, 4, GLASS)
                elif family == "sounding" and j%2:
                    ell((0, .206, .346), (.052, .065, .052), accent, ENAMEL, 6, 4)
                elif family == "cinder":
                    with place((0, .196, .357), pitch(-.65)):
                        bar(O, (.104, .112, .061), BRONZE, ALLOY)
    with level(NEAR):
        lugs(.249, .269, .269, n, .019)
        for s in SIDES:
            for i in range(8):
                bar((s*.134, .452+i*.062, 0), (.009, .008, .055 if i%3 else .097), DARK)


def sleeve():
    # .75 m of follower travel and another .08 m of take-up. At rest
    # its lip is clear of the expanded shoe. At full pressure its top
    # still overlaps the inside of the housing by 38 mm.
    with level(CORE):
        ring(.196, [(-.042, 1.062), (.065, 1.062), (.086, 1.083), (.086, 1.16),
                    (.026, 1.204), (.026, 2.09), (-.042, 2.09)], METAL, ALLOY, 12)
        hoop_band(1.089, .296, .135, .034, BRONZE, ALLOY, 14)
        for s in SIDES:
            cyl((s*.21, PIN, 0), (s*.469, PIN, 0), .071, GILT, ALLOY, 9)
        with signal(LATCH):
            trim((0, 1.254, 0), .23, .076, EGG, LIGHT)
        trim((0, 1.159, 0), .285, .048, DARK, ENAMEL)
    with level(MIDDLE):
        for y in [1.214, 1.301, 1.831]:
            trim((0, y, 0), .229, .022, BRONZE, ALLOY)
        for i in range(6):
            with place(B=yaw(i*tau/6)):
                bar((0, 1.564, .221), (.048, .481, .013), DARK)
                bar((0, 1.594, .23), (.02, .321, .006), GILT, ALLOY)
    with level(NEAR):
        lugs(1.055, .241, .241, 10, .014, (0, -1, 0))
        for i in range(5):
            trim((0, 1.37+i*.063, 0), .225, .008, DARK, RUBBER)


def arms(outside):
    # These two cheek plates turn together as a single rigid fork. The
    # outer cheeks straddle the inner fork at the common floating axle.
    reach = OUTER if outside else INNER
    with level(CORE):
        for s in SIDES:
            x = s*reach
            blade([(x, .0, 0, .036, .084), (x, .18, -.021, .035, .072),
                   (x, .477, -.012, .034, .047), (x, PITCH, .0, .035, .073)],
                  PAINT if outside else COPPER, HULL if outside else ALLOY)
            for y in (.0, PITCH):
                cyl((x-.044, y, 0), (x+.044, y, 0), .097, DARK, IRON, 9)
            if not outside:
                cyl((s*.353, PITCH, 0), (s*.57, PITCH, 0), .067, GILT, ALLOY, 8)
            else:
                with signal(BOOT):
                    cyl((x+s*.041, PITCH, 0), (x+s*.064, PITCH, 0), .051, EGG, LIGHT, 9)
    with level(MIDDLE):
        for s in SIDES:
            x = s*reach
            for sign in SIDES:
                stay((x, .12, sign*.069), (x, .568, sign*.038), .026, GILT, ALLOY, .044)
            if outside:
                with signal(BOOT):
                    bar((x+s*.038, .31, -.014), (.013, .34, .043), EGG, LIGHT)
            else:
                bar((x+s*.037, .345, -.014), (.017, .36, .053), DARK)
    with level(NEAR):
        for s in SIDES:
            x = s*reach
            for i in range(4):
                screw((x+s*.034, .122+i*.13, .024), (s, 0, 0), .014)
            screw((x+s*.045, 0, 0), (s, 0, 0), .048)
            if outside:
                for y in [.114, .505, .577]:
                    with place((x, y, .041), pitch(.23)):
                        bar(O, (.078, .028, .036), EGG, ENAMEL)
