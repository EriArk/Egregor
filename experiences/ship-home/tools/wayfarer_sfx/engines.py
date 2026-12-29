# SPDX-License-Identifier: GPL-3.0-or-later
"""Pressure hull, two induction drives, shift field and gravity shoes."""
import numpy as np

from synth import TAU


def hull(s):
    # Remote pumps carried by a much larger volume of circulating air.
    breath = 1 + .16 * s.drift(.72) + .065 * s.drift(3.6)
    s.air(46, 125, .34)
    s.rotor(67 + .55 * s.drift(1), .18, 4, core=.7)
    s.rotor(139 + 1.7 * s.drift(2), .24 * breath, 8, -.19)
    s.air(144, 380, .36 * breath, .39)
    s.air(470, 930, .14, .72)
    s.air(1040, 3650, (.07 + .022 * s.drift(.38)), .79)
    s.rotor(335 + 16 * s.drift(.3), .07, 25, .42)


def port(s):
    # Open terminal, distant gantry, air escaping on the far side of the wall.
    s.air(50, 135, .46)
    s.air(170, 460, .38, .66)
    s.air(600, 1850, .23, .84)
    s.air(2150, 3700, .075, .77)
    phase = s.curve(3, 0, 6, 1, 7.4, .6, 10, 0)
    s.rotor(115 + 73 * phase, .33 * phase, 12, -.47 + .72 * phase)
    s.rotor(471 + 88 * phase, .12 * phase, 24, .51)
    s.add(s.curve(10, 0, 11.2, .13, 14.8, 0) * s.noise(980, 4900), -.52)


def vent(s):
    # A small centrifugal fan. Leave the brightest octave to airlock transients.
    s.air(120, 390, .35)
    s.air(420, 1360, .55 + .048 * s.drift(3))
    s.air(1600, 5100, .22 + .05 * s.drift(.87))
    s.rotor(184 + 3 * s.drift(3), .21, 11, core=.46)
    s.rotor(671 + 8 * s.drift(2), .16, 18)


def drives(s, load=False):
    # Unbalanced counter-rotating shafts. In the higher regime the nozzle
    # breaks up into small packets while the foundation stays coherent.
    rate = 37.7 if load else 27.6
    rpm = rate * (1 + .017 * s.drift(1.2) + .005 * s.drift(8))
    breath = 1 + .13 * s.drift(.66) + .11 * s.drift(2.4)
    blade = np.sin(TAU * s.t * (18.5 if load else 11.4) + .92 * s.drift(4.6))
    flutter = 1 + (.17 if load else .09) * blade + .12 * s.drift(31)
    s.air(41, 101, .42 * breath)
    for side in (-1, 1):
        turn = rpm * (1 + .009 * side) + .27 * s.drift(2.7)
        s.rotor(turn * 2, .24, 4, .22 * side, .91)
        s.rotor(turn * 3.03, .28 * breath, 6, .31 * side, .75)
        s.rotor(turn * 6.1, .18 * flutter, 15, .51 * side, .56)
        s.rotor(turn * 10.4, (.15 if load else .064) * flutter, 18, .55 * side)
    s.air(118, 323, (.46 if load else .28) * flutter, .34)
    s.air(320, 1080, (.26 if load else .12) * flutter * breath, .54)
    s.air(1300, 4450, (.11 if load else .052) * flutter, .61)
    if load:
        s.rotor(rpm * 18.7, .15 * breath, 38, -.24)
        s.air(2180, 6700, .048 * (1 + .5 * s.drift(9)), .72)


def flyby(s):
    # Mono. The existing sensor mixer pans this and handles relative velocity.
    s.air(59, 168, .41)
    s.air(195, 480, .33)
    s.air(615, 2350, .24 * (1 + .13 * s.drift(8)))
    s.rotor(123 + 4 * s.drift(.7), .35, 6, core=.8)
    s.rotor(286 + 9 * s.drift(1), .25, 15)
    s.rotor(712 + 28 * s.drift(.7), .15, 30)


