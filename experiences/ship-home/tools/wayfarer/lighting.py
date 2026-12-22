# SPDX-License-Identifier: GPL-3.0-or-later
"""Place the fixed assemblies in one trace for bounce light and the deck.

Neither the movable furniture nor the passenger roster is part of this
field. Their contact must move and disappear with the items in the save.
"""
from joinery import *
import aquarium
import berth
import bridge
import console
import galley
import saloon
import wardrobe
import workshop


def mounted(build,p,a=0.,s=1.):
    with place(p,tuple(scale(axis,s) for axis in yaw(a))):
        build()


def cabin():
    cyl((0,-.074,.6),(0,-.027,.6),6.12,'885037',WOOD,64)
    mounted(berth.build,(0,0,5.67),pi)
    mounted(wardrobe.build,(2.45,0,3.95),-2.6,.85)
    mounted(aquarium.build,(4.76,0,1.68),-1.83)
    mounted(galley.build,(-4.11,0,3.34),2.22,.76)
    mounted(workshop.build,(-4.88,0,1.35),1.74)
    for side in (-1,1):
        mounted(lambda:saloon.build(side<0),(side*4.08,0,-1.76),.38 if side>0 else pi-.38)
        mounted(bridge.rack,(1.23*side,0,-3.46),-side*.28)
    mounted(bridge.coaming,(0,0,-4.59))
    mounted(console.body,(0,0,-1.52))
    with place((0,.10,-4.12)):
        bridge.base()
        bridge.runner()
        bridge.grip_pods()
        bridge.seat()
        for side in (-1,1):bridge.arm(side)
