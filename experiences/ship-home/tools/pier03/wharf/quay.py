# SPDX-License-Identifier: GPL-3.0-or-later
"""Geometry for Echo Orchard, hero pier, nursery and props, Y-up in metres."""

from itertools import pairwise
from math import cos, pi, sin, tau

from forge import (
    ALLOY,
    CANVAS,
    CORD,
    ENAMEL,
    LIGHT,
    PLAIN,
    WOOD,
    O,
    X,
    Y,
    Z,
    add,
    basis,
    batch,
    beam,
    box,
    choose,
    cross,
    cyl,
    hoop,
    length,
    madd,
    meshes,
    mix,
    norm,
    pitch,
    place,
    rand,
    roll,
    rounded,
    rr,
    scale,
    shade,
    sub,
    tube,
    turn,
    yaw,
)

# Material palette shared by the wharf, nursery and luggage hardware.
BRASS = "d99a4e"
GOLD = "eab864"
BRONZE = "9c5c35"
DARK = "3b3026"
IRON = "514936"
JADE = "2b6a64"
PAINT = "357e70"
MINT = "74ad88"
IVORY = "e9ddba"
HEMP = "c59462"
TABLETOP = "ead09b"
CEDAR = "8f4930"
LOG = "74412b"
LAMP = "ffbb60"
BUD = "fce8aa"
PROMENADE = []


def cap(p, radius, color, N=9):
    # Thin convex fastener, no hidden faces.
    x, y, z = p
    m = meshes[ALLOY]
    mid = m.vertex((x, y + radius * 0.25, z), Y, color, 0.4, 0.3)
    loop = []
    for j in range(N):
        a = tau * (j + 0.125) / N
        d = cos(a), 0.0, sin(a)
        loop.append(
            m.vertex(
                madd(p, d, radius),
                norm((d[0], 0.53, d[2])),
                shade(color, 0.73),
                0.4 + d[0] * 0.1,
                0.3 + d[2] * 0.1,
            )
        )
    for j in range(N):
        m.tri(mid, loop[j - 1], loop[j])


def rivet(p, normal, r=0.018, c=BRASS):
    with place(p, basis(normal)):
        cap(O, r, c)


def cuts(start, end, n, jitter=0.1):
    step = (end - start) / n
    v = [start] + [start + step * (i + rr(-jitter, jitter)) for i in range(1, n)] + [end]
    return list(pairwise(v))


def bed(left, right, front, rear, color="623c2e"):
    """Recessed cross timbers and piles. Top of planks = 0, tide = -0.44."""
    cx = (left + right) / 2
    cz = (front + rear) / 2
    dx = right - left
    dz = front - rear
    box((cx, -0.133, cz), (dx - 0.035, 0.097, dz - 0.035), color, r=0.013)
    for z in (rear + 0.12, front - 0.12):
        box((cx, -0.196, z), (dx - 0.08, 0.089, 0.134), "653e2d", r=0.013)
    for x in (left + 0.12, right - 0.12):
        box((x, -0.198, cz), (0.158, 0.097, dz - 0.18), color, r=0.011)

    # Individual pilings just inboard of the rim, reinforced iron collars.
    def shaft(x, z):
        with place((x, 0, z), yaw(rr(-0.08, 0.08))):
            box((0, -0.726, 0), (0.308, 1.17, 0.331), shade("7b4a2c", rr(0.76, 1.05)), r=0.024)
            box((0, -0.286, 0), (0.339, 0.047, 0.364), "98613c", ALLOY, 0.008)
            rivet((0, -0.286, 0.182), Z, 0.019, BRASS)
            rivet((0.17, -0.286, 0), X, 0.019, BRASS)
            box((0, -0.411, 0), (0.326, 0.073, 0.352), "3c5045", ALLOY, 0.011)

    n = max(3, int(dx / 0.901))
    for x in (left + 0.24 + i * (dx - 0.48) / n for i in range(n + 1)):
        shaft(x, rear + 0.196)
        shaft(x, front - 0.195)
        rivet((x, -0.172, front - 0.016), Z, 0.034, "745740")
    n = max(3, int(dz / 0.953))
    for z in (rear + 0.28 + i * (dz - 0.56) / n for i in range(1, n)):
        shaft(right - 0.159, z)
        shaft(left + 0.159, z)
        rivet((right - 0.015, -0.17, z), X, 0.034, "846247")