def field(s):
    # The field can be maintained indefinitely while the next sector loads.
    breath = 1 + .24 * s.drift(.8)
    s.air(43, 91, .38)
    s.air(165, 320, .25 * breath, .42)
    s.air(640, 2060, .13 * breath, .86)
    for side in (-1, 1):
        offset = 1 + .016 * side + .02 * s.drift(.58)
        s.rotor(93 * offset, .24, 5, .3 * side, .69)
        s.rotor(189 * offset, .18, 7, .5 * side, .5)
        s.rotor(476 * offset, .11, 11, .58 * side, .35)
        s.rotor(949 * offset, .072 * breath, 21, .65 * side)
    s.air(2200, 6100, .061 + .035 * s.drift(.5), .65)


def launch(s):
    # Release opposed catches, start lift jets and go light on the shoes.
    s.knock(.009, 185, .63, .043, -.38)
    s.knock(.062, 126, .92, .072, .4)
    s.weight(.092, 68, 1.12, .19)
    s.air(820, 5100, s.curve(0, 0, .046, .24, .31, .04, .56, 0), .53)
    flow = s.curve(.09, 0, .31, .62, .59, 1, .97, .72, 1.72, 0)
    s.air(57, 230, flow * .39)
    s.air(310, 1640, flow * .22, .56)
    s.air(1850, 6100, flow * .076, .81)
    rpm = s.curve(.1, 42, .53, 83, 1.4, 101, 1.75, 96)
    for step, level, width, pan in [(1, .42, 6, 0), (2.06, .28, 11, -.31),
                                    (3.11, .18, 16, .41), (5.32, .09, 23, -.26)]:
        s.rotor(rpm * step, flow * level, width, pan, .65)
    s.knock(.41, 223, .23, .088, -.47)
    s.knock(1.22, 133, .25, .072, .29)


def boost(s):
    # Cut-in is short enough to hand off to the real sustained thrust.
    s.knock(.006, 283, .77, .037, -.39)
    s.knock(.043, 168, .78, .061, .41)
    s.air(460, 3300, s.curve(.005, 0, .067, .43, .106, 0), .69)
    s.weight(.094, 49, 1.55, .245)
    kick = s.curve(.083, 0, .113, 1, .28, .73, .49, .39, 1.04, 0)
    kick *= 1 + .21 * s.drift(40)
    s.air(72, 310, .66 * kick, .22)
    s.air(355, 1380, .32 * kick, .74)
    s.air(1800, 7350, .14 * kick, .79)
    s.rotor(s.curve(.08, 127, .24, 249, .92, 294), .36 * kick, 13, -.21, .83)
    s.rotor(s.curve(.09, 321, .47, 614, 1.1, 520), .19 * kick, 32, .37)
    s.knock(.34, 144, .32, .12, .56)
    s.knock(.47, 204, .19, .073, -.34)


def bleed(s):
    # Dump valve for an ended boost or an interrupted charge.
    venting = s.curve(0, 0, .044, 1, .2, .53, .8, 0)
    s.air(120, 570, venting * .45, .48)
    s.air(830, 4930, venting * .21, .64)
    s.rotor(s.curve(0, 440, .65, 118), venting * .32, 31, -.28)
    s.knock(.032, 136, .54, .068, .34)
    s.knock(.328, 316, .29, .036, -.29)


def cruise(s):
    s.knock(.011, 163, .78, .055, .28)
    s.knock(.047, 218, .6, .051, -.27)
    s.weight(.12, 74, .9, .24)
    flow = s.curve(.035, 0, .2, 1, .48, .76, 1.24, 0)
    s.air(110, 385, .26 * flow)
    s.air(840, 3420, .18 * flow, .7)
    rpm = s.curve(0, 73, .27, 141, 1.15, 185)
    s.rotor(rpm, .35 * flow, 7, core=.91)
    s.rotor(rpm * 3.02, .19 * flow, 16, -.39)
    s.rotor(rpm * 3.97, .11 * flow, 23, .36)


