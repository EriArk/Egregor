# SPDX-License-Identifier: GPL-3.0-or-later
"""Instrument models for the watch. No recorded excitations or soundfonts."""
import math
import numpy as np

from workbench import RATE, air, body, ease, envelope, form, seconds, sine, unit


def frequency(note):
    return 440.*2.**((note-69)/12.)


def flutter(rng, t, rate):
    n = max(3, math.ceil(t[-1]*rate))
    return np.interp(t, np.linspace(0., t[-1], n), rng.normal(size=n))


def viol(rng, note, duration, low):
    """A pear-shaped bass viol and stopped upper strings under the same bow."""
    t = seconds(duration+.31)
    f = frequency(note)
    swell = envelope(t, .074 if low else .19, duration*.8, duration*.2+.294)
    slide = 1.-.018*np.exp(-t/.06) + .0009*flutter(rng,t,12.)
    slide += .0028*sine(rng.uniform(4.25, 5.)*t+.25)*ease((t-.18)/.36)
    phi = f*np.cumsum(slide)/RATE
    wire = np.zeros_like(t)
    for k in range(1, 11 if low else 8):
        gain = (.8-.25*np.cos(k*1.81))/k**(1.15 if low else 1.46)
        wire += gain*sine(k*phi + .045*k)*(.57+.43*swell**(k*.19))
    wood = body(wire, [(103., 36., .46), (218., 72., .56), (454., 126., .52), (1320., 325., .32)])
    ros = air(rng,t,638.,3870.)*(.057*np.exp(-t/.052)+.009)
    return (wire+wood+ros)*swell*(.84+.046*flutter(rng,t,5.)+.078*sine(.7*t))


def wire(rng, note, duration):
    """An angled plectrum brushes a spring course. The board closes under the hand."""
    f = frequency(note)
    t = seconds(duration+.24)
    pick = rng.uniform(.143, .287)
    y = np.zeros_like(t)
    for k in range(1, 10):
        x = f*k*(1.+.000061*k*k)
        shape = math.sin(math.pi*pick*k)*math.sin(.37*math.pi*k)/k**1.29
        tone = sine(x*t) + .22*sine(x*t*1.00144+.18)
        y += shape*tone*np.exp(-t*(1.41+.67*k))
    y += .059*air(rng,t,750.,6540.)*np.exp(-t/.007)
    y += .36*form(y, 417., 216.)+.28*form(y, 211., 74.)
    return y*envelope(t, .0018, duration, .216)


def drum(rng, f, strength):
    """Wool beater on the shallow membrane that lives under the brass struts."""
    t = seconds(.51)
    phase = f*(t+.012*(1.-np.exp(-t/.019)))
    skin = sine(phase)*np.exp(-t/.092) + .43*sine(phase*1.56)*np.exp(-t/.063)
    grain = air(rng,t,120.,2930.)*np.exp(-t/.017)
    return strength*(skin+.23*grain)*envelope(t,.004,.35,.15)


def sing(rng, kind, note, length, slur, prev):
    """One contour passed among a flugelhorn, singing glass and bass clarinet."""
    f = frequency(note)
    held = length*(.94 if slur else .84)
    t = seconds(held+.58)
    bend = np.clip(prev-note, -3, 3)*.011 if slur else -.026
    wavering = .0031*sine(t*rng.uniform(4.25,5.21))*ease((t-.19)/.5)
    drift = 1.+bend*np.exp(-t/.038)+.00089*flutter(rng,t,17.)+wavering
    phase = f*np.cumsum(drift)/RATE
    if kind == "lens":
        # Stationary modes of the glass stay still while the wet edge wanders.
        env = envelope(t, .067, held*.78, held*.22+.56)
        glass = sine(f*t)+.28*sine(f*t*1.00168+.087)
        glass += .19*sine(2.012*f*t+.16)*np.exp(-t*.96)
        glass += .066*sine(3.67*f*t+.1)*np.exp(-t*3.21)
        rim = air(rng,t,1200.,6935.)
        rim = unit(form(rim,2.87*f,166.))*.038+rim*.009
        return env*(glass+.14*sine(phase*.5)+rim)*(.83+.094*sine(t*2.46))
    horn = kind == "brass"
    rise = .038 if slur else .089 if horn else .061
    env = envelope(t, rise, held*.77, .23*held+.215)
    breath = .88 + .036*flutter(rng,t,5.)+.094*ease(t/held)
    bore = np.zeros_like(t)
    if horn:
        # Gradual lip closure, bright only at the front of a swelling note.
        for k, a in enumerate([.99,.681,.434,.273,.143,.083,.049,.023], 1):
            bore += a*sine(phase*k+.066*k)*env**(.19*k)
        bore += .77*form(bore, 711., 294.)
        noise = air(rng,t,192.,2870.)*(.011+.047*np.exp(-t/.074))
    else:
        # The stopped bore favours odd harmonics. Key and air stay audible.
        for k, a in enumerate([.928,.133,.586,.067,.26,.048,.117,.028,.063,.011,.035], 1):
            bore += a*sine(phase*k+.037*k)*env**(.088*k)
        bore += .54*form(bore, 519., 271.)
        noise = air(rng,t,611.,4600.)*(.021+.056*np.exp(-t/.079))
    return (bore+noise)*env*breath