def plank_zone(left, right, front, rear, n, across=True, edges=True, fasteners=True):
    c = (left + right) * 0.5, 0.0, (front + rear) * 0.5
    dx = (right - left) * 0.5
    dz = (front - rear) * 0.5
    if not across:
        dx, dz = dz, dx
    e = 0.166 if edges else 0.004
    colors = ["ab6742", "bc7b50", "ab6945", "a26141", "b66e48", "b3714c", "b7774f"]
    edge_colors = ["89472d", "98573a", "a96944", "ae7049"]
    with place(c, yaw(0 if across else pi / 2)):
        for za, zb in cuts(-dz, dz, n, 0.08):
            z = (za + zb) / 2
            hh = rr(-0.004, 0.002)
            w = zb - za - rr(0.006, 0.012)
            if left == -5.6 and front == 4.0:
                PROMENADE.append((c[2] + za, c[2] + zb, hh))
            breaks = [-dx + e, dx - e]
            if dx > 2.45:
                breaks[1:1] = [rr(-0.45, 0.45) * dx]
            for a, b in pairwise(breaks):
                col = shade(choose(colors), rr(0.959, 1.023))
                box(((a + b) * 0.5, hh - 0.056, z), (b - a - 0.013, 0.112, w), col, r=rr(0.009, 0.015))
                if fasteners:
                    for x in (a + 0.089, b - 0.089):
                        cap(
                            (x + rr(-0.011, 0.011), hh + 0.001, z + rr(-0.02, 0.02)),
                            rr(0.023, 0.031),
                            choose(["9d7b5c", "ac8459", "6d5840", "947354"]),
                        )
        if not edges:
            return
        for side in (-1, 1):
            for za, zb in cuts(-dz, dz, max(2, round(dz / 1.6)), 0.13):
                x = (dx - e / 2) * side
                box(
                    (x, -0.055, (za + zb) / 2),
                    (e - 0.002, 0.124, zb - za - 0.007),
                    choose(edge_colors),
                    r=0.011,
                )
                for z in (za + 0.071, zb - 0.071):
                    cap((x, 0.008, z), 0.023, "a77d4e")


def pier_deck():
    # Long promenade is physically nailed across the beams, transverse landing
    # changes board direction. The root of the apple tree sits just off the deck.
    rand.seed(311)
    bed(-5.6, -2.0, 4.0, -13.7)
    bed(-13.5, 0.82, -13.7, -20.5)
    bed(-13.5, -5.6, -9.83, -13.7)
    plank_zone(-5.6, -2.0, 4.0, -13.7, 52)
    plank_zone(-13.5, 0.82, -13.7, -20.5, 42, False)
    plank_zone(-13.5, -5.6, -9.83, -13.7, 11, True, False)
    # Warm outer rim with spaced bronze reinforcement plates.
    for z in [-9.9, -6.45, -13.35]:
        box((-2.004, -0.154, z), (0.042, 0.148, 0.238), "725a40", ALLOY, 0.014)
        for side in [-1, 1]:
            rivet((-1.982, -0.162, z + 0.068 * side), X, 0.017, "ae8151")
    for x in [-8.72, -6.33, -4.29, -2.26, 0.41]:
        box((x, -0.177, -13.7), (0.24, 0.137, 0.04), "6a5242", ALLOY, 0.013)
    # Dark timber curbs around the planters, with a slim brass line.
    box((-9.64, 0.038, -9.972), (7.70, 0.11, 0.169), "874934", r=0.018)
    box((-9.64, 0.097, -9.921), (7.61, 0.014, 0.023), BRASS, ALLOY, 0.005)


