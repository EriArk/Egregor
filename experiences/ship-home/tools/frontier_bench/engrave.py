# SPDX-License-Identifier: GPL-3.0-or-later
"""Original enamel, glass and machined parts for the workshop pressure bench.

Run with Python 3 and Pycairo, passing the output directory. Coordinates are in
the instrument's 960 x 540 drawing space. Artwork is struck at twice that scale.
"""
from contextlib import contextmanager
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path
from random import Random
import sys

import cairo

DIALS = ((267, 343), (427, 183), (587, 343))
SOURCE = (115, 191)
JAR = (790, 235)
BRASS = "4d2717 996039 f5b658 ffeaa2 ce8542 6c3b25 a6622c efbd75 703718"
STEEL = "0c1b21 42626a 9aad9b d1d2ad 779190 283e48 1d292f 567b81 14222a"
OAK = "26191c 693019 924429 a7572c 78301e 502423 8f3a23 351a1a"
NIGHT = "08151d"


def rgba(value):
    return tuple(bytes_value / 255 for bytes_value in bytes.fromhex(value.ljust(8, "f")))


def ramp(pattern, shades):
    colors = shades.split()
    for i, shade in enumerate(colors):
        pattern.add_color_stop_rgba(i / (len(colors)-1), *rgba(shade))
    return pattern


def linear(x, y, u, v, shades):
    return ramp(cairo.LinearGradient(x, y, u, v), shades)


def sun(x, y, r, shades):
    return ramp(cairo.RadialGradient(x, y, 0, x, y, r), shades)


def brass(r):
    return linear(-r*.65, -r, r*.66, r, "fffbd3 ffc978 d7883e a25826 632d19 994724 f8ba60")


