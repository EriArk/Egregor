# SPDX-License-Identifier: GPL-3.0-or-later
"""Quiet life in a rock pool and a set of five related hand/foot gestures."""
import numpy as np

from strand import (CLEFT, FLINT, RATE, TAU, air, bead, body, clock, crest, drift, foam,
                    gravel, peak, pressure, put, unit, window)


def fall(rng, scale, strength):
    # Hollow pinch, jet and satellite on the return stroke. The short splash
    # comes *before* the air cavity closes. There is no sustained oscillator.
    t = clock(.22)
    lip = air(t, rng, 578, 3518) * crest(t, 0., .003, .046)
    wet = body(lip, CLEFT, 1.64*scale, .34)
    out = peak(lip)*.48 + peak(wet)*.62
    put(out, .008, bead(rng, 491*scale, 1.39), 1.24*strength)
    put(out, .014, bead(rng, 1287*scale, .81), .63)
    put(out, .043, bead(rng, 842*scale, .91), .39)
    return peak(out * window(t, .00074, .036))


def pool(rng, shape):
    # Exposed pool drain, separate beads from a ceiling of weed, siphon
    # intake at high tide, two little eddies behind a startled shoal.
    spans = {
        "seep": (1.72, [.036, .169, .24, .81, 1.17, 1.29]),
        "beads": (1.41, [.013, .483, .55, .913]),
        "sip": (1.87, [.23, .29, .47, .57, .61, 1.38]),
        "dive": (1.02, [.04, .17, .23, .58]),
    }
    duration, pattern = spans[shape]
    t = clock(duration)
    u = t/duration
    face = crest(u, 0., .13, .68) + .45*crest(u, .29, .53, .93)
    if shape == "dive":
        face = crest(u, 0., .074, .32) + .77*crest(u, .078, .23, .71)
    out = foam(rng, duration, .63, 531, 51) * face
    out += .65 * air(t, rng, 314, 1930) * face
    if shape in ("sip", "dive"):
        out += .79 * pressure(rng, duration, 1.56, .47)
    if shape == "dive":
        out += .83 * air(t, rng, 981, 5195) * face
    if shape == "beads":
        out *= .33
    for at in pattern:
        put(out, at, fall(rng, rng.uniform(.72, 1.85), .97), rng.uniform(1.36, 4.6))
    return out


def croak(rng, duration, root, rate, slide, formants):
    """A short train of uneven muscle contractions into a changing air sac."""
    t = clock(duration)
    u = t/duration
    breath = (1 + .27*drift(t, rng, 32)) * window(u, .19, .37)
    phase = np.cumsum(rate * (1 + .28*drift(t, rng, 23) - .18*u)) / RATE
    pulse = np.zeros(len(t))
    strikes = np.nonzero(np.diff(np.floor(phase+.95)))[0]
    pulse[strikes] = rng.uniform(.33, 1., len(strikes))
    pulse = np.convolve(pulse, np.hanning(23), "same")
    hiss = air(t, rng, 256, 1863)
    excitation = (unit(pulse) + .44*hiss)*breath
    f0 = root*(1 + slide*u + .11*drift(t, rng, 43))
    throat = np.cumsum(TAU*f0/RATE)
    close = (np.sin(throat) + .51*np.sin(2.039*throat) + .31*np.sin(3.24*throat))
    throat_noise = np.tanh(1.1*excitation) * close
    sacs = body(excitation, formants, 1 + slide*.37, .46)
    rough = body(throat_noise, formants, 1.27 + slide, .33)
    return unit((.79*unit(sacs) + .43*unit(rough) + .35*throat_noise +
                 .22*breath*hiss) * window(u, .1, .23))


def colony(rng, habitat):
    # Relative tempi, register and articulations follow shoallife's families.
    # Fish drum, cuttles expel water, terrapins exhale against a small plate.
    # A quiet trace of the water surface sits inside every phrase.
    duration, root, pace, pattern = {
        "orchard": (1.46, 368, 62, [(.04,.15,.09),(.21,.26,-.24),(.94,.17,-.08)]),
        "autumn": (1.31, 277, 39, [(.02,.34,-.26),(.52,.14,-.07),(.74,.25,.21)]),
        "reed": (1.38, 485, 75, [(.03,.14,-.11),(.19,.13,.17),(.38,.19,.07),(.67,.41,-.24)]),
        "fen": (1.85, 183, 27, [(.02,.48,-.31),(.58,.28,-.15),(1.39,.26,.22)]),
        "prism": (1.56, 526, 81, [(.06,.23,.28),(.37,.4,-.27),(1.03,.16,.36)]),
        "ember": (1.77, 259, 43, [(.01,.43,.23),(.62,.32,-.34),(1.13,.27,-.17)]),
        "steppe": (1.94, 172, 18, [(.05,.43,-.1),(.73,.61,-.29)]),
    }[habitat]
    t = clock(duration)
    out = np.zeros_like(t)
    for at, span, slide in pattern:
        key = root * rng.uniform(.9, 1.04)
        sac = [(key,.78,.034), (key*1.81,1.,.029), (key*2.72,.58,.021),
               (key*4.16,.33,.016), (key*6.77,.15,.012)]
        phrase = croak(rng, span, key, pace, slide, sac)
        v = clock(span)
        if habitat in ("prism", "ember"):
            siphon = foam(rng, span, .35, 1.7*key, 13)
            jet = air(v, rng, 391, 2885) * (1 + .5*drift(v, rng, 51))
            phrase = .45*phrase + (.58*siphon+.88*jet)*window(v/span, .16, .47)
        elif habitat == "steppe":
            airways = air(v, rng, 326, 1938) * (1 + .61*drift(v, rng, 18))
            phrase = .49*phrase + airways*window(v/span, .23, .48)
            put(out, at+.29, gravel(rng, .24, .57, 3), .21)
        put(out, at, phrase, rng.uniform(.59, 1.07))
        put(out, at+span*.57, fall(rng, rng.uniform(.7, 1.18), .65), 1.21)
    return out