def lamp_post(p, height=1.32, wood=True, facing=0.0):
    with place(p, yaw(facing)):
        H = height
        w = 0.153 * min(1.0, H / 1.29)
        # Bell base, raised kick plate and four proud anchor bolts.
        turn(
            O,
            [
                (0.0, w * 1.47),
                (0.015, w * 1.55),
                (0.045, w * 1.55),
                (0.062, w * 1.42),
                (0.07, w * 1.23),
                (0.132, w * 1.18),
                (0.145, w * 1.15),
            ],
            BRONZE,
            ALLOY,
            20,
        )
        hoop((0, 0.051, 0), w * 1.49, 0.009, BRASS)
        for i in range(5):
            a = tau * (i + 0.46) / 5
            cap((cos(a) * w * 1.384, 0.065, sin(a) * w * 1.384), 0.018, GOLD, 8)
        low = H - 0.483
        turn(
            O,
            [
                (0.124, w * 0.986, 0.78),
                (0.18, w * 1.03),
                (0.25, w * 1.027),
                (low - 0.074, w * 0.954),
                (low, w * 0.95, 0.76),
            ],
            "64422e" if wood else JADE,
            WOOD if wood else ENAMEL,
            16,
        )
        turn(
            O,
            [
                (low - 0.026, w * 1.065),
                (low - 0.007, w * 1.149),
                (low + 0.125, w * 1.149),
                (low + 0.14, w * 1.18),
                (low + 0.164, w * 1.18),
            ],
            BRONZE,
            ALLOY,
            20,
        )
        for y in [low - 0.012, low + 0.135, 0.144]:
            hoop((0, y, 0), w * (1.136 if y > 0.17 else 1.108), 0.011, BRASS)
        for j in range(7):
            v = cos(j * tau / 7), 0.0, sin(j * tau / 7)
            rivet(madd((0, low + 0.058, 0), v, w * 1.141), v, 0.019, GOLD)
        # Convex frosted panes, nested bottom and top lips. A darker tint
        # along the retainers keeps the lamp legible against the bright sky.
        turn(
            O,
            [
                (low + 0.146, w * 0.936, 0.55),
                (low + 0.174, w * 1.023, 0.79),
                (low + 0.208, w * 1.064, 0.97),
                (low + 0.241, w * 1.066),
                (H - 0.154, w * 1.053, 0.984),
                (H - 0.119, w * 1.036, 0.824),
                (H - 0.089, w * 0.972, 0.63),
            ],
            "ffc171",
            LIGHT,
            22,
        )
        for y in (low + 0.168, H - 0.121):
            hoop((0, y, 0), w * 1.039, 0.008, "81442c", ALLOY, 19, 5)
        for j in range(5):
            a = tau * (j + 0.07) / 5
            v = cos(a), 0.0, sin(a)
            p0 = madd((0, low + 0.151, 0), v, w * 1.10)
            p1 = madd((0, H - 0.095, 0), v, w * 1.06)
            tube([p0, madd(mix(p0, p1, 0.5), v, 0.007), p1], [0.014, 0.012, 0.014], "9e6035", ALLOY, 8)
            for point in (p0, p1):
                rivet(madd(point, v, 0.015), v, 0.012, GOLD)
        turn(
            O,
            [
                (H - 0.117, w * 1.065),
                (H - 0.097, w * 1.18),
                (H - 0.073, w * 1.21),
                (H - 0.058, w * 1.15),
                (H - 0.039, w * 1.09),
                (H - 0.026, w * 0.92),
                (H - 0.007, w * 0.55),
                (H, w * 0.20),
            ],
            "ab6935",
            ALLOY,
            24,
        )
        hoop((0, H - 0.028, 0), w * 0.93, 0.005, "76472c", ALLOY, 24, 5)
        for j in range(5):
            a = tau * (j + 0.07) / 5
            cap((cos(a) * w * 0.793, H - 0.015, sin(a) * w * 0.793), 0.009, "d9b67e", 7)
        hoop((0, H - 0.079, 0), w * 1.151, 0.009, GOLD)
        turn(O, [(H - 0.007, w * 0.32), (H + 0.006, w * 0.31), (H + 0.015, w * 0.27)], DARK, ALLOY, 12)
        cap((0, H + 0.015, 0), 0.026, BRASS)


def bollard(p, H=0.66):
    with place(p):
        turn(
            O,
            [(0.0, 0.173), (0.018, 0.205), (0.053, 0.202), (0.068, 0.168), (0.128, 0.154)],
            "97603c",
            ALLOY,
            18,
        )
        for i in range(4):
            a = tau * (i + 0.38) / 4
            cap((cos(a) * 0.178, 0.061, sin(a) * 0.178), 0.016, GOLD)
        turn(
            O,
            [(0.103, 0.141, 0.79), (0.14, 0.143), (0.208, 0.14), (H - 0.208, 0.14), (H - 0.14, 0.15, 0.84)],
            JADE,
            ENAMEL,
            18,
        )
        turn(O, [(H - 0.173, 0.153), (H - 0.155, 0.169), (H - 0.125, 0.162)], BRASS, ALLOY, 18)
        turn(
            O,
            [(H - 0.15, 0.154), (H - 0.137, 0.182), (H - 0.05, 0.182), (H - 0.014, 0.168), (H, 0.115)],
            "d5cebc",
            ENAMEL,
            18,
        )
        for v in [X, Z, scale(X, -1), scale(Z, -1)]:
            rivet(madd((0, H - 0.096, 0), v, 0.182), v, 0.013, BRASS)
        hoop((0, 0.137, 0), 0.147, 0.009, BRASS)
        # Weathered enamel crown with stamped bronze end plug.
        turn((0, H, 0), [(-0.014, 0.113), (0.004, 0.102), (0.009, 0.077)], "d1c4a4", ENAMEL, 16)
        turn((0, H, 0), [(0.007, 0.056), (0.011, 0.057), (0.015, 0.049)], "906843", ALLOY, 15)
        cap((0, H + 0.014, 0), 0.031, "5a4937", 9)
        box((0, H + 0.019, 0), (0.044, 0.004, 0.009), "493d2b", PLAIN, 0.001)


