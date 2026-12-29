# SPDX-License-Identifier: GPL-3.0-or-later
"""Through five panes. Original pressure, iron, brass, leather and glass studies."""
import numpy as np

from workbench import RATE, TAU, air, body, ease, envelope, form, impact, lay, print_take
from workbench import rng_for, rub, seconds, sine, unit

BEDS = {"cinder": 11.21, "prism": 10.57, "sounding": 12.13,
        "bearing": 8.43, "drive": 7.16, "linkage": 3.37, "hatch": 2.38}
LOCAL = ("open", "begin", "hold", "release", "chart", "close", "welcome")
REMOTE = ("clamp", "moor", "unseal", "catch")
LANES = ("port", "upper", "starboard")
PERIODIC = ("scroll", "winder", "breather")
TAKES = tuple(BEDS)+LOCAL+REMOTE+PERIODIC+tuple(
    role+"_"+k for role in ("select", "light", "shoe") for k in LANES
)+("answer_cinder", "answer_prism", "answer_sounding")
BELL = [1.,1.51,2.13,2.76,3.91,5.46]
ROD = [1.,2.712,5.17,8.4,12.1]
CASE = [1.,1.38,1.92,2.26,3.64,5.31]
OAK = [1.,1.88,3.41,4.16,6.27]
PAD = [1.,1.69,2.42,3.38]
TILE = [1.,1.061,2.53,3.97,5.18]
FRAME = [(87.,27.,.81),(149.,64.,.61),(291.,106.,.47),(574.,173.,.39),(1320.,265.,.28)]


def knock(x, rng, at, f, material, release, weight, rise=.0019):
    lay(x, at, impact(rng, f, material, release, rise=rise), weight)


def compressed(x, rng, at, span, power, low=310., high=8240.):
    """Air through a narrowing aperture. Jet, pressure body and closing tongue."""
    t = seconds(span)
    e = envelope(t, .085*span, .42*span, .57*span)
    flutter = air(rng,t,12.,58.)
    jet = air(rng,t,low,high) * (.88+.11*flutter)
    throat = unit(form(jet, 1096., 169.)) * .45
    narrow = sine(1290.*t+132.*t*t/span) * ease(t/span)*.11
    lay(x, at, e*(jet*.71+throat+narrow), power)


def roller(x, rng, at, span, force, speed=1., reverse=False):
    """Traverse under load. Spacing changes as the carriage accelerates."""
    t = seconds(span)
    p = t/span
    push = ease(p/.24)*(1.-ease((p-.68)/.31))
    r = (1.-p) if reverse else p
    tooth = sine(span*speed*(32.*r+29.*r*r))**9
    bearing = air(rng,t,100.,2160.)
    contact = form(bearing*(.4+tooth), 467., 211.)+.21*tooth
    contact += .62*body(contact, FRAME)
    lay(x, at, push*contact, force)
    for k in range(6):
        phase = .077+.84*(k/5.)**1.46
        if reverse:
            phase = 1.-phase
        knock(x,rng,at+phase*span,rng.uniform(251.,289.)*speed,ROD,.023,force*.37)


def bellows(x, rng, at, strength):
    compressed(x, rng, at, .74, .098*strength, 164., 3400.)
    knock(x,rng,at+.026,147.,CASE,.096,.39*strength)
    for j in range(21):
        delay = rng.uniform(.16,.89)
        hz = rng.uniform(293., 1360.)
        t = seconds(.119)
        bubble = sine(hz*(t+6.9*t*t))*np.exp(-t/.017)*ease(t/.002)
        lay(x, at+delay, bubble, rng.uniform(.016, .091)*strength)
    knock(x,rng,at+.89,320.,PAD,.04,.19*strength)


