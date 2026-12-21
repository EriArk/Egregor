# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline reflection rig. Only static equipment participates.

No cargo, vehicles, open doors, status lights or movable supports are baked
into the cabin panorama. They can change without leaving ghost images.
"""
from math import pi
from foundry import ENAMEL, LIGHT, box, cyl, place
from stock import IVORY, MINT
from shell import porthole, sector
import hangar
import locker
import plant


def rig():
    cyl((0,-.09,0),(0,-.003,0),6.30,"334349",ENAMEL,52)
    for x in (-3.05,0.,3.05):
        with place((x,0,-2.95)):
            hangar.door()
            hangar.plate()
            if x<3.:
                hangar.socket()
                with place((1.525,0,0)):hangar.reel()
    for d in (34.,109.,251.,326.):
        with sector(d*pi/180,6.26):porthole()
    for s in (-1,1):
        with sector(s*16.5*pi/180,5.92):plant.drive()
    with sector(0,6.09):plant.switchboard()
    with sector(50*pi/180,6.03):plant.fuel()
    for d in (-47,-65):
        with sector(d*pi/180,6.02):plant.core_body()
    for d,builder,factor in ((271,locker.rack,1.15),(70,locker.sockets,.82)):
        with sector(d*pi/180,6.06):
            with place((0,0,0),((factor,0,0),(0,factor,0),(0,0,factor))):
                builder()
    for z,col in ((-3.3,MINT),(3.5,IVORY)):
        box((0,2.402,z),(1.04 if z>0 else 1.61,.027,.174),col,LIGHT,.008)