def hawser(a, b, sag, r=0.028, eyes=(True, True), color=HEMP):
    def eye(p, d):
        with place(p, basis(d)):
            turn(
                O,
                [(0.122, 0.061), (0.137, 0.079), (0.166, 0.078), (0.183, 0.06), (0.207, 0.052)],
                "ad713d",
                ALLOY,
                13,
            )
            hoop((0, 0.169, 0), 0.071, 0.010, GOLD, ALLOY, 13, 5)
            hoop((0, 0.21, 0), 0.039, 0.012, DARK, ALLOY, 12, 6)

    unit = norm((b[0] - a[0], 0.0, b[2] - a[2]))
    if eyes[0]:
        eye(a, unit)
    if eyes[1]:
        eye(b, scale(unit, -1.0))
    a = madd(a, unit, 0.151 if eyes[0] else 0.0)
    b = madd(b, unit, -0.151 if eyes[1] else 0.0)
    side = norm(cross(unit, Y))
    count = max(12, int(length(sub(a, b)) * 6.8))

    def drape(q):
        return add(madd(mix(a, b, q), Y, -4 * sag * q * (1.0 - q)), scale(side, 0.026 * sin(pi * q)))

    if r >= 0.029:
        # Hand-laid strands at the front, normal-mapped rope in the distance.
        count = int(length(sub(a, b)) * 41.0)
        cable([drape(i / count) for i in range(count + 1)], r * 1.057, color)
    else:
        tube([drape(i / count) for i in range(count + 1)], r, color, CORD, 9)
    for t, start in [(0.0, eyes[0]), (1.0, eyes[1])]:
        if not start:
            continue
        s = (0.093 / length(sub(a, b))) * (1.0 - 2.0 * t)
        a1 = drape(t + s * 0.81)
        a2 = drape(t + s * 1.33)
        cyl(a1, a2, r + 0.006, "b78658", CORD, 9)
        if r >= 0.029:
            with place(a1, basis(sub(a2, a1))):
                for y in [0.008, 0.024, 0.04]:
                    hoop((0, y, 0), r + 0.004, 0.005, "927345", CORD, 9, 4)


def handrails(landing):
    lamp_post((-4.857, 0, -6.32), 1.335, True, 0.25)
    lamp_post((-5.35, 0, -10.97), 1.31, True, 0.69)
    with batch(landing):
        lamp_post((-6.57, 0, -20.24), 1.16, False, 0.86)
    bollard((-5.26, 0, -8.28), 0.671)
    # The middling post guides both handlines through a pair of fairleads.
    for y in (0.599, 0.31):
        x = -5.038
        z = -8.28
        with place((x, y, z), basis((-0.106, -0.054, -1.0))):
            hoop(O, 0.052, 0.013, "895832", ALLOY, 14, 7)
        cyl((-5.147, y, z), (x - 0.06, y, z), 0.022, BRONZE, ALLOY, 9)
    bollard((-2.202, 0, -8.35), 0.685)
    for start, end, sag in [(0.955, 0.916, 0.35), (0.652, 0.635, 0.34)]:
        hawser((-4.857, start, -6.32), (-5.35, end, -10.97), sag, 0.029)
        hawser((-5.34, start, -1.56), (-4.857, end, -6.32), 0.273, 0.029)
    lamp_post((-5.34, 0, -1.56), 1.26, True, 0.67)
    # Handrail at the rear of nursery, open on the right for passengers.
    with batch(landing):
        bollard((-7.95, 0, -20.24), 0.69)
        bollard((-11.82, 0, -20.24), 0.69)
        for x1, x2 in [(-7.95, -6.57), (-11.82, -7.95)]:
            for h in (0.36, 0.56):
                hawser((x1, h, -20.24), (x2, h + (0.21 if x2 > -7.9 else 0), -20.24), 0.11, 0.023)
    # Shorter line between the display cart and the front marker.
    for y, y2 in [(0.61, 0.379), (0.88, 0.731)]:
        hawser((-5.35, y, -10.97), (-7.333, y2, -10.935), 0.122, 0.028, (True, False))


def rope_coil(p, r=0.488, layers=3):
    """Nested asymmetrical loops and tied-over end, not stacked toruses."""
    with place(p, yaw(-0.4)):
        R = 0.037
        points = []
        for layer in range(layers):
            turns = 3.1
            for i in range(106):
                u = i / 106.0
                j = u if not layer % 2 else 1.0 - u
                a = tau * (turns * (u + layer))
                t = r - j * R * 2.04 * turns + sin(a * 3 + 0.23) * 0.011 + cos(a * 4 - 0.61) * 0.009
                x = cos(a) * t + 0.014 * layer
                y = (
                    R
                    + 0.001
                    + R * 1.81 * layer
                    + 0.008 * sin(a + layer)
                    + max(0.0, (u - 0.949) * 19.61) * R * 1.81
                )
                z = sin(a) * t * 0.896
                points.append((x, y, z))
        s = points[-1]
        points.extend(
            [
                madd(s, Y, 0.024),
                (-0.225, 0.236, 0.073),
                (-0.372, 0.221, 0.151),
                (-0.459, 0.178, 0.211),
                (-0.471, 0.097, 0.211),
                (-0.452, 0.038, 0.216),
                (-0.418, 0.037, 0.284),
                (-0.315, 0.037, 0.448),
                (-0.115, 0.038, 0.528),
                (0.153, 0.037, 0.516),
            ]
        )
        tube(points, R, HEMP, CORD, 8)
        cyl(points[-1], madd(points[-1], X, 0.084), 0.041, "746244", CORD, 10)