def gallery(x, rng, key):
    t = np.arange(len(x))/RATE
    u = t/(len(x)/RATE)
    circulation = air(rng,t,77.,807.)+.26*air(rng,t,994.,2534.)
    x += (.054+.012*sine(u*3.)+.011*sine(u*7.))*circulation
    x += body(circulation, FRAME)*.057
    if key == "cinder":
        # Deep paired cylinders with an asymmetric exhaust and occasional clinker.
        for i in range(9):
            at = i*1.271
            pinch = .64+.32*sine(.17*i)
            knock(x,rng,at,94.,CASE,.141,.43*pinch,.009)
            knock(x,rng,at+.082,153.,ROD,.114,.21*pinch)
            compressed(x,rng,at+.081,.48,.064*pinch,248.,2950.)
        for at in rng.uniform(0.,11.,35):
            lay(x, at, rub(rng,.034,620.,5780.), rng.uniform(.017,.067))
        roller(x,rng,6.3,1.69,.28,.86)
    elif key == "prism":
        # The observatory iris opens by alternating thin sectors.
        for at, sign in [(1.22,1.),(6.5,-1.)]:
            for i in range(10):
                dt = .097*i+.014*sine(i*.47)
                lay(x, at+dt, rub(rng,.163,1460.,6390.,.031), .046)
                knock(x,rng,at+dt+.092,510.+sign*i*11.1,TILE,.044,.077)
            roller(x,rng,at-.12,1.38,.211,1.12,sign<0.)
            knock(x,rng,at+1.23,829.,ROD,.193,.075,.016)
        for f in [617., 927.]:
            x += .016*sine(round(f*10.57)*u)*(.51+.36*sine(u*3.+f))
    else:
        # Heated coils defrost the return pipe. A relief valve crosses two seats.
        for at, weight in [(.66,.9),(3.88,.56),(6.92,1.1),(9.64,.66)]:
            bellows(x,rng,at,weight)
        x += .046*unit(form(circulation,138.,23.))*(.57+.39*sine(u*5.))


def machinery(x, rng, key):
    t = np.arange(len(x))/RATE
    u = t/(len(x)/RATE)
    if key in ("bearing", "drive"):
        # These are hull vibrations routed to the pane pickup. Pair a low
        # orbital beat with narrow blade pressure, not open-air exhaust.
        drive = key == "drive"
        base = round((78. if drive else 56.)*len(x)/RATE)
        phi = base*u+.061*sine(5.*u)+.12*sine(2.*u)
        y = .38*sine(phi)+.19*sine(2.*phi+.19)+.081*sine(4.*phi+.057)
        y += .26*sine(phi+3.*u)+.152*sine(3.*phi-u+.24)
        y += .47*air(rng,t,54.,392. if drive else 226.)
        if drive:
            y += .16*sine(6.*phi+.078*sine(9.*u))+.058*sine(9.*phi)
            y += .179*air(rng,t,337.,1320.)
        x[:] = (y+.48*body(y,FRAME))*(.78+.073*sine(31.*u)+.15*sine(7.*u))
    elif key == "linkage":
        # A captive screw and the upper guide wheels share a slow eccentricity.
        stroke = round(31.*3.37)*u+.27*sine(u*5.)
        ripple = sine(stroke)**11+.32*sine(stroke*3.0+.15)
        x += air(rng,t,111.,1478.)*(.23+.074*ripple)
        x += .15*sine(stroke*5.)+.118*sine(stroke*7.)+.071*sine(stroke*19.)
        x += body(x, FRAME)
        for at in [.061,.64,1.18,1.357,1.88,2.47,2.98]:
            knock(x,rng,at,206.,CASE,.062,.5)
    elif key == "hatch":
        x += .21*air(rng,t,131.,2920.)+.123*air(rng,t,566.,8520.)
        x += .22*unit(form(x,491.,127.))+.054*sine(374.*u)
        x *= .82+.124*sine(u*3.)+.058*sine(u*17.)
        for at in [.1,.475,.976,1.51,2.07]:
            knock(x,rng,at,240.,ROD,.047,.33)
    else:
        raise KeyError(key)


def switch(x, rng, key):
    role, side = key.split("_")
    lane = LANES.index(side)
    # The carved studs count the teeth. A single left throw, two close
    # leaves under the upper lever, three notches through starboard.
    ratio = [1.,1.495,1.247][lane]
    if role == "shoe":
        knock(x,rng,.004,81.*ratio,CASE,.103,.75,.008)
        knock(x,rng,.021,167.*ratio,PAD,.06,.49,.005)
        lay(x,.019,rub(rng,.207,183.,1730.,.008),.11)
        knock(x,rng,.111,328.*ratio,ROD,.064,.15)
        return
    confirmed = role == "light"
    knock(x,rng,.006,207.*ratio,OAK,.033,.43)
    lay(x,.018,rub(rng,.089,444.,5300.,.009),.126)
    for i in range(lane+1):
        at = .038+i*(.066 if confirmed else .048)
        knock(x,rng,at,568.*ratio,BELL,.028,.37-.058*i)
        knock(x,rng,at+.009,960.*ratio,ROD,.017,.117)
    at = .102+.066*lane
    if confirmed:
        knock(x,rng,at,129.*ratio,PAD,.067,.61)
        knock(x,rng,at+.012,326.*ratio,CASE,.062,.29)
        knock(x,rng,at+.029,819.*ratio,TILE,.056,.079)
        compressed(x,rng,at+.04,.143,.043)
    else:
        knock(x,rng,at-.021,251.*ratio,PAD,.026,.17)