def wade(rng, index):
    # Only the secondary sheet lifted by a heel. The pilot's own contact
    # carries weight. Offset and soften this tail to leave that attack intact.
    length = [.47, .53, .42][index]
    t = clock(length)
    u = t/length
    flick = crest(u, .075, .24, .62) + .47*crest(u, .29, .54, .91)
    out = air(t, rng, 771, 4153) * flick
    put(out, .057, foam(rng, length-.08, .49, 769, 38), .56)
    put(out, length*.56, fall(rng, rng.uniform(1.3, 1.86), .45), 1.41)
    return out


def stroke(rng, seconds, tune):
    # Wet skin slips unevenly on a hard edge. Fine scratches excite a short
    # brittle resonance. Shared lead-in to observation, collection and playing.
    t = clock(seconds)
    u = t / seconds
    motion = crest(u, 0., .16, .62) + .58*crest(u, .29, .68, 1.)
    scrape = air(t, rng, 218, 2184) * (.8 + .44*drift(t, rng, 48))
    raised = body(scrape*motion, FLINT, tune, .64)
    return unit((scrape*motion + .36*unit(raised))*window(u, .032, .12))


def hands(rng, action):
    duration = {"observe":1.07, "gather":1.46, "release":1.69}[action]
    t = clock(duration)
    out = np.zeros_like(t)
    if action == "observe":
        put(out, .0, stroke(rng,.43,.74), .61)
        put(out, .087, foam(rng,.39,.48,821,14), .23)
        put(out, .294, fall(rng,1.58,.65), 1.61)
        put(out, .682, fall(rng,.92,.84), .97)
    elif action == "gather":
        put(out, .0, stroke(rng,.34,.66), .59)
        put(out, .027, gravel(rng,.31,.81,11), .34)
        put(out, .19, pressure(rng,.32,1.94,.38), .52)
        put(out, .246, gravel(rng,.14,1.18,2), .43)
        put(out, .31, foam(rng,.74,.53,527,32), .32)
        for at in (.42, .56, .79, .93, 1.14):
            put(out, at, fall(rng,rng.uniform(.68,1.46),.9), 1.26-.57*at)
    else:
        put(out, .0, stroke(rng,.16,.81), .29)
        put(out, .043, pressure(rng,.62,1.26,.61), .71)
        put(out, .033, foam(rng,.51,.52,378,32), .54)
        put(out, .197, air(t,rng,501,3217)*crest(t,.02,.086,.47), .47)
        put(out, .34, foam(rng,1.11,.41,783,42), .17)
        put(out, .853, fall(rng,1.41,.9), 1.17)
        put(out, 1.23, fall(rng,.78,.74), .79)
    return out


def stone(rng, shade):
    # Water backed stone, Eb3 (MIDI 51). A wet palm loads a thin lip,
    # lets go, then a delayed jet strokes the underside. The nearly paired
    # partials outlive the inharmonic attack and exchange energy slowly.
    t = clock(2.91)
    f = 440 * 2**((51-69)/12)
    modes = [(f, .89, .47), (1.995*f, .46, .58), (2.006*f, .32, .62),
             (2.93*f,.19,.28), (3.96*f,.24,.39), (4.03*f,.18,.33),
             (5.66*f,.18,.145), (7.63*f,.12,.19), (9.45*f,.07,.096)]
    press = crest(t, .0, .042, .186) + .32*crest(t, .061, .144, .27)
    tap = np.exp(-((t-.039)/.00075)**2) - .55*np.exp(-((t-.041)/.0011)**2)
    touch = press*air(t,rng,121,1374)
    wet = body(.31*touch+tap*3, modes)
    slip = crest(t, .26, .36+shade*.074, .91) + .38*crest(t, .64, .77, 1.24)
    jet = slip * air(t,rng,139,573)
    ring = body(jet, modes, .9987, .93)
    out = .88*unit(wet) + .62*unit(ring) + .61*touch + .32*jet
    put(out, .005, stroke(rng,.26,.59), .91)
    put(out, .169, foam(rng,.72,.47,446,31), .28)
    put(out, .71+.07*shade, fall(rng,1.35,.68), 1.48)
    return out * window(t, .002, .49)