def rise(s):
    # A continuous field winding. The actual capacitor fraction supplies
    # the crescendo and the pitch rise, including when power is intermittent.
    flux = 1 + .19 * np.sin(TAU * 5.7 * s.t + .45 * s.drift(2.2))
    s.air(51, 147, .42 * flux)
    s.air(180, 520, .22, .51)
    s.air(860, 4170, .105 * flux, .72)
    for side in [-1, 1]:
        hz = 99 + 1.1 * side + 1.4 * s.drift(2)
        s.rotor(hz, .32 * flux, 6, .24 * side, .89)
        s.rotor(2.02 * hz, .25 * flux, 9, .44 * side, .77)
        s.rotor(4.8 * hz, .13, 15, .47 * side, .61)
        s.rotor(8.2 * hz, .064 * flux, 21, .63 * side, .4)


def jump(s):
    # The local frame takes the load, then the field tears away into a wake.
    s.knock(.006, 219, .87, .073, -.38)
    s.knock(.029, 115, 1.16, .098, .45)
    s.weight(.044, 43, 1.93, .38)
    crack = s.curve(.015, 0, .037, .8, .056, .17, .073, 1, .31, .25, .64, 0)
    s.air(237, 1670, .59 * crack, .42)
    s.air(2240, 8180, .24 * crack, .68)
    wake = s.curve(.03, 0, .092, 1, .29, .71, .97, .36, 2.57, 0)
    s.air(58, 225, .57 * wake)
    s.air(570, 2280, .15 * wake, .77)
    rush = s.curve(0, 229, .23, 141, 1.02, 82, 2.54, 67)
    for ratio, gain, spread, pan in [(1, .43, 9, 0), (2.09, .31, 17, -.25),
                                     (4.07, .22, 29, .36), (7.6, .11, 46, -.53)]:
        s.rotor(rush * ratio, gain * wake, spread, pan, .56)
    for t, pan in [(.26, .52), (.33, .35), (.52, -.41), (.78, -.42)]:
        s.knock(t, 214 + t * 40, .21, .069, pan)


def arrive(s):
    # The passage opens on the actual sector reveal, never on a sample timer.
    s.weight(.031, 58, 1.43, .24)
    s.knock(.045, 154, .74, .096, .25)
    s.knock(.087, 247, .35, .08, -.38)
    rush = s.curve(0, 0, .052, .95, .35, .5, 1.47, 0)
    s.air(85, 351, .48 * rush)
    s.air(590, 2510, .19 * rush, .77)
    s.rotor(s.curve(0, 167, .52, 87), rush * .39, 8, core=.64)
    s.rotor(s.curve(0, 538, 1.1, 263), rush * .2, 19, .41)
    s.knock(.65, 371, .18, .039, -.56)
    s.knock(.723, 236, .25, .045, .41)


def approach(s):
    s.knock(.012, 242, .68, .039, -.44)
    s.knock(.059, 167, .57, .058, .39)
    travel = s.curve(.045, 0, .15, 1, .44, .82, .61, 0)
    s.rotor(s.curve(.04, 183, .22, 271, .6, 149), .43 * travel, 12, core=.78)
    s.air(221, 1140, .26 * travel, .39)
    s.air(1280, 4460, .11 * travel, .66)
    s.knock(.568, 125, .71, .05, .3)
    s.knock(.607, 275, .33, .04, -.34)


def touch(s):
    # Four supports lean onto the pad. No latch until the berth is confirmed.
    s.weight(.012, 57, 1.34, .18)
    for t, hz, pan in [(.006, 98, -.38), (.021, 123, .39), (.046, 143, -.43), (.067, 97, .49)]:
        s.knock(t, hz, .59, .089, pan, .23)
    pad = s.curve(0, 0, .04, 1, .23, .25, .63, 0)
    s.air(74, 320, .51 * pad)
    s.air(470, 2110, .18 * pad, .43)


def moor(s):
    s.knock(.007, 151, .91, .08, -.35)
    s.knock(.064, 128, .74, .069, .42)
    s.knock(.11, 271, .41, .044, .34)
    s.weight(.057, 84, .65, .153)
    valve = s.curve(.08, 0, .139, .19, .24, .12, .91, 0)
    s.air(340, 1290, valve, .55)
    s.air(1430, 5100, .48 * valve, .77)
    s.rotor(s.curve(.03, 259, .94, 73), valve * 1.4, 13, -.33)
    s.knock(.387, 228, .24, .062, -.36)
    s.knock(.435, 341, .19, .043, -.31)
