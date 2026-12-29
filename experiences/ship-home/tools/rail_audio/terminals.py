# SPDX-License-Identifier: GPL-3.0-or-later
"""A family of guide structures, couplers and air brakes on the Outbound lines."""
import numpy as np

from studio import Room, body, cycle, ramp, swell, times


# Local clearances of the two locking jaws, exhaust throat and pitch of the shoes.
FAMILIES = {
    "wood": (.103, 476., .88),
    "iron": (.064, 357., .76),
    "water": (.152, 592., 1.04),
    "glass": (.081, 770., 1.23),
}


def coupling(room, family, at, opening):
    """Moving parts carried in the two stops, heard through the floor."""
    gap, throat, tone = FAMILIES[family]
    side = -.55 if opening else .55
    for j in range(2):
        room.knock(at+j*gap, family, .82-.26*j, side, 1.-.113*j, .26 if opening else .37)
        side *= -1.
    if family == "wood":
        # A flexing block, followed by two off-centre knocks of a dowel.
        room.rub(at-.082, .296, .16, -.54, rate=.77)
        room.knock(at+.185, "wood", .32, -.19, 1.49, .31)
        room.knock(at+.212, "wood", .19, .29, 1.46, .25)
    elif family == "iron":
        # The pawl rides the teeth of the rack.
        for i, d in enumerate((.019, .054, .097, .149, .218)):
            room.knock(at+d, "brass", .33-.041*i, .38, .82+.045*i, .36)
        room.valve(at+.026, .57, .105, -.66, throat)
    elif family == "water":
        # Return pressure surges back down a pair of pipes.
        room.valve(at-.121, .462, .192, .48, throat*.57, opening)
        for i in range(2):
            t = times(.29)
            pulse = (cycle((141.+82.*np.exp(-16.*t))*(1.+.51*i))
                     + .37*room.wind(t, 202, 401))
            room.put(at+.096*i, pulse*np.exp(-13.*t)*ramp(t, 0., .022), .51, -.22+.51*i)
    else:
        # A flexible seal seats against a lightly mounted second pane.
        room.knock(at+.112, "glass", .29, -.64, .853, .56)
        room.valve(at-.14, .471, .16, .38, throat*tone, True)
        room.rub(at+.002, .202, .076, -.32, True, 1.18)


def cast_off(key, family):
    room = Room(key, 2.32)
    _, tube, tone = FAMILIES[family]
    # First the pilot valve and both sliding leaves. Their rubber lips meet
    # just before the coupler comes off the pads.
    room.knock(.022, "brass", .34, .61, .81)
    room.knock(.065, "deck", .47, .44, 1.19)
    room.valve(.052, .49, .14, .67, tube)
    room.valve(.087, .582, .124, -.49, tube*.77, True)
    room.rub(.132, .382, .122, .46, rate=tone*1.31)
    room.rub(.17, .371, .139, -.53, rate=tone)
    room.knock(.449, "deck", .67, -.18, 1.48, .88)
    room.knock(.478, "deck", .73, .11, 1.02, .79)
    room.knock(.516, "brass", .39, .08, .89, .29)
    room.knock(.673, "deck", 1.06, -.12, .83, .45)
    coupling(room, family, .702, True)
    room.valve(.742, 1.312, .105, -.24, tube*.83)
    room.valve(.904, .732, .052, .61, tube*1.76)
    # The released shoe settles on its travel stop, behind the first mast.
    room.rub(1.307, .524, .066, .27, rate=.71*tone)
    room.knock(1.578, "deck", .276, .19, .93)
    room.knock(1.62, family, .168, .41, .936)
    return room.print_take(-15.5)


def berth(key, family):
    room = Room(key, 4.9)
    _, tube, tone = FAMILIES[family]
    t = room.t
    # The bows on the two brake shoes are independently suspended. A
    # slightly tilted rail lets air in at a different time on each side.
    for side in (-1., 1.):
        p = (.027*side+t)/4.9
        speed = ramp(p, .864, .073)
        flutter = room.flutter(t, 6.4)
        wheel = (tone*(144.+224.*speed+9.*flutter)+3.*side)
        grain = room.wind(t, 238., 2280.)
        clatter = cycle(wheel)*(.68+.28*room.flutter(t, 21.))
        bow = cycle(wheel*2.768+7.)*(.34+.22*room.flutter(t, 15.))
        rust = grain + .41*body(grain, 757.*tone, 7.8)
        weight = swell(p, .015, .29, .566, .844)*(1.+.31*flutter)
        room.put(0., (clatter+bow+.68*rust)*weight, .063, side*.52)
        room.put(0., room.wind(t, 96., 450.)*weight, .078, side*.35)
    room.valve(.302, 1.648, .076, .31, tube*.796, True)
    room.rub(.517, .488, .081, -.46, rate=tone*.87)
    room.knock(.857, family, .205, -.41, .869)
    room.knock(.896, "deck", .302, -.34, 1.22)
    room.rub(1.47, .743, .049, .61, rate=tone*1.2)
    room.valve(1.948, 1.566, .139, -.43, tube)
    room.knock(2.043, "deck", .322, -.19)
    room.knock(2.165, family, .213, .46, 1.04)
    # Opposite the accelerating door, the return valve takes two breaths
    # as the mass rocks forward and back. The final detent has a full tail.
    room.valve(2.638, 1.2, .074, .51, 1.42*tube, True)
    room.rub(3.031, .533, .076, -.58, rate=tone*.98)
    room.knock(3.628, "deck", .383, -.31, .91)
    room.rub(3.644, .652, .116, .425, rate=tone*.74)
    room.valve(3.764, .744, .151, .467, tube*1.321)
    room.knock(4.019, "wood", .32, .548, .814)
    room.valve(4.091, .638, .12, -.51, tube*.75, True)
    room.knock(4.258, "brass", .37, .47, 1.12)
    coupling(room, family, 4.327, False)
    room.knock(4.374, "deck", 1.17, -.07, .86, .42)
    room.knock(4.487, "deck", .421, -.39, 1.28, .59)
    room.knock(4.559, "brass", .42, -.25, .742, .29)
    room.knock(4.595, family, .211, -.29, 1.14, .61)
    return room.print_take(-15.1)


def mast(key, family, vane):
    """A pressure wake picked up by the cabin skin. Zero range is 380 ms."""
    room = Room(key, .984)
    t = room.t
    d = t-.38
    _, throat, tone = FAMILIES[family]
    width = .067 if vane else .089
    approach = d / np.sqrt(d*d + width*width)
    field = 1./(1.+(d/width)**2)
    # Air initially meets the high, narrow face. The return scatters
    # through the hollow shaft, then the damper catches in the window.
    hiss = room.wind(t, 1020., 5480.)
    gust = room.wind(t, 97., 485.) + .64*room.wind(t, 302., 937.)
    air = gust*(1.+.21*room.flutter(t, 31.))+.54*hiss*(.78-.51*approach)
    room.put(0., air*field**.69, .74)
    rate = (1.-.282*approach)*tone*(1. if vane else .84)
    whistle = cycle(286.*rate) + .37*cycle(515.*rate)+.176*cycle(897.*rate)
    room.put(0., whistle*field**.64*(1.+.28*room.flutter(t, 15.)), .47)
    room.put(0., room.wind(t, 64., 178.)*field**1.6, .65)
    room.knock(.364, "deck", .55, pitch=.91, felt=.82)
    room.knock(.385, family, .61, pitch=1.24 if vane else .886, felt=.69)
    room.valve(.398, .381, .152, .0, throat)
    return room.print_take(-16.2, mono=True, room=.073)
