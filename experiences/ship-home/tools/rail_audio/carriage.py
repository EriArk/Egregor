# SPDX-License-Identifier: GPL-3.0-or-later
"""The drive, the flexible cabin and the seats behind the observation window."""

from studio import Room, body, cycle, ramp, swell


def inductor(key):
    """Twin axle drives. Their speed comes from lane progress at playback."""
    room = Room(key, 15.38)
    t = room.t
    # The floor carries a common frame resonance between the two rotors.
    load = 1.+.098*room.flutter(t, 1.71)+.081*room.flutter(t, 7.6)
    rail = room.wind(t, 86., 394.)
    room.put(0., load*(1.2*rail+.77*body(rail, 117., 4.6)))
    for side in (-1., 1.):
        tooth = room.flutter(t, 18.)
        drift = room.flutter(t, 1.1)
        # Torque ripple and soft, wandering partials. Their narrow-band
        # energy sits below the strings and the horn in Windows in Motion.
        spin = 5.11+.063*side+.086*drift+.02*tooth
        pressure = cycle(spin)
        f = 79.4+1.19*drift+.42*tooth+.52*side+1.27*pressure
        windings = .66*cycle(f)+.39*cycle(f*2.017)+.213*cycle(f*3.813)
        flux = room.wind(t, 112., 331.)
        brush = .24*room.wind(t, 324., 1184.)+.069*room.wind(t, 1290., 3700.)
        ripple = 1.+.134*pressure+.094*cycle(spin*3.941)+.066*tooth
        room.put(0., (1.+.19*drift)*ripple*(windings+.5*flux+brush), pan=side*.62)
        # Uneven shoes and a soft second wheel. Never a metronome.
        at = .2+room.rng.uniform(.0, .92)
        while at < 15.22:
            g = room.rng.uniform(.21, .51)
            room.knock(at, "deck", g, side*.49, .79, .81)
            room.knock(at+.076, "deck", g*.57, side*.4, .89, .76)
            room.rub(at-.13, .36, .091, side*.5, rate=.83)
            at += room.rng.uniform(.691, 1.68)
    return room.print_take(-19.8, room=.089)


def saloon(key):
    room = Room(key, 15.50)
    t = room.t
    sight = swell(t, 3.95, 4.35, 6.28, 8.18)
    drive = swell(t, .18, 4.87, 10.13, 15.5)
    wind = swell(t, 2.48, 6.91, 8.07, 13.31)
    # The microphone crosses the pane near the camera cut. With the vent
    # close, the rushing upper edge of the wake briefly goes soft.
    for side in (-1., 1.):
        pressure = .96+.14*room.flutter(t, .84)+.079*room.flutter(t, 4.1)
        vent = room.wind(t, 195., 780.)+.319*room.wind(t, 990., 3820.)
        seal = room.wind(t, 228., 1281.)
        rim = .51*body(seal, 588.+side*57., 2.87)+.41*room.wind(t, 1070., 3810.)
        room.put(0., pressure*vent*(.244+.089*drive+.458*sight), pan=.756*side)
        room.put(0., (seal+rim)*pressure*wind*(1.-.74*sight), .711, .68*side)
    room.put(0., room.wind(t, 102., 325.)*(.689+.477*drive+.17*room.flutter(t, 2.)), .79)
    # Suspension takes up the changing roll. Small unsecured parts answer
    # a heavier knock a few tens of milliseconds later.
    for at, side, strength in ((.38, -.43, .71), (1.694, .613, .93), (3.133, -.66, 1.),
                               (4.176, -.41, .62), (5.41, .318, .47), (6.819, .471, .664),
                               (7.522, .69, .77), (9.565, -.63, 1.), (11.23, -.4, .83),
                               (12.566, .65, .87), (13.457, -.52, .76), (14.56, .42, .59)):
        room.rub(at-.24, .43, .423*strength, side, rate=.653)
        room.knock(at, "deck", 1.263*strength, side, .91, .89)
        room.knock(at+.034, "wood", .674*strength, side, 1.27, .69)
        room.knock(at+.103, "brass", .459*strength, side, .76, .71)
    return room.print_take(-20.1, room=.103)


def escort(key):
    """A second hull rises abeam, then falls astern for the approach."""
    room = Room(key, 7.96)
    t = room.t
    wake = swell(t, 0., 4.21, 5.45, 7.96)
    spool = 1.04-.16*ramp(t, 4.82, 7.87)+.088*ramp(t, .72, 3.61)
    tail = room.flutter(t, 1.9)
    f = (spool+.019*tail)*91.7
    y = (.33*cycle(f)+.21*cycle(f*2.61)+.12*cycle(f*4.19)
         + .84*room.wind(t, 85., 417.)+.39*room.wind(t, 461., 1301.))
    room.put(0., y*wake**.678*(1.+.169*tail+.098*room.flutter(t, 11.)))
    room.put(0., room.wind(t, 1300., 3560.)*wake**1.72, .236)
    room.valve(3.25, 1.68, .343, .0, 670., True)
    room.valve(5.44, 1.78, .37, .0, 440.)
    return room.print_take(-18.1, mono=True, room=.06)


def passenger(key, cloth):
    """A small wave, the seat next door and a change in breathing."""
    room = Room(key, 3.66)
    t = room.t
    pitch = (.86, 1.26, 1.04)[cloth]
    # The glove lifts at 4.31 s and comes back to rest at 6.95 s.
    # Two shoulders move against one another across the near pane.
    room.rub(.137, .662, .189, -.25, True, pitch)
    room.rub(.284, .28, .149, -.43, True, pitch*1.23)
    room.rub(.216, .387, .134, .39, rate=.65)
    room.knock(.455, "wood", .409, .323, .731, .852)
    room.knock(.573, "brass", .226, -.49, 1.32, .42)
    room.knock(.594, "brass", .125, -.47, 1.61, .49)
    for at in (.782, 1.082, 1.357, 1.657, 1.962):
        # A little fabric from the wrist at each change of direction.
        room.rub(at, room.rng.uniform(.116, .225), room.rng.uniform(.036, .086),
                 -.32, True, pitch)
    # Unvoiced air only. No text, sampled speech, pitches or syllables.
    air = (.68*room.wind(t, 354., 825.)+room.wind(t, 991., 1960.)
           + .36*room.wind(t, 2130., 4130.))
    breath = swell(t, .67, 1.23, 1.397, 2.284)
    room.put(0., air*breath*(1.+.19*room.flutter(t, 8.6)), .067, .314)
    if cloth == 0:  # a soft leather case slips against the bench
        room.rub(1.57, .359, .117, .39, rate=1.26)
        room.knock(1.765, "wood", .274, .41, .741, .84)
        room.knock(1.848, "brass", .157, .49, 1.03)
    elif cloth == 1:  # several thin pages fold under a thumb
        for i in range(4):
            room.rub(1.49+.079*i, .176, .098, .52, True, 1.82)
        room.knock(1.903, "wood", .212, .52, 1.188)
    else:  # three buttons brush a strap
        for i, d in enumerate((1.403, 1.481, 1.537)):
            room.knock(d, "glass", .108+.018*i, .323, 1.371+i*.13, .34)
            room.rub(d, .19, .058, .348, True, .81)
    room.rub(2.07, .537, .137, -.334, True, pitch*.92)
    room.rub(2.421, .534, .149, -.121, True, pitch)
    room.rub(2.517, .558, .076, -.374, rate=.686)
    room.knock(2.758, "wood", .391, -.394, .821, .841)
    room.knock(2.886, "deck", .355, -.365, 1.075, .91)
    return room.print_take(-16.76, room=.097)