def mark_leaf(center, height, width, tilt, c, mat=ALLOY, weight=0.0):
    """A cast or embroidered leaf, laid locally in the XY plane."""
    with place(center, roll(tilt)):
        m = meshes[mat]
        old = []
        for i in range(6):
            t = i / 5.0
            radius = 0.5 * width * max(0.025, sin(t * pi) ** 0.78)
            row = []
            for j in (-1, 0, 1):
                p = (radius * j, height * t, radius * 0.135 * (1 - abs(j)))
                n = norm((j * 0.34, 0.0, 1.0))
                row.append(
                    m.vertex(
                        p,
                        n,
                        shade(c, 1.0 - 0.16 * t + 0.035 * j),
                        t,
                        j * 0.26 + height,
                        255 if not weight else int(245 * weight * t),
                    )
                )
            if old:
                m.connect(old, row)
            old = row


def trunk(p, angle):
    with place(p, yaw(angle)):
        # Enamelled hand luggage split at the seam. Cocoa hide over a warm shell.
        shell = "c74a1b"
        lid = "d85d24"
        leather = "7c3e24"
        silver = "ccbcaa"
        for x in [-0.25, 0.25]:
            rounded((x, 0.024, 0), (0.111, 0.048, 0.291), DARK, PLAIN, 0.024, 0.009, 2)
        rounded((0, 0.164, 0), (0.693, 0.286, 0.396), shell, ENAMEL, 0.071, 0.034, 5)
        rounded((0, 0.296, 0), (0.684, 0.018, 0.395), leather, ENAMEL, 0.061, 0.006, 5)
        rounded((0, 0.311, 0), (0.702, 0.014, 0.412), "80532e", ALLOY, 0.065, 0.006, 4)
        rounded((0, 0.392, 0), (0.697, 0.15, 0.399), lid, ENAMEL, 0.069, 0.03, 5)
        # Raised aluminium corner protectors and tiny screw heads.
        for sy in [-1, 1]:
            for sx in [-1, 1]:
                for sz in [-1, 1]:
                    x = sx * 0.284
                    z = sz * 0.139
                    y = 0.069 if sy < 0 else 0.42
                    rounded((x, y, z), (0.144, 0.097, 0.139), silver, ALLOY, 0.049, 0.019, 3)
                    rivet((x - 0.033 * sx, y, 0.208 * sz), (0.0, 0.0, sz), 0.012, "6a5944")
                    rivet((0.356 * sx, y, z - 0.025 * sz), (sx, 0.0, 0.0), 0.009, "604d39")
                    cap((x, y + 0.049, z), 0.011, "9b8873")
        for sx in (-1, 1):
            x = sx * 0.157
            box((x, 0.307, -0.21), (0.072, 0.116, 0.028), BRONZE, ALLOY, 0.009)
            cyl((x - 0.048, 0.303, -0.221), (x + 0.048, 0.303, -0.221), 0.012, BRASS, ALLOY, 8)
            with place((x, 0.31, 0.200), pitch(pi / 2)):
                rounded(O, (0.068, 0.022, 0.097), "8f6845", ALLOY, 0.014, 0.004, 3)
                rounded((0, 0.016, 0.003), (0.037, 0.017, 0.058), "e4c292", ALLOY, 0.012, 0.005, 3)
                cap((0, 0.027, -0.01), 0.006, DARK)
            for a in range(8):
                for z in (-0.201, 0.201):
                    box((sx * 0.19, 0.09 + 0.023 * a, z), (0.003, 0.013, 0.003), "e68e4e", CANVAS, 0.0)
            rounded((sx * 0.111, 0.477, 0), (0.078, 0.03, 0.062), leather, PLAIN, 0.018, 0.006, 3)
            cap((sx * 0.129, 0.492, 0), 0.009, silver)
            for z in [-0.028, 0.028]:
                rivet((sx * 0.106, 0.509, z), (0.0, 0.0, 1 if z > 0 else -1), 0.012, BRASS)
            box((sx * 0.106, 0.503, 0), (0.028, 0.06, 0.049), "d7bd87", ALLOY, 0.008)
            box((sx * 0.352, 0.31, 0), (0.022, 0.087, 0.089), leather, PLAIN, 0.008)
            cap((sx * 0.352, 0.358, 0), 0.009, GOLD)
        # Brass loop and wound grip.
        grip = [
            (-0.108, 0.513, 0.0),
            (-0.108, 0.544, 0.0),
            (-0.101, 0.559, 0.0),
            (-0.082, 0.566, 0.0),
            (0.082, 0.566, 0.0),
            (0.101, 0.559, 0.0),
            (0.108, 0.544, 0.0),
            (0.108, 0.513, 0.0),
        ]
        tube(grip, 0.011, BRASS, ALLOY, 9)
        rounded((0, 0.565, 0), (0.157, 0.042, 0.038), "cc9056", PLAIN, 0.017, 0.011, 3)
        for x in (-0.074, 0.074):
            cyl((x - 0.004, 0.565, 0), (x + 0.004, 0.565, 0), 0.026, "bd9559", ALLOY, 9)
        # Leather name strap and opal-coloured postal seal, deliberately no text.
        with place((0, 0.47, 0.118), yaw(-0.04)):
            rounded(O, (0.215, 0.008, 0.081), "65341e", PLAIN, 0.015, 0.0025, 2)
            rounded((0, 0.006, 0), (0.196, 0.006, 0.067), "dfc9a6", CANVAS, 0.011, 0.002, 2)
            rounded((-0.052, 0.01, 0), (0.072, 0.005, 0.042), JADE, ENAMEL, 0.009, 0.002, 2)
            for i in range(2):
                box((0.034, 0.011, -0.012 + i * 0.019), (0.076, 0.002, 0.004), BRONZE, CANVAS, 0.0)
        with place((0.354, 0.224, 0.0), roll(-pi * 0.5)):
            rounded(O, (0.084, 0.014, 0.159), "283d35", ENAMEL, 0.025, 0.006, 3)
            rounded((0, 0.009, 0.0), (0.061, 0.012, 0.131), DARK, PLAIN, 0.018, 0.006, 3)
            rounded((0, 0.02, 0.0), (0.028, 0.019, 0.119), leather, PLAIN, 0.01, 0.006, 3)
        # A brass trim bead around the keyplate and a pale travel seal.
        for x in (-0.157, 0.157):
            box((x, 0.293, 0.228), (0.009, 0.023, 0.005), "352f26", ALLOY, 0.002)
        for s in (-1, 1):
            for i in range(14):
                z = -0.13 + i * 0.02
                box((s * 0.236, 0.469, z), (0.004, 0.003, 0.011), "e69c5b", CANVAS, 0.0)
        with place((-0.073, 0.486, 0.112), yaw(0.104)):
            rounded(O, (0.099, 0.009, 0.053), "5b9687", ENAMEL, 0.008, 0.003, 2)
            with place((0.0, 0.004, 0.013), pitch(-pi / 2)):
                for a in [-1, 0, 1]:
                    mark_leaf((a * 0.007, 0.0, 0.0), 0.034 - abs(a) * 0.013, 0.012, -a * 0.66, BUD, PLAIN)
        # A gummed orchard stamp at one edge of the lid.
        with place((-0.192, 0.467, -0.082), yaw(0.31)):
            rounded(O, (0.099, 0.003, 0.091), IVORY, CANVAS, 0.009, 0.001, 2)
            rounded((0, 0.002, 0.0), (0.088, 0.002, 0.078), PAINT, CANVAS, 0.006, 0.0008, 2)
            with place((0, 0.004, 0.022), pitch(-pi / 2)):
                mark_leaf(O, 0.047, 0.022, 0.4, BUD, CANVAS)
                mark_leaf((0.004, 0.0, 0.0), 0.034, 0.018, -0.81, BUD, CANVAS)


