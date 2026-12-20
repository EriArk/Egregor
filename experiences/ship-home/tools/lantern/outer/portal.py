# SPDX-License-Identifier: GPL-3.0-or-later
"""Deep pressure collar, glazed gardens and watch rooms on the landing level."""
from math import cos, pi, sin, tau

from foundry import (
    ALLOY, ENAMEL, FLOOR, GLASS, LIGHT, LIT, WOOD, O, Y, box, cyl,
    hoop, pitch, place, rounded, tube, turn, yaw,
)
from west.fittings import foliage, star
from .sections import (
    BRASS, BURNISHED, COPPER, CREAM, DARK, EDGE, GUN, HONEY, IRON,
    LEAD, PETROL, RUBBER, SHELL, SIDES, arch, bolt, face, loft,
)

FRONT = (0, 0, -1)


def _spark():
    with place((0, 2.945, 8.05), pitch(-pi/2)):
        turn(O, [(-.218, .615), (-.137, .722), (-.086, .751), (.021, .756),
                 (.062, .732), (.094, .685)], COPPER, ALLOY, 48)
        turn(O, [(.086, .69), (.126, .649), (.14, .578)], DARK, ENAMEL, 48)
        hoop((0, .124, 0), .633, .044, BRASS, ALLOY, 48)
        hoop((0, .152, 0), .576, .029, CREAM, LIGHT, 48)
        for i in range(12):
            a = tau*i/12
            bolt((.702*cos(a), .078, .702*sin(a)), Y, .023, BRASS)
    with place((0, 2.945, 7.905), yaw(pi)):
        star(O, .533)


def _collar():
    # x = ±.98, y = 1.92 remains clear. A widening reveal leaves the
    # original sliding leaves in the wall pocket at z = 9.35.
    cx, spring = .775, 1.701
    arch(cx, spring, [(9.186, .455, .77), (9.048, .458), (8.968, .478),
                      (8.956, .494), (8.94, .58), (9.19, .589)], DARK)
    arch(cx, spring, [(9.126, .457), (9.09, .45), (9.062, .45), (9.051, .461)], BRASS, ALLOY)
    arch(cx, spring, [(8.978, .467), (8.931, .497), (8.926, .524), (8.94, .546)], COPPER, ALLOY)
    arch(cx, spring, [(8.95, .531, .72), (8.86, .582), (8.562, .673),
                      (8.46, .695), (8.409, .762)], SHELL)
    arch(cx, spring, [(8.8, .592), (8.745, .596), (8.731, .62)], BRASS, ALLOY)
    arch(cx, spring, [(8.482, .681), (8.43, .681), (8.36, .723),
                      (8.35, .758), (8.383, .813)], BURNISHED, ALLOY)
    arch(cx, spring, [(8.42, .765), (8.367, .828), (8.35, .906),
                      (8.35, 1.135), (8.38, 1.22), (8.79, 1.32)], "554840", ALLOY)
    arch(cx, spring, [(8.357, .807), (8.33, .823), (8.33, .852), (8.37, .86)], BRASS, ALLOY)
    arch(cx, spring, [(8.37, 1.053), (8.24, 1.067), (8.179, 1.096),
                      (8.164, 1.13), (8.168, 1.215), (8.343, 1.28)], COPPER, ALLOY)
    arch(cx, spring, [(8.32, 1.174, .72), (8.199, 1.188), (8.105, 1.232),
                      (8.052, 1.312), (8.033, 1.414), (8.056, 1.557),
                      (8.134, 1.639), (8.225, 1.681), (8.35, 1.709),
                      (9.845, 1.703, .89)], PETROL, n=14)
    arch(cx, spring, [(8.162, 1.659), (8.175, 1.681), (8.215, 1.694),
                      (8.276, 1.701)], EDGE, ALLOY)
    arch(cx, spring, [(8.711, 1.69), (8.738, 1.729), (8.787, 1.73),
                      (8.808, 1.697)], BURNISHED, ALLOY)
    # Close the back of each overhanging shoulder down to the vestibule roof.
    arch(cx, spring, [(9.65, 1.64), (9.66, .544), (9.11, .54)], DARK)
    for s in SIDES:
        for z, r, y in ((8.034, 1.424, .742), (8.034, 1.424, 1.411),
                        (8.35, .939, .982), (8.35, .939, 1.654)):
            bolt((s*(cx+r), y, z), FRONT, .036, BRASS)
        for i in range(5):
            a = (i+.5)*pi/10
            bolt((s*(cx+1.407*cos(a)), spring+1.407*sin(a), 8.034), FRONT, .039, BRASS)
        for x, y, z, d in ((2.196, .182, 8.568, 1.06), (1.713, .124, 8.552, .53)):
            rounded((s*x, y, z), (.516 if x > 2 else .298, 2*y, d), BURNISHED,
                    ALLOY, .115, .026)
            rounded((s*x, 2*y, z), (.534 if x > 2 else .315, .053, d+.034), BRASS,
                    ALLOY, .109, .016)
        # Recessed glass strips are set in the inner jambs.
        x = 1.71*s
        face((x, .735, 8.333), .208, .754, .083, RUBBER, ENAMEL, .087)
        face((x, .734, 8.284), .162, .671, .088, BRASS, ALLOY, .072)
        face((x, .752, 8.222), .089, .542, .058, CREAM, LIGHT, .043)
        for y in (.542, .951):
            box((x, y, 8.192), (.146, .029, .03), COPPER, ALLOY, .007)
        box((1.255*s, .955, 9.147), (.525, 1.91, .077), DARK, ENAMEL)
    # The inset ceiling light travels with the curve of the ivory lining.
    rounded((0, 2.279, 8.716), (.939, .064, .182), BRASS, ALLOY, .078, .022)
    rounded((0, 2.239, 8.716), (.868, .038, .128), HONEY, LIGHT, .064, .014)
    _spark()


