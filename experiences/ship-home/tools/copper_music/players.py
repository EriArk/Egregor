# SPDX-License-Identifier: GPL-3.0-or-later
"""Air, gut, copper wire and clay. No sampled instruments."""
import math

import numpy as np

from orchestra import RATE, TAU, body, envelope, noise, seconds, smooth

BORE = [(188, .53, .57), (448, .33, .74), (882, .35, .57), (1512, .26, .48)]
CHEST = [(312, .48, .64), (653, .51, .58), (1130, .3, .53), (2070, .42, .29)]
VIOL = [(176, .25, .73), (289, .24, .8), (416, .2, .55), (704, .38, .61),
        (1240, .21, .45), (2290, .52, .41)]
BRIDGE = [(163, .23, .94), (274, .37, .69), (493, .42, .58),
          (1060, .51, .34), (1962, .51, .36)]


def air_column(rng, reed, f, hold, weight, interval):
    """Closed bore in the lower register, two banks of free reeds above it."""
    connected = interval is not None and abs(interval) < 6
    attack = .043 if connected else rng.uniform(.082, .128)
    tail = min(.176 if reed else .24, .55*hold)
    t = seconds(hold + tail)
    env = envelope(t, attack, hold, tail)
    billow = np.sin(math.pi*np.minimum(t/hold, 1.))**2
    push = (.77+.23*billow) * env
    # Air accelerates into the column. The second valve lags a little on
    # a change of direction. The key itself makes a soft padded knock.
    movement = np.sin(TAU*rng.uniform(4.1, 5.04)*t + .27*np.sin(13.*t))
    turn = 5.2*interval if connected else rng.uniform(-29., -12.)
    cents = turn*np.exp(-t/(.39*attack)) + (3. if reed else 6.8)*movement*smooth((t-.13)/.31)
    cents += 1.78*np.sin(t*8.6) - 11.*smooth((t-hold)/tail)
    phase = TAU*f/RATE*np.cumsum(1. + math.log(2)/1200*cents)
    wave = np.zeros_like(t)
    shade = (.22 + .77*push*weight)**.28
    colour = np.ones_like(t)
    for i in range(1, 14):
        hz = i*f
        if hz > 9600:
            break
        if reed:
            level = (.49 + body(hz, CHEST))*i**-.97
            level *= .84 if i % 2 == 0 else 1.
            a = phase*i + rng.uniform(-.19, .19)
            tone = .68*np.sin(a) + .35*np.sin(1.0022*a+.56)*smooth(t/.063)
        else:
            level = (.69 + body(hz, BORE))*i**-.69
            # Even modes open gently above the throat. No hard register split.
            level *= 1. if i % 2 else .085 + .23*min(1., f/330.)**2
            tone = np.sin(i*phase + rng.uniform(-.58, .58))
        if 1 < i <= 9:
            colour *= shade
        wave += level * math.exp(-(hz/2650.)**1.66) * tone * colour
    breath = noise(rng, len(t), 371 if reed else 718, 2610 if reed else 3413)
    grit = (.022 if reed else .014) + (.012 if connected else .049)*np.exp(-t*16)
    wave = push*(wave + grit*breath)
    click = noise(rng, len(t), 293, 1360)*np.exp(-t*73)*smooth(t/.003)
    return wave + (.026 if connected else .049)*click