class Plate:
    def __init__(self, w, h):
        self.sheet = cairo.ImageSurface(cairo.FORMAT_ARGB32, w*2, h*2)
        self.c = cairo.Context(self.sheet)
        self.c.scale(2, 2)
        self.c.set_line_join(cairo.LINE_JOIN_ROUND)
        self.c.set_line_cap(cairo.LINE_CAP_ROUND)
        self.rng = Random(7127)

    @contextmanager
    def at(self, x=0, y=0, a=0):
        self.c.save()
        self.c.translate(x, y)
        self.c.rotate(a)
        yield
        self.c.restore()

    def finish(self, paint, width=0):
        if isinstance(paint, str):
            self.c.set_source_rgba(*rgba(paint))
        else:
            self.c.set_source(paint)
        if width:
            self.c.set_line_width(width)
            self.c.stroke()
        else:
            self.c.fill()

    def arc(self, x, y, r, paint, width=0, a=0, b=tau):
        self.c.new_sub_path()
        self.c.arc(x, y, r, a, b)
        self.finish(paint, width)

    def oval(self, x, y, rx, ry, paint):
        with self.at(x, y):
            self.c.scale(rx, ry)
            self.arc(0, 0, 1, paint)

    def poly(self, coords, paint, width=0):
        self.c.move_to(*coords[0])
        for xy in coords[1:]:
            self.c.line_to(*xy)
        self.finish(paint, width)

    def box(self, x, y, w, h, r, paint, width=0):
        self.c.new_sub_path()
        for i, (u, v) in enumerate(((x+w-r, y+h-r), (x+r, y+h-r), (x+r, y+r), (x+w-r, y+r))):
            self.c.arc(u, v, r, i*pi/2, (i+1)*pi/2)
        self.c.close_path()
        self.finish(paint, width)

    def bolt(self, x, y, r=4):
        with self.at(x, y):
            self.arc(.4, 1.4, r+1.4, "fff19f40")
            self.arc(0, .5, r+1.4, "0e1b1ddd")
            self.arc(0, 0, r, linear(-r*.4, -r, .4*r, r, "fff6bd d89c52 84441d 5b2e20"))
            with self.at(a=self.rng.uniform(-pi, pi)):
                self.box(-r*.88, -r*.17, r*1.76, r*.4, .3, "251c1b")

    def bezel(self, r, rim=BRASS):
        # Turned edge. Separate underside, polished annulus and bevel.
        self.arc(0, 3, r+2, "05111ed4")
        self.arc(0, 0, r+1, "1b1817")
        self.arc(0, 0, r, brass(r))
        self.arc(0, 0, r-1.7, linear(-r*.8, -r*.22, r*.68, r*.58, rim))
        self.arc(0, 0, r-3.3, "fbe5a9bd", .7)
        self.arc(0, 0, r-5, "542d1f99", 1.1)
        self.arc(0, 0, r-7, linear(-.52*r, -r, .5*r, r, "502719 85502a fcc477 fff0a1"))
        self.arc(0, 0, r-9, NIGHT)

    def housing(self):
        def casting(offset, drop, tint, w=0):
            x, y, u, v = 35+offset, 81+offset+drop, 925-offset, 444-offset+drop
            k = 40-.5*offset
            points = [(x, y+k), (x+k, y), (302, y), (331, y-13), (524, y-13), (553, y),
                      (u-k, y), (u, y+k), (u, v-k), (u-k, v), (690, v), (661, v+9),
                      (514, v+9), (485, v), (369, v), (340, v+9), (194, v+9), (165, v),
                      (x+k, v), (x, v-k)]
            self.poly(points+[points[0]], tint, w)

        for i in range(14, 0, -1):
            casting(-i, 11+i*.3, "03081217")
        # The exposed end grain is deep below the bevel. Leave one thin
        # brass strand between the two dark plies of the carrying case.
        casting(0, 15, "150e16", 2.3)
        for i in range(14, -1, -1):
            casting(0, i, linear(30, 0, 926, 0, OAK))
            casting(0, i, ["210e17", "33131aa1", "421c19bb"][i % 3], .93)
            if i==6:
                casting(0, i, linear(107, 0, 769, 0, BRASS), 1.5)
        casting(0, 0, linear(110, 54, 240, 452, "ffcc7e bb6a3b 7c3620 451b12"))
        casting(3, 0, linear(15, 344, 944, 147, OAK))
        casting(11, 0, linear(132, 78, 289, 459, "3d1713 a05732 f1a14f"))
        casting(16, 0, "10141c")
        casting(18, 0, linear(218, 26, 373, 384, "53857a 296162 134149 11333b 092127"))
        casting(19, 0, "db9c57", 1)
        casting(23, 0, "db9c578b", .85)
        # A little enamel stipple and routed wear, never on the optical glass.
        for i in range(2100):
            x, y = self.rng.uniform(86, 872), self.rng.uniform(105, 418)
            length = self.rng.uniform(.3, 4.8)
            self.poly([(x, y), (x+length, y-.14)], "ffdf9522" if i % 2 else "05101937", .54)
        for x, y, angle in ((40, 87, 0), (920, 87, pi/2), (920, 439, pi), (40, 439, 3*pi/2)):
            with self.at(x, y, angle):
                outline = [(0, 36), (36, 0), (63, 0), (63, 14), (45, 14), (14, 45), (14, 63), (0, 63)]
                self.poly(outline+[outline[0]], "301811", 4)
                self.poly(outline, linear(1, 57, 52, 3, BRASS))
                self.poly([(2, 38), (38, 2), (59, 2)], "ffdd94", 1)
                self.bolt(7, 54)
                self.bolt(54, 7)
        for x, y in ((195, 106), (659, 106), (353, 88), (500, 88), (192, 430),
                     (342, 430), (512, 430), (662, 430)):
            self.bolt(x, y, 4.7)

    def vents(self, x, y, bottom=False):
        with self.at(x, y, pi if bottom else 0):
            for i, w in enumerate([82, 68, 54, 40, 26]):
                top = 10*i
                self.box(-w/2, top+2, w, 5, 2, "8cbaa079")
                self.box(-w/2, top, w, 5, 2, NIGHT)
                self.box(-w/2+1, top+3.5, w-2, 1.5, .7, "16454c")
            self.poly([(-39, 52), (0, 74), (39, 52)], "daa35987", 1.3)
            self.poly([(0, 61), (6, 66), (0, 71), (-6, 66)], "f8bf6e")
            for s in (-1, 1):
                self.bolt(53*s, 4, 3.4)

    def gauge(self):
        with self.at(*SOURCE):
            self.arc(2, 8, 81, sun(2, 8, 81, "030b14cd 061119ed 020b1700"))
            self.bezel(69)
            self.arc(0, 0, 58, sun(-19, -29, 89, "fff5c4 fce8af ecc891 bc8a54"))
            self.arc(0, 0, 58, sun(0, 2, 60, "422e1800 60341000 62251200 371a1180"))
            self.arc(0, 0, 55, "76451d", 1)
            self.arc(0, 0, 49, "ab4632", 5.6, radians(146), radians(179))
            self.arc(0, 0, 49, "0c8172", 5.6, radians(353), radians(394))
            self.arc(0, 0, 41, "693d25", 1.2, radians(145), radians(395))
            for i in range(37):
                with self.at(a=radians(150+240*i/36)):
                    stop = i % 12 == 0
                    self.poly([(37 if stop else 42, 0), (51 if i % 3 == 0 else 47, 0)],
                              "282b2b", 3.2 if stop else 2.1 if i % 3 == 0 else 1.1)
                    if i == 0:
                        self.arc(31, 0, 2.2, "603b2c", 1.35)
                    elif stop:
                        for j in range(i//12):
                            self.arc(31, 5.4*(j+.5-i/24), 1.86, "273739")
            # Three engraved waves under the needle.
            for j in range(3):
                self.poly([(i, 24+j*5+1.5*sin(i*.4)) for i in range(-13, 14)], "153a3f", 1.8)
            for s in (-1, 1):
                self.bolt(28*s, 33, 2.6)
            self.arc(0, 0, 53, "ffffff56", 2.5, 3.55, 4.32)

    def reservoir(self):
        with self.at(115, 339):
            self.box(-38, -87, 81, 173, 22, "010b14ab")
            for s in (-1, 1):
                x = 32*s
                self.box(x-5, -64, 10, 125, 4, linear(x-5, 0, x+5, 0, STEEL))
                self.box(x-7, -11, 14, 21, 4, linear(x-7, 0, x+7, 0, BRASS))
                self.bolt(x, -1)
            self.box(-25, -60, 50, 117, 4, linear(-25, 0, 25, 0, "082026 247979 154f58 04262d 6a9896"))
            self.box(-23, -47, 46, 104, 4, linear(-23, 0, 23, 0, "07877b 6bffdb 2bcebb 0f9b94 076465"))
            self.oval(0, -47, 23, 4.5, "9bffdf")
            self.box(-17, -59, 5, 118, 2, "edffdd8b")
            self.box(-10, -53, 2, 61, 1, "edffdd86")
            for i in range(-5, 6):
                self.poly([(10 if i % 2 else 14, 9*i), (22, 9*i)], "eaffcf", 1.8)
            for s in (-1, 1):
                with self.at(a=pi if s < 0 else 0):
                    for y, w, h in [(52, 59, 10), (62, 80, 14), (75, 64, 8)]:
                        self.box(-w/2, y, w, h, 3, "221619", 3)
                        self.box(-w/2, y, w, h, 3, linear(-w/2, 0, w/2, 0, BRASS))
                        self.poly([(-w/2+2, y+1), (w/2-2, y+1)], "fff1bc", 1.2)
                    for i in range(-6, 7):
                        self.poly([(5*i, 65), (5*i, 72)], "3d231799", 1.5)

    def socket(self):
        self.arc(2, 7, 112, sun(2, 7, 112, "04101ce0 04101ce0 03111bca 06111900"))
        self.arc(0, 0, 99, linear(0, -99, 0, 99, "040c15 0d1d24 508180"))
        self.arc(0, 0, 96, linear(-36, -96, 48, 96, "7d9c90 27424c 070f1a"))
        self.arc(0, 0, 94.2, "13232b")
        for i in range(56):
            with self.at(a=tau*i/56):
                self.poly([(88, 0), (93, 0)], "bbd6bd82" if i % 2 else "f2c079bf", 1.4)
        self.arc(0, 0, 86, "060e16")
        self.arc(0, 0, 86, "c0915f", 1.4)
        for i in range(4):
            a = i*pi/2
            self.bolt(91*cos(a), 91*sin(a), 3.7)

    def span(self, x, y, dx, dy):
        # Same polished couplings on the fixed lines and all turning pipes.
        with self.at(x, y, pi/4 if dy>0 else -pi/4):
            d = dx*sqrt(2)
            self.box(-2, -22, d+5, 48, 3, "02111da9")
            self.box(0, -19, d, 38, 2, linear(0, -19, 0, 19, BRASS))
            self.box(0, -11.6, d, 23.2, 1, "291916")
            self.box(0, -9.3, d, 18.6, 1, linear(0, -9.3, 0, 9.3, "244958 759597 406070 1d333c"))
            for u in (5, d-5):
                for s in (-1, 1):
                    self.box(u-4.8, 16*s-7.8, 10, 15.6, 1, "3b2017", 2)
                    self.box(u-4.8, 16*s-7.8, 10, 15.6, 1, linear(0, 16*s-8, 0, 16*s+8, BRASS))
            self.poly([(d*.5-4, -6), (d*.5+3, 0), (d*.5-4, 6)], "f5efc1", 3.3)

    def bell(self):
        with self.at(*JAR):
            self.box(-106, -135, 213, 317, 105, "03121ccb")
            for k, col in [
                (0, brass(133)), (3, linear(-102, 0, 102, 0, BRASS)), (8, "473123"),
                (10, "eab35e"), (13, "171e24"), (16, sun(0, 86, 231, "48887a 17505a 0b2636 040f23"))
            ]:
                r = 105-k
                self.box(-r, -139+k, 2*r, 319-2*k, r, col)
            for i in range(24):
                a = tau*i/24
                if sin(a) > 0:
                    continue
                with self.at(0, -34, a):
                    self.poly([(82 if i % 2 else 77, 0), (87, 0)], "c6d5af5e", 1.3)
            for i in range(86):
                x, y = self.rng.uniform(-82, 82), self.rng.uniform(-109, 95)
                if y > -34 or x*x+(y+34)**2 < 79**2:
                    self.arc(x, y, self.rng.uniform(.36, 1.09), "ffe7a37d")
            self.oval(0, 93, 90, 17, "07141d")
            self.oval(0, 94, 77, 13, "b37639")
            self.oval(0, 93, 75, 12, "183238")
            self.oval(0, 93, 68, 10, "061624")
            # A raised spindle supports the base of the working model.
            self.oval(0, 93, 51, 8, linear(-1, 0, 1, 0, BRASS))
            self.oval(0, 90, 45, 7, linear(-1, 0, 1, 0, STEEL))
            self.box(-39, 82, 78, 10, 1, linear(-39, 0, 39, 0, BRASS))
            self.oval(0, 82, 49, 8, "132325")
            for side in (-1, 1):
                self.oval(61*side, 93, 2.7, 1.1, "f2cd76")
            # The plinth is also the lower limit of the cloche.
            for y, w, h, stripe in [(107, 204, 10, BRASS), (117, 216, 13, BRASS),
                                    (130, 194, 42, STEEL), (172, 205, 11, BRASS), (183, 188, 6, STEEL)]:
                self.box(-w/2, y, w, h, 4, NIGHT, 4)
                self.box(-w/2, y, w, h, 4, linear(-w/2, 0, w/2, 0, stripe))
                self.poly([(-w/2+4, y+1), (w/2-4, y+1)], "fff1c8bd", 1.5)
            for s in (-1, 1):
                for i in range(9):
                    self.poly([((41+i*5)*s, 134), ((41+i*5)*s, 168)], "2018197f", 1.2)
                self.bolt(88*s, 151, 4.5)
            with self.at(0, 151):
                self.bezel(35)

    def body(self):
        self.c.translate(0, -62)
        self.housing()
        self.vents(267, 129)
        self.vents(427, 403, True)
        self.vents(587, 129)
        for p in DIALS:
            with self.at(*p):
                self.socket()
        for start, end in zip((SOURCE,)+DIALS, DIALS+((701, 229),)):
            front = 66 if start == SOURCE else 82
            back = 82 if end in DIALS else 0
            direction = 1 if end[1] > start[1] else -1
            span = end[0]-start[0]-(front+back)/sqrt(2)
            self.span(start[0]+front/sqrt(2), start[1]+direction*front/sqrt(2), span, direction*span)
        self.reservoir()
        self.gauge()
        self.bell()

    def elbow(self, quarter):
        # Bake the brass in four orientations so the light on a resting
        # fitting always falls from the workshop window at upper left.
        self.arc(0, 2, 83, "020910")
        self.arc(0, 0, 81, brass(81))
        self.arc(0, 0, 79, linear(-68, -28, 71, 47, BRASS))
        for i in range(52):
            with self.at(a=tau*i/52):
                self.poly([(73, 0), (79, 0)], "45231eac", 2.7)
                self.poly([(73, 1.7), (79, 1.7)], "fff4c584", .9)
        self.arc(0, 0, 74, "f8c173")
        self.arc(0, 0, 72.5, "592b1c")
        self.arc(0, 0, 71, sun(-21, -57, 131, "38788a 205160 193447 0c2131"))
        self.arc(0, 0, 69, "0a2032d4", 2.1)
        self.arc(0, 0, 64, "f5c57190", 1.2)
        self.arc(0, 0, 57, "0e2936", 1.2)
        self.arc(0, 0, 56, "6eb3ad6e", 1)
        with self.at(a=quarter*pi/2):
            for s in (-1, 1):
                self.bolt(57*s, 9, 4.3)
                self.bolt(36*s, 44, 3.6)
                self.poly([(23*s, 28), (38*s, 28), (43*s, 23)], "e2b16a97", 1.3)
            self.c.save()
            self.c.arc(0, 0, 82.5, 0, tau)
            self.c.clip()
            radius = 29
            ends = 83/sqrt(2)
            path = [(-ends, -ends)]
            for i in range(41):
                a = radians(135-90*i/40)
                path.append((radius*cos(a), radius*(sin(a)-sqrt(2))))
            path.append((ends, -ends))
            # Light across the polished curve is painted along its normals.
            self.poly(path, "05121c8d", 57)
            self.poly(path, "06111ae2", 49)
            self.poly(path, "3c201c", 45)
            for offset, tint in [(-1, "f6bc64"), (1, "995226")]:
                rail = [(-ends-offset*14, -ends+offset*14)]
                for i in range(41):
                    a = radians(135-90*i/40)
                    r = radius+offset*19.8
                    rail.append((r*cos(a), r*sin(a)-sqrt(2)*radius))
                rail.append((ends+offset*14, -ends+offset*14))
                self.poly(rail, tint, 4.1)
                self.poly(rail, "ffe7ae", 1.1)
            self.poly(path, "cd8645", 36)
            self.poly(path, "ffd889", 31)
            self.poly(path, "854826", 26)
            self.poly(path, "40251c", 24)
            self.poly(path, "1a2b37", 20)
            self.poly(path, "557080", 16)
            self.poly(path, "8da3a1", 11)
            self.poly(path, "bbc6af", 4)
            for s in (-1, 1):
                # Slide-on ferrules with two grooved ends.
                a = s*pi/4
                with self.at(a=a):
                    pitch = BRASS if cos(quarter*pi/2+a+.6) > 0 else " ".join(BRASS.split()[::-1])
                    for d, w, h in ((-79, 48, 9), (-69, 44, 11), (-59, 50, 6)):
                        for side in (-1, 1):
                            y = -w*.5 if side < 0 else 9
                            self.box(y, d, w*.5-9, h, 1, "30191b", 2)
                            self.box(y, d, w*.5-9, h, 1, linear(-w/2, 0, w/2, 0, pitch))
                            self.poly([(y+1, d+1), (y+w*.5-10, d+1)], "ffe59f99", .8)
            self.c.restore()
            with self.at(0, 37):
                self.arc(0, 3, 23, "01131fb8")
                self.arc(0, 0, 22, linear(-21, -17, 19, 15, BRASS))
                self.arc(0, 0, 20, "47251c")
                self.arc(0, 0, 18.5, sun(-5, -8, 29, "f99f53 c0562c 873017 591f1e"))
                self.arc(0, 0, 16.8, "ffbd75ad", 1)
                self.arc(0, 0, 10, "fff9d8", 3.5, .94, 5.85)
                self.poly([(2, -6), (11, 3), (15, -9)], "fff9d8")

    def focus(self):
        for side in range(2):
            with self.at(a=side*pi):
                for i, w in enumerate((14, 9, 6, 3.5)):
                    self.arc(0, 0, 94, ["ec971222", "ff981c41", "b55023", "ffde71"][i],
                             w, -.45, .45)
                self.poly([(98, -11), (87, 0), (98, 11)], "633523", 5)
                self.poly([(99, -10), (87, 0), (99, 10)], "fff6b2")
                self.arc(0, 0, 94, "ffb83c", 4.2, 1.11, 2.035)
                self.arc(0, 0, 94, "fff3ac", 2.2, 1.11, 2.035)

    def needle(self):
        self.poly([(-16, 6), (21, 4), (50, 2), (21, 0), (-16, -2)], "53412291")
        self.poly([(-15, 4), (49, 0), (-15, -4)], "7c231e", 1.5)
        self.poly([(-15, 4), (49, 0), (-15, -4)], "d1391f")
        self.poly([(-14, -3), (43, 0)], "ff8446", 1.3)
        self.arc(0, 0, 9, NIGHT)
        self.arc(0, 0, 7, linear(-3, -7, 3, 7, BRASS))
        self.arc(0, 0, 4, "202d33")

    def glass(self):
        # A thin front film over the actual 3D miniature.
        c = self.c
        c.move_to(-89, 108)
        c.line_to(-89, -34)
        c.arc(0, -34, 89, pi, tau)
        c.line_to(89, 108)
        c.close_path()
        c.clip()
        self.box(-89, -124, 178, 234, 0, linear(-88, 0, 88, 0,
                 "9ae5e871 e1f7f615 b9f2fd00 dbffff00 b3ffef00 cbfff600 77bad566"))
        self.arc(0, -34, 84, "fbfbdac4", 2, 3.15, 4.22)
        self.arc(0, -34, 78, "fdfff58c", 6.8, 3.52, 4.05)
        self.arc(0, -34, 78, "fff6c87d", 4.5, 4.19, 4.32)
        self.box(-83, -30, 3, 93, 1.5, "b3ebeb74")
        self.box(-78, -14, 1, 79, .5, "f1ffe558")
        self.box(81, -32, 2, 115, 1, "fffffa69")
        self.poly([(-88, -13), (-19, -123), (12, -123), (-88, 16)], "dfffec14")
        self.poly([(-88, 36), (19, -123), (21, -123), (-88, 42)], "f7ffc914")

    def symbols(self):
        ivory = "fff2b2"
        # Leaf, droplet, moving air, flame, star and lifting hook.
        with self.at(444, 356):
            for s in (-1, 1):
                self.poly([(0, 4), (1*s, -8), (7*s, -13), (17*s, -15),
                           (16*s, -5), (10*s, 2)], "95df94")
                self.poly([(0, 4), (12*s, -9)], "185954", 2)
            self.poly([(0, -2), (0, 13)], ivory, 3)
        with self.at(500, 356):
            self.poly([(0, -17), (10, -1), (11, 5), (8, 12), (0, 15), (-8, 12),
                       (-11, 5), (-10, -1)], "6ce3ff")
            self.arc(1, 5, 7, "eeffff", 2, 1.82, 3.4)
        with self.at(556, 356):
            for i, (x, y, s) in enumerate(((3, -5, -1), (12, 1, -1), (6, 7, 1))):
                self.poly([(-12-i*2, y), (x, y)], ivory, 3)
                with self.at(x, y+4*s):
                    self.c.scale(1, -s)
                    self.arc(0, 0, 4, ivory, 3, -2.46, pi/2)
        with self.at(612, 356):
            self.poly([(-8, 13), (-13, 6), (-12, -5), (-7, -2), (-2, -11), (-2, -19),
                       (6, -10), (8, 0), (12, -5), (13, 6), (9, 12), (2, 16)], "ff8941")
            self.poly([(-4, 12), (-6, 7), (3, -4), (4, 5), (7, 7), (4, 13), (0, 16)], ivory)
        with self.at(668, 356):
            self.arc(0, 0, 13, "b0c0fa", 1.5)
            self.poly([(-18, 0), (-5, -4), (0, -19), (5, -4), (18, 0), (5, 4),
                       (0, 19), (-5, 4)], ivory)
            self.arc(0, 0, 3.4, "4e667b")
        with self.at(724, 356):
            self.arc(1, -11, 5, ivory, 4)
            self.poly([(1, -5), (1, 0), (8, 6)], ivory, 4)
            self.arc(0, 6, 8, ivory, 4, 0, pi)
            self.poly([(-8, 6), (-11, 0)], ivory, 4)

    def parts(self):
        for i in range(4):
            with self.at(96+192*i, 96):
                self.elbow(i)
        with self.at(104, 328):
            self.glass()
        with self.at(312, 296):
            self.focus()
        with self.at(480, 256):
            self.needle()
        with self.at(576, 224):
            self.arc(0, 0, 19.7, "07403b")
            self.arc(0, 0, 18.2, sun(-6, -12, 30, "55f2bb 08b191 047267"))
            self.arc(0, 0, 17.7, "93ffdf", 1)
            self.poly([(-10, 0), (-3, 7), (10, -7)], "f6ffdf", 4.5)
        self.symbols()
        self.arc(448, 416, 32, sun(448, 416, 31, "ffffffff ffffff95 ffffff46 ffffff17 ffffff00"))
        # Response of each drive in the cloche, in the same order as its seal.
        for k in range(6):
            with self.at(504+40*k, 416):
                if k == 0:
                    self.poly([(-11, -8), (2, -8), (8, -3), (9, 8), (-3, 6), (-8, 1)], "bfff91")
                    self.poly([(-5, -4), (10, 10)], "598553", 1.98)
                if k == 1:
                    self.arc(0, 0, 8, "8cdffc9f")
                    self.arc(0, 0, 8, "c4f6ff", 1.8)
                    self.arc(-3, -3, 2.3, "ffffff")
                if k == 2:
                    self.c.move_to(-16, 3)
                    self.c.curve_to(-4, 6, 1, -8, 16, -4)
                    self.finish("fffbd2", 3.1)
                if k == 3:
                    self.poly([(-4, 3), (0, -11), (5, 2), (1, 9)], "ff9c29")
                    self.arc(0, 4, 3.2, "fffac1")
                if k == 4:
                    self.poly([(-13, 0), (-3, -3), (0, -15), (3, -3), (13, 0),
                               (3, 3), (0, 15), (-3, 3)], "fff9cf")
                if k == 5:
                    self.poly([(-8, 4), (0, -4), (8, 4)], "ffeaa6", 3.7)


def strike(folder):
    folder.mkdir(parents=True, exist_ok=True)
    case = Plate(960, 416)
    case.body()
    case.sheet.write_to_png(str(folder/"case.png"))
    parts = Plate(768, 448)
    parts.parts()
    parts.sheet.write_to_png(str(folder/"fittings.png"))


if __name__ == "__main__":
    strike(Path(sys.argv[1]))