def packing_crate(p, w, h, d, angle=0.0, strap=0, lid=True):
    with place(p, yaw(angle)):
        X2 = w * 0.5
        Z2 = d * 0.5
        color = choose(["a7693e", "91512b", "8b542f", "b97142"])
        frame = choose(["85512d", "724126", "995930"])
        box((0, 0.053, 0), (w - 0.015, 0.092, d - 0.016), frame, r=0.011)
        count = max(3, round(h / 0.121))
        dz = (h - 0.044) / count
        for j in range(count):
            y = 0.023 + dz * (j + 0.5)
            for side in (-1, 1):
                wood = shade(color, rr(0.83, 1.19))
                box((0, y, (Z2 - 0.038) * side), (w - 0.042, dz - 0.01, 0.042), wood, r=0.007)
                box(((X2 - 0.037) * side, y, 0), (0.042, dz - 0.01, d - 0.087), wood, r=0.007)
        for x in (-X2 + 0.035, X2 - 0.035):
            for z in (-Z2 + 0.038, Z2 - 0.038):
                box((x, h * 0.495, z), (0.079, h * 0.973, 0.078), frame, r=0.011)
                for y in [0.063, h - 0.065]:
                    rivet((x, y, z + (0.04 if z > 0 else -0.04)), Z, 0.012, IRON)
        if lid:
            for a, b in cuts(-X2 + 0.018, X2 - 0.018, 4, 0.09):
                box(
                    ((a + b) * 0.5, h - 0.021, 0),
                    (b - a - 0.005, 0.042, d - 0.006),
                    shade(color, rr(0.97, 1.19)),
                    r=0.007,
                )
        for z, sign in [(-Z2, -1), (Z2, 1)]:
            if strap:
                for y in (0.069, h - 0.069):
                    box(
                        (0, y, z + sign * 0.012),
                        (w, 0.044, 0.021),
                        "6a6043" if strap == 1 else JADE,
                        ALLOY,
                        0.006,
                    )
                    for x in (-X2 + 0.032, X2 - 0.032):
                        rivet((x, y, z + sign * 0.024), scale(Z, sign), 0.011, BRASS)
            else:
                beam(
                    (-X2 + 0.02, 0.056, z),
                    (X2 - 0.019, h - 0.063, z),
                    0.072,
                    0.043,
                    shade(frame, 1.11),
                    WOOD,
                    0.007,
                )
        for x in (-X2, X2):
            if strap:
                for y in (0.069, h - 0.069):
                    box((x, y, 0), (0.023, 0.044, d + 0.03), "6e6246" if strap == 1 else JADE, ALLOY, 0.006)
            sl = 1 if x > 0 else -1
            grip = [
                (x, h - 0.104, -0.098),
                (x + 0.067 * sl, h - 0.129, -0.069),
                (x + 0.072 * sl, h - 0.145, 0),
                (x + 0.067 * sl, h - 0.129, 0.069),
                (x, h - 0.104, 0.098),
            ]
            tube(grip, 0.015, HEMP, CORD, 6)
            for z in [-0.099, 0.099]:
                cyl((x - 0.03 * sl, h - 0.105, z), (x + 0.024 * sl, h - 0.105, z), 0.024, BRONZE, ALLOY, 8)