def take(x, rng, key):
    if key.startswith(("select_", "light_", "shoe_")):
        switch(x,rng,key)
    elif key.startswith("answer_"):
        # A resonant metal reed just inside the pane. These modest partials
        # remain distinct even with the exterior pickup's high shelf.
        material = {"answer_prism":TILE,"answer_cinder":BELL,"answer_sounding":ROD}[key]
        knock(x,rng,.009,134.,CASE,.047,.36)
        knock(x,rng,.032,277.183,material,.178,.51,.019)
        knock(x,rng,.098,138.591,CASE,.163,.31,.031)
        lay(x,.033,rub(rng,.32,268.,871.,.058),.051)
    elif key in ("open", "close"):
        reverse = key == "close"
        speed = .69 if reverse else 1.
        knock(x,rng,.016,201.*speed,PAD,.041,.651)
        roller(x,rng,.028,.345 if reverse else .65,.32,speed,reverse)
        compressed(x,rng,.038,.27 if reverse else .5,.139,313.,5320.)
        at = .18 if reverse else .68
        knock(x,rng,at,101.,CASE,.106,.78,.009)
        knock(x,rng,at+.032,273.,ROD,.073,.31)
    elif key in ("begin", "hold", "release"):
        opening = key == "begin"
        holding = key == "hold"
        speed = .83 if holding else 1.16 if opening else 1.03
        roller(x,rng,.011,.228,.39,speed,holding)
        knock(x,rng,.03,268.*speed,OAK,.051,.42)
        knock(x,rng,.184,149.*speed,CASE,.076,.511)
        knock(x,rng,.211,417.*speed,ROD,.053,.316)
        compressed(x,rng,.216,.38 if opening else .18,.074)
        if opening:
            knock(x,rng,.327,477.,BELL,.093,.25)
        elif not holding:
            knock(x,rng,.294,303.,ROD,.061,.274)
    elif key == "clamp":
        compressed(x,rng,.018,.613,.156,251.,3670.)
        for at,f in [(.025,158.),(.129,189.),(.239,239.)]:
            knock(x,rng,at,f,CASE,.11,.57)
    elif key == "moor":
        knock(x,rng,.007,69.,CASE,.22,.93,.012)
        knock(x,rng,.043,119.,PAD,.132,.75)
        knock(x,rng,.138,263.,ROD,.186,.382)
        lay(x,.076,rub(rng,.49,95.,618.,.073),.171)
        compressed(x,rng,.252,.604,.094,201.,3260.)
    elif key == "unseal":
        knock(x,rng,.016,188.,CASE,.104,.641)
        knock(x,rng,.127,321.,ROD,.081,.28)
        compressed(x,rng,.045,.646,.183)
    elif key == "catch":
        knock(x,rng,.007,165.,PAD,.085,.695)
        knock(x,rng,.042,259.,CASE,.053,.461)
        knock(x,rng,.067,543.,ROD,.041,.164)
        compressed(x,rng,.044,.32,.071)
    elif key == "welcome":
        # The watch keeper lifts the damper from two tuned bronze bars.
        knock(x,rng,.032,217.,OAK,.059,.31)
        knock(x,rng,.118,277.183,ROD,.31,.65,.035)
        knock(x,rng,.314,415.305,ROD,.258,.454,.044)
        knock(x,rng,.576,346.478,BELL,.239,.264,.062)
        lay(x,.28,rub(rng,.47,467.,2420.,.136),.026)
    elif key in ("chart", "scroll"):
        # Embossed map spool, a paper edge, then the pawl.
        speed = 1. if key=="chart" else .82
        roller(x,rng,.028,.487,.172,speed)
        for at in [.017,.136,.285]:
            lay(x,at,rub(rng,.289,1386.,7570.,.068),.083)
        knock(x,rng,.528,207.*speed,OAK,.065,.42)
        knock(x,rng,.552,511.*speed,ROD,.047,.19)
    elif key == "winder":
        roller(x,rng,.013,.904,.31,.67)
        knock(x,rng,.847,144.,CASE,.161,.561)
    elif key == "breather":
        bellows(x,rng,.04,1.)
    else:
        raise KeyError(key)


def render(key):
    rng = rng_for(key)
    if key in BEDS:
        x = np.zeros(round(BEDS[key]*RATE))
        if key in ("cinder", "prism", "sounding"):
            gallery(x,rng,key)
        else:
            machinery(x,rng,key)
        return print_take(x, loop=True, db=-19.4)
    x = np.zeros(round(2.34*RATE))
    take(x,rng,key)
    end = np.flatnonzero(abs(x)>.00012)[-1]+1
    x = x[:min(len(x), end+round(.009*RATE))]
    x[-192:] *= ease(np.linspace(1.,0.,192))
    return print_take(x, loop=False, db=-18.4)
