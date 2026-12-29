# SPDX-License-Identifier: GPL-3.0-or-later
"""Bosun's short signal staff, six cuts of sailcloth and a deck cradle.

Metres, Y up. The hand holds the origin, with the free edge of the cloth
to the traveller's right (-X). All hardware is rigid relative to that grip.
"""
from math import cos, pi, sin, tau
from pathlib import Path
import sys

from bake import bake
from colours import colours
import kit as k

JOBS = ["botanist", "fitter", "cartographer", "baker", "courier", "astronomer"]
HIDE, TAR, BRASS, SLATE = "913c27", "332337", "ffbf55", "1a3854"
OAK, SEAL, CHALK, RED = "ca8040", "158784", "fff2be", "e8532f"


def cloth(job):
    # The first half, with the illustrated device, is always rectangular.
    # Each trade has its own fly, from a shell edge to a split comet.
    m = k.meshes[k.FLAG]
    previous = []
    for i in range(16):
        u = i/15
        row = []
        for j in range(13):
            v = j/12
            bow = 1-abs(2*v-1)
            tuck = [(.5+.5*cos(6*pi*v))*.11, .24*bow, .23*(1-bow),
                    (.5+.5*cos(8*pi*v))*.085, .12*bow+.14*v, .32*bow][job]
            fly = u - max(0, (u-.67)/.33)*tuck
            y = .269-.146*v-.009*fly*fly
            p = (-.007-.228*fly, y, .0)
            row.append(m.vertex(p, k.Z, "ffffff", 1-fly, v))
        if previous:
            m.connect(previous, row)
        previous = row


def staff(job):
    # Turned teak with a dark hide grip and a wire keeper at the butt.
    k.turn(k.O, [(-.093,.012),(-.075,.014),(.054,.013),(.083,.010),
                 (.271,.008),(.283,.011)], OAK, k.WOOD, 10)
    k.cyl((0,-.062,0), (0,.061,0), .015, TAR, k.ENAMEL, 10)
    for y in (-.071, .057, .111, .269):
        k.turn((0,y,0), [(0,.016),(.005,.018),(.012,.014)], BRASS, k.ALLOY, 10)
    for i in range(10):
        a = tau*i/10
        with k.place(k.O, k.yaw(a)):
            k.beam((0,-.057,.014), (.005,.057,.014), .003, .002, HIDE, k.WOOD, 0)
    with k.place((0,-.101,0), k.pitch(pi/2)):
        k.hoop(k.O, .015, .003, BRASS, k.ALLOY, 10, 5)
    # A little storm light sheltered by three ribs above the head binding.
    k.turn((0,.281,0), [(0,.013),(.009,.021),(.035,.019),(.044,.011)], CHALK, k.LIGHT, 10)
    k.turn((0,.318,0), [(0,.024),(.004,.024),(.005,.018),(.017,.009),(.024,.005)], SLATE, k.ENAMEL, 10)
    for j in range(3):
        with k.place(k.O, k.yaw(tau*j/3)):
            k.tube([(0,.28,.012), (.0,.291,.022), (.0,.318,.022)], .0024, BRASS, k.ALLOY, 5)
    k.ell((0,.342,0), (.008,)*3, BRASS, k.ALLOY, 8, 4)
    # A sewn sleeve and three brass toggles physically attach the flag.
    k.cyl((0,.123,0), (0,.269,0), .011, CHALK, k.CANVAS, 8)
    for y in (.143, .196, .249):
        k.hoop((0,y,0), .012, .0025, BRASS, k.ALLOY, 8, 4)
        k.cyl((-.003,y,.011), (-.024,y,.003), .002, RED, k.CORD, 5)
    cloth(job)


def cradle():
    # Slatted low crate used as a dry rest for the actual travel bag.
    # The board tops and nonslip patches finish at 154 mm.
    for sign in k.SIDES:
        x = .135*sign
        k.rounded((x,.016,0), (.051,.032,.184), TAR, k.CORD, .012, .004, 2)
        k.box((x,.074,0), (.041,.098,.16), HIDE, k.WOOD, .005)
        for z in (-.085, .085):
            k.box((x,.08,z), (.047,.111,.016), SEAL, k.ENAMEL, .004)
            for y in (.041,.104):
                k.face((x,y,z), (0,0,1 if z>0 else -1), .009, BRASS, k.ALLOY, 7, .011)
    k.rounded((0,.119,0),(.338,.026,.203), SLATE, k.ENAMEL, .012, .005, 2)
    for j in range(4):
        k.box((0,.143,(j-1.5)*.049), (.343,.022,.046), OAK, k.WOOD, .003)
    # The front of the locker is open. Carry a spare coil on its spindle.
    k.box((0,.041,0),(.271,.021,.143), SLATE, k.ENAMEL, .004)
    k.cyl((0,.047,0), (0,.114,0), .04, RED, k.ENAMEL, 9)
    for j in range(3):
        k.hoop((0,.060+j*.017,0), .06, .009, CHALK, k.CORD, 16, 5)
    k.tube([(.052,.086,.032), (.03,.087,.060), (-.078,.06,.082),
            (-.08,.06,.043)], .007, k.ROPE, k.CORD, 6)


def main(path):
    bake(path, "quay_crew_cradle", cradle)
    for job, name in enumerate(JOBS):
        bake(path, "quay_crew_"+name, staff, job)
        colours(path/(name+".rgb"), job)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