def terminal():
    # Two glulam masts support a chamfered sign with an inlaid botanical flourish.
    with place((-0.81, 0, -18.95), yaw(-0.032)):
        for side in (-1, 1):
            x = 1.48 * side
            with place((x, 0, 0)):
                turn(
                    O,
                    [
                        (0.0, 0.163),
                        (0.036, 0.169),
                        (0.069, 0.139),
                        (0.086, 0.119),
                        (0.279, 0.106),
                        (0.315, 0.09),
                    ],
                    BRONZE,
                    ALLOY,
                )
                cyl((0, 0.105, 0), (0, 2.428, 0), 0.064, "355651", ENAMEL)
                for y in [0.228, 1.839, 2.369]:
                    turn(
                        (0, y, 0),
                        [(0.0, 0.094), (0.018, 0.099), (0.084, 0.093), (0.091, 0.09)],
                        "ae8957",
                        ALLOY,
                    )
                turn(O, [(2.388, 0.069), (2.426, 0.084), (2.474, 0.067), (2.51, 0.019)], BRASS, ALLOY)
        with place((0, 2.179, 0.012)):
            rounded(O, (3.31, 0.414, 0.142), "884932", WOOD, 0.068, 0.032, 4)
            rounded((0, 0.195, 0.0), (3.245, 0.042, 0.159), BRONZE, ALLOY, 0.057, 0.011, 3)
            for sy in (-1, 1):
                box((0, 0.151 * sy, 0.076), (2.836, 0.011, 0.011), "b6834c", ALLOY, 0.004)
            for sx in (-1, 1):
                box((sx * 1.48, 0.0, 0.069), (0.156, 0.459, 0.049), "8d623b", ALLOY, 0.014)
                for y in [0.147, 0.0, -0.147]:
                    rivet((sx * 1.48, y, 0.094), Z, 0.025, GOLD)
                for sy in [-1, 1]:
                    tube(
                        [
                            (sx * q, 0.018 * sy + 0.049 * sy * sin((q - 0.18) * pi / 0.931), 0.083)
                            for q in [0.18, 0.36, 0.54, 0.71, 0.9, 1.064, 1.21]
                        ],
                        0.008,
                        "cf995a",
                        ALLOY,
                        7,
                    )
                mark_leaf((0.133 * sx, -0.037, 0.083), 0.203, 0.054, -sx * 1.269, GOLD)
                rivet((1.286 * sx, 0.0, 0.079), Z, 0.014, GOLD)
                rivet((1.332 * sx, 0.0, 0.079), Z, 0.010, GOLD)
            for i in [-1.0, 0.0, 1.0]:
                mark_leaf(
                    (i * 0.013, -0.088, 0.081), 0.219 - 0.054 * abs(i), 0.086 - i * i * 0.018, i * 0.854, GOLD
                )
            tube(
                [
                    (-0.146, -0.066, 0.082),
                    (-0.081, -0.112, 0.082),
                    (0, -0.126, 0.082),
                    (0.081, -0.112, 0.082),
                    (0.146, -0.066, 0.082),
                ],
                0.011,
                "e5a85c",
                ALLOY,
                6,
            )
    packing_crate((0.19, 0.0, -18.286), 0.681, 0.775, 0.579, -0.11, 1)
    packing_crate((0.187, 0.778, -18.29), 0.708, 0.585, 0.608, 0.031, 1)
    rope_coil((-0.858, 0.0, -17.723), 0.475, 3)


