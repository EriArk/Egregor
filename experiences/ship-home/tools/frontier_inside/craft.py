# SPDX-License-Identifier: GPL-3.0-or-later
"""Each local occupation has a large machine, a working shelf and a hand sample."""
from joinery_mill import *

# Each bay has 2.34 x 2.06 m of clear top at 0.469 m. Keep the line of the
# counter open. Pivots are also stored on their moving meshes by the packer.
LEFT = (-2.388, .469, -2.89)
RIGHT = (2.388, .469, -2.89)


def display(craft, p, size=1.):
    """Use the actual district window arrangement at the indoor bench."""
    with place(p, village.uniform(size)), district_parts():
        trades.worktop(craft)


def grain_bin(p, w, d, h=.247):
    with place(p):
        board((0,.023,0),(w,.046,d),OAK)
        for s in SIDES:
            for j in range(3):
                y=(j+.5)*h/3
                board((0,y,s*d*.5),(w+.03,h/3-.011,.034),TEAK,WOOD,.004)
                board((s*w*.5,y,0),(.034,h/3-.011,d),OAK,WOOD,.004)
            for t in SIDES:
                board((s*(w*.5-.04),h*.5,t*d*.5),(.046,h+.012,.079),BARK,WOOD,.007)
                rivet((s*(w*.5-.04),h*.81,t*(d*.5+.04)),.015)
        board((0,h*.77,0),(w*.969,.048,d*.951),DARK)


def shelves(levels, tone, width=2.01, depth=.51, z=-.591):
    h = max(levels)
    for s in SIDES:
        x=s*(width*.5-.068)
        board((x,h*.5,z-.089),(.093,h+.08,depth*.574),DARK,WOOD,.016)
        beam((x,.021,z-.053),(x,h-.14,z+depth*.12),.028,.037,BRASS,ALLOY,.006)
    for y in levels:
        board((0,y-.043,z),(width,.082,depth),tone,WOOD,.013)
        board((0,y-.059,z+.5*depth),(.99*width,.016,.021),GOLD,ALLOY,.004)
        for s in SIDES:
            beam((s*(.5*width-.083),y-.224,z),(s*(.5*width-.083),y-.073,z+.206),
                 .056,.061,BRASS,ALLOY,.008)


def serving(sample):
    top((0,.014,0),(.414,.026,.264),INK,ENAMEL,.035)
    top((0,.031,0),(.404,.013,.249),GOLD,ALLOY,.038,.004)
    top((0,.041,0),(.366,.012,.218),CREAM,CANVAS,.029,.004)
    for s in SIDES:
        board((s*.19,.049,-.022),(.034,.053,.213),TEAK,WOOD,.007)
    with place((0,.048,0)):
        sample()
