# SPDX-License-Identifier: GPL-3.0-or-later
"""Original, two-sided day marks. Coordinates are in 200 x 128 cloth panels."""
from math import cos, pi, sin, tau

from PIL import Image, ImageDraw

CREAM = "#fff0b2"
PAPER = "#fffbdf"
INDIGO = "#1b2447"
GOLD = "#ffb327"
CORAL = "#f34e36"
LAGOON = "#46ebc3"
INKS = [
    ("#11635c", "#21aa72", "#beef60"),
    ("#123a5f", "#1b92bc", "#50e6e5"),
    ("#a43932", "#fa8c23", "#ffe466"),
    ("#952340", "#db342d", "#ffb151"),
    ("#6b2054", "#db486d", "#f9a476"),
    ("#272756", "#5c4eb1", "#83d5fe"),
]


class Stitch:
    """Cut large colour shapes first. Narrow stitches and edge piping last."""

    def __init__(self, dye):
        self.image = Image.new("RGB", (800, 512), dye)
        self.d = ImageDraw.Draw(self.image)

    def poly(self, pts, dye):
        self.d.polygon([(round(x*4), round(y*4)) for x, y in pts], dye)

    def seam(self, pts, width, dye):
        self.d.line([(round(x*4), round(y*4)) for x, y in pts], dye, round(width*4), "curve")

    def oval(self, x, y, w, h, dye):
        self.d.ellipse(((x-w)*4, (y-h)*4, (x+w)*4, (y+h)*4), dye)

    def star(self, x, y, a, b, dye, points=4, start=0):
        rays = []
        for j in range(points*2):
            angle = pi*j/points+start
            r = b if j % 2 else a
            rays.append((x+r*sin(angle), y-r*cos(angle)))
        self.poly(rays, dye)

    def leaf(self, a, b, w, dye):
        x, y = a
        u, v = b
        arc = []
        for j in range(13):
            t = j/12
            arc.append((x+t*(u-x)+(y-v)*w*sin(pi*t), y+t*(v-y)+(u-x)*w*sin(pi*t)))
        self.poly(arc+[a], dye)


def plant(s, _):
    s.seam([(111, 98), (102, 69), (109, 46)], 6, PAPER)
    for x, y, cx, cy in [(64, 60, 102, 85), (145, 49, 105, 78)]:
        s.leaf((cx, cy), (x, y), .32, "#d9fa62")
        s.leaf((cx, cy), (x, y), -.27, "#77df75")
        s.seam([(cx, cy), (cx*.29+x*.71, cy*.29+y*.71)], 2, CREAM)
    for i in range(6):
        s.oval(106+13*sin(i*pi/3), 45+13*cos(i*pi/3), 9, 10, PAPER)
    s.oval(106, 45, 11, 11, GOLD)
    s.oval(106, 45, 6, 6, CORAL)
    s.oval(108, 43, 2, 2, PAPER)


def wheel(s, dye):
    for i in range(9):
        a = tau*i/9
        s.poly([(106+r*sin(a+t), 64-r*cos(a+t)) for t, r in
                [(-.22, 23), (-.14, 37), (.14, 37), (.22, 23)]], GOLD)
    for r, c in [(30, GOLD), (25, CREAM), (20, dye), (12, LAGOON), (6, INDIGO)]:
        s.oval(106, 64, r, r, c)
    for i in range(9):
        a = tau*i/9
        s.oval(106+33*sin(a), 64-33*cos(a), 2, 2, PAPER)


def compass(s, dye):
    for r, c in [(32, GOLD), (27, INDIGO)]:
        s.oval(106, 64, r, r, c)
    s.star(106, 64, 26, 9, GOLD, start=pi/4)
    s.star(106, 64, 39, 10, PAPER)
    for i in range(4):
        x, y = sin(i*pi/2), -cos(i*pi/2)
        s.poly([(106, 64), (106+39*x, 64+39*y),
                (106+7*(x-y), 64+7*(x+y))], CORAL if i == 0 else LAGOON)
    s.oval(106, 64, 6, 6, dye)
    s.oval(106, 64, 3, 3, CREAM)


def oven(s, dye):
    s.oval(106, 73, 43, 24, PAPER)
    s.oval(106, 72, 39, 21, "#cd5324")
    s.oval(106, 68, 38, 18, GOLD)
    for x in (95, 108, 121):
        s.leaf((x-7, 71), (x+3, 51), .19, PAPER)
        s.leaf((x-7, 71), (x+3, 51), -.12, dye)
        s.seam([(x-6, 44), (x-4, 40), (x-8, 35), (x-5, 29)], 2.6, CREAM)
    for x in (74, 138):
        s.oval(x, 42, 2, 2, GOLD)
        s.oval(x+3, 38, 1.5, 1.5, CREAM)
    s.seam([(74, 88), (135, 88)], 3, PAPER)


def post(s, dye):
    s.poly([(72, 43), (144, 43), (144, 90), (72, 90)], CREAM)
    s.seam([(72, 90), (108, 59), (144, 90)], 3, "#d46d53")
    s.poly([(72, 43), (108, 69), (144, 43)], PAPER)
    s.seam([(72, 43), (108, 69), (144, 43)], 4, dye)
    s.oval(108, 68, 11, 11, CORAL)
    s.star(108, 68, 9, 3, GOLD)
    for i in range(3):
        s.seam([(48+i*4, 54+9*i), (67, 54+9*i)], 3, CREAM)


def moons(s, _):
    s.oval(104, 65, 28, 28, LAGOON)
    s.oval(100, 61, 24, 24, PAPER)
    s.oval(110, 55, 18, 18, GOLD)
    s.star(135, 37, 13, 4, PAPER)
    s.star(76, 82, 11, 3, GOLD)
    ring = [(105+45*cos(t), 65+11*sin(t)-16*cos(t)) for t in [pi*i/28 for i in range(29)]]
    s.seam(ring, 9, INDIGO)
    s.seam(ring, 5, CORAL)
    s.oval(134, 65, 5, 5, GOLD)


def colours(path, job):
    dye, band, edge = INKS[job]
    s = Stitch(dye)
    # The two slanted stripes terminate in the cut of each fly.
    for x, color in [(40, band), (19, edge), (12, dye)]:
        s.poly([(0, 0), (x+10, 0), (x-5, 64), (x+10, 128), (0, 128)], color)
    s.poly([(146, 0), (200, 0), (200, 128), (146, 128), (165, 64)], band)
    for i in (-1, 1):
        y = 64 + i*58
        s.seam([(0, y), (200, y)], 5, GOLD)
        s.seam([(0, y+i*4), (200, y+i*4)], 2, CREAM)
        for x in range(0, 185, 6):
            s.seam([(x, y-i*6), (x+3, y-i*6)], 1.25, edge)
        s.star(162, 64+i*38, 7, 2, CREAM)
    for x, width, color in [(185, 16, CREAM), (186, 6, INDIGO), (196, 5, GOLD)]:
        s.seam([(x, 0), (x, 128)], width, color)
    for y in (17, 64, 111):
        s.oval(186, y, 5, 5, GOLD)
        s.oval(186, y, 2.2, 2.2, INDIGO)
    [plant, wheel, compass, oven, post, moons][job](s, dye)
    small = s.image.resize((200, 128), Image.Resampling.LANCZOS)
    path.write_bytes(small.tobytes())