def cable(points, r, color):
    """Three laid strands, a shallow helix in the profile as well as the shading.
    This keeps the silhouette scalloped along the promenade handrail."""
    m = meshes[CORD]
    N = 12
    prev = []
    run = 0.0
    axis = None
    for i, p in enumerate(points):
        if i:
            run += length(sub(p, points[i - 1]))
        tangent = norm(sub(points[min(i + 1, len(points) - 1)], points[max(i - 1, 0)]))
        if axis is None:
            axis = basis(tangent)[0]
        side = norm(cross(axis, tangent))
        axis = cross(tangent, side)
        row = []
        for k in range(N + 1):
            phase = k / N * tau
            u = k / N + run * 13.0 / 3.0
            a = tau * u
            cs, sn = cos(a), sin(a)
            rad = add(scale(axis, cs), scale(side, sn))
            phi = add(scale(axis, -sn), scale(side, cs))
            curve = sin(3.0 * phase)
            n = norm(add(madd(rad, phi, 0.451 * curve), scale(tangent, -0.317 * curve)))
            q = madd(p, rad, r * (1.0 + 0.114 * cos(3.0 * phase)))
            row.append(m.vertex(q, n, shade(color, 0.96 + 0.04 * cos(3.0 * phase)), run, u))
        if prev:
            m.connect(prev, row)
        prev = row


def leaves_underfoot():
    """Quiet little windfalls clustered just outside the walking line."""
    rand.seed(7101)

    def petal(x, z, dist, w, c, blade=False):
        i = next((q for q in PROMENADE if q[0] <= z < q[1]), None)
        if not i:
            return
        a, b, h = i
        z = max(a + dist * 0.53 + 0.025, min(b - dist * 0.53 - 0.025, z))
        if x < -5.389 or x > -2.223:
            return
        if (x + 2.791) ** 2 + (z + 8.36) ** 2 < 0.221:
            return
        if (x + 4.857) ** 2 + (z + 6.32) ** 2 < 0.067:
            return
        if (x + 5.35) ** 2 + (z + 10.97) ** 2 < 0.079:
            return
        with place((x, h + 0.0015, z), yaw(rr(0, tau))):
            m = meshes[PLAIN]
            prev = []
            spin = rr(-0.22, 0.26)
            for k in range(9):
                q = k / 8.0
                t = q if blade else q**1.24
                fra = (sin(pi * t) ** (0.82 if blade else 0.59)) * 0.993 + 0.007
                rad = fra * w * (1.0 + 0.061 * cos(pi * q * 6.0))
                y = 0.001 + 0.099 * dist * (q**2.1) + 0.029 * dist * sin(q * pi)
                if not blade:
                    y *= 0.75
                row = []
                for side in [-1.0, -0.26, 0.0, 0.26, 1.0]:
                    p = (
                        side * rad + dist * 0.051 * sin(q * 5),
                        y + abs(side) * rad * 0.209 + side * rad * spin,
                        dist * (q - 0.5),
                    )
                    n = norm((-0.39 * side - spin, 0.99, -0.16 * q))
                    tint = 0.88 + 0.13 * q + 0.17 * (side == 0.0)
                    row.append(m.vertex(p, n, shade(c, tint), q, side))
                if prev:
                    m.connect(prev, row)
                prev = row
            if blade:
                tube(
                    [
                        (-0.002, 0.002, -dist * 0.66),
                        (0.0, 0.002, -dist * 0.49),
                        (0.004, 0.004, -dist * 0.245),
                    ],
                    0.0016,
                    "8d6c32",
                    PLAIN,
                    4,
                )

    # Footpath stays legible, just a little confetti where the apple hangs low.
    for x, z, n in [
        (-4.56, -5.76, 7),
        (-4.67, -6.96, 6),
        (-3.52, -8.23, 7),
        (-2.57, -7.69, 4),
        (-2.67, -4.64, 7),
        (-4.26, -9.67, 4),
        (-5.23, -11.38, 5),
    ]:
        for _ in range(n):
            petal(
                x + rr(-0.337, 0.317),
                z + rr(-0.291, 0.281),
                rr(0.024, 0.043),
                rr(0.009, 0.017),
                choose(["efbba6", "f9d4c0", "eee1c6", "da9268"]),
            )
    for x, z in [
        (-4.74, -6.657),
        (-4.29, -7.528),
        (-3.253, -5.125),
        (-2.443, -5.691),
        (-2.415, -8.947),
        (-5.161, -8.857),
        (-4.61, -10.61),
        (-2.582, -4.447),
    ]:
        petal(
            x,
            z,
            rr(0.087, 0.124),
            rr(0.026, 0.043),
            choose(["7b8527", "8c8033", "a09c36", "979233", "be8c29"]),
            True,
        )