def bowed(rng, low, f, hold, weight, interval):
    """Stopped gut with a bridge notch and a moving point of bow contact."""
    tied = interval is not None and abs(interval) <= 5
    attack = min(.41*hold, .067 if tied else rng.uniform(.119, .189))
    release = .29 if low else min(.26, hold*.55)
    t = seconds(hold+release)
    movement = np.sin(TAU*t*rng.uniform(4.18, 5.31) + .36*np.sin(8.4*t))
    glide = (8.*interval if tied else -19.)*np.exp(-2.6*t/attack)
    cents = glide + movement*smooth((t-.17)/.29)*(4.8 if low else 10.5)
    cents += 2.81*np.sin(t*rng.uniform(5.62, 9.7))
    phase = TAU*f/RATE*np.cumsum(1. + cents*math.log(2)/1200)
    arc = .76 + .24*np.sin(math.pi*np.minimum(1., t/hold))
    bow = arc * envelope(t, attack, hold, release)
    distance = rng.uniform(.112, .19)
    wave = np.zeros_like(t)
    pressure = (.27+.72*bow*weight)**.18
    colour = np.ones_like(t)
    for h in range(1, 15 if low else 18):
        hz = h*f
        if hz > 9850:
            break
        passband = (.52 + body(hz*(1.87 if low else 1.), VIOL))
        gain = passband*h**(-.84 if low else -.91)
        gain *= math.exp(-(hz/(2180. if low else 3640.))**1.26)
        shade = .36 + .64*abs(np.cos(math.pi*h*(distance + .023*arc)))
        tone = np.sin(phase*h + rng.uniform(-.42, .42))
        if 1 < h <= 10:
            colour *= pressure
        wave += gain*shade*tone*colour
    rosin = noise(rng, len(t), 367 if low else 1023, 1693 if low else 4821)
    wave += (.014 if low else .022)*rosin*(1. + 1.94*np.exp(-t*18.))
    return wave * bow * (1 + .046*movement)


def cimbalom(rng, damp, f, hold, weight):
    """Leather over three displaced courses on one soundboard."""
    tail = .37 if damp else 1.18
    t = seconds(hold + tail)
    damper = envelope(t, .0061, hold, tail)
    lift = rng.uniform(.137, .213)
    velocity = 1.64 if damp else .85
    phase = TAU*f*t - .18*weight*np.exp(-49*t)
    wave = np.zeros_like(t)
    detune = rng.uniform(.00126, .00217)
    for h in range(1, 12):
        partial = h*math.sqrt((1+.000092*h*h)/(1+.000092))
        hz = f*partial
        if hz > 10600:
            break
        a = phase*partial + rng.uniform(-.36, .36)
        group = .46*np.sin(a) + .29*np.sin((1+detune)*a-.45) + .25*np.sin((1-.71*detune)*a+.58)
        contact = math.sin(math.pi*lift*h)/math.sin(math.pi*lift)
        level = (.57 + body(hz, BRIDGE))*contact*h**-1.09
        level *= math.exp(-(h-1)*(.32-.19*weight + .084*damp))
        wave += level*group*np.exp(-t*(velocity + .19*(h-1)**1.3))
    wave += .074*noise(rng, len(t), 645, 4360)*np.exp(-69*t)
    for mode, amp in ((164, .187), (269, .12), (433, .075)):
        wave += amp*np.sin(TAU*mode*t)*np.exp(-.15*mode*t)
    return wave*damper


def pot(rng, rim, f):
    # Closing the side hole changes the air column. The heel of the palm
    # reaches the body after the fingers. Keep the rim well below the lead.
    t = seconds(.63)
    bend = f*TAU*(t-.0042*np.exp(-t*52))
    wave = np.zeros_like(t)
    modes = [(1., .34 if rim else 1., 8.6), (1.88, .42, 16.),
             (2.93, .62 if rim else .19, 20.), (4.13, .23, 48.)]
    for ratio, weight, loss in modes:
        wave += weight*np.sin(ratio*bend)*np.exp(-loss*t)
    wave += .28*noise(rng, len(t), 164, 1540)*np.exp(-49*t)
    return wave*envelope(t, .005, .48, .14)


def play(rng, kind, pitch, hold, pressure, previous):
    hz = 440.*2**((pitch-69)/12)*rng.uniform(.9994, 1.0006)
    interval = None if previous is None else previous-pitch
    if kind in ("clarinet", "reed"):
        x = air_column(rng, kind == "reed", hz, hold, pressure, interval)
    elif kind in ("viol", "bass"):
        x = bowed(rng, kind == "bass", hz, hold, pressure, interval)
    elif kind in ("damped", "course"):
        x = cimbalom(rng, kind == "damped", hz, hold, pressure)
    elif kind in ("jar", "rim"):
        x = pot(rng, kind == "rim", hz)
    else:
        raise ValueError(kind)
    return x.astype(np.float32)