def _terrarium(seed):
    # Each garden grows inside a glass pressure canister with a domed lid.
    rounded((0, .058, 0), (1.366, .101, .736), IRON, ALLOY, .098, .021)
    rounded((0, .244, 0), (1.481, .395, .82), SHELL, ENAMEL, .147, .048)
    rounded((0, .406, 0), (1.515, .082, .854), COPPER, ALLOY, .161, .025)
    rounded((0, .449, 0), (1.393, .031, .767), "51382c", WOOD, .126, .011)
    for x in (-.57, .57):
        face((x, .248, -.406), .119, .326, .048, BURNISHED, ALLOY, .024)
        for y in (.154, .335):
            bolt((x, y, -.432), FRONT, .02, BRASS)
    for j in range(5):
        box(((j-2)*.126, .262, -.413), (.064, .093, .026), DARK, ALLOY, .011)
    for x, h, i in ((-.344, .471, 0), (.262, .684, 1)):
        foliage((x, .455, 0), h, .129, seed+i, flowers=not i)
    loft(.529, .193, [(.422, .216), (1.036, .21), (1.158, .172),
                       (1.214, .13), (1.26, .04)], "94babb", GLASS, 4, True)
    for side in SIDES:
        tube([(side*.529, y, z) for y, z in ((.431, -.409), (1.04, -.409), (1.157, -.371),
              (1.22, -.323), (1.262, -.226), (1.262, .226), (1.22, .323),
              (1.157, .371), (1.04, .409), (.431, .409))], .012, BRASS, ALLOY, 6)
    rounded((0, 1.265, 0), (1.165, .029, .096), COPPER, ALLOY, .045, .013)
    rounded((0, 1.232, 0), (.95, .043, .07), HONEY, LIGHT, .027, .01)


def _sill():
    # Surface z = 9.18 is shared with the moving lock. The landing circle
    # cuts into the tongue, so the walkway skins sit just above deck level.
    rounded((0, -.328, 17.236), (8.416, .579, 18.708), IRON, ENAMEL, .398, .086, 7)
    rounded((0, -.17, 17.238), (8.478, .109, 18.703), BURNISHED, ALLOY, .39, .019)
    rounded((0, -.068, 17.238), (8.395, .126, 18.664), GUN, FLOOR, .352, .042)
    rounded((0, -.032, 8.769), (4.988, .091, .811), GUN, FLOOR, .131, .026)
    for side in SIDES:
        x = side * 3.354
        rounded((x, -.035, 9.156), (1.686, .091, 1.964), GUN, FLOOR, .177, .022)
        for j in range(3):
            box((x, .015, 8.439+j*.546), (1.532, .013, .032), DARK, ALLOY, .004)
        box((side*1.053, .027, 8.77), (.054, .024, .804), BRASS, ALLOY, .006)
        for z in (8.457, 8.998):
            bolt((side*1.163, .014, z), r=.025)
    rounded((0, .021, 8.937), (2.014, .018, .435), RUBBER, FLOOR, .057, .006)
    for j in range(4):
        box((0, .031, 8.781+j*.104), (1.899, .016, .043), LEAD, ALLOY, .004)


def _watch_room(side):
    """The two open pressure shells have a level return through the hall."""
    from west.booths import envelope
    envelope(side)


def portal():
    _sill()
    _collar()
    for side in SIDES:
        _watch_room(side)
        with place((side*3.252, .011, 9.103)):
            _terrarium(51+side)
