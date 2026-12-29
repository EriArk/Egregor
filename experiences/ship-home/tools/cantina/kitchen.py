# SPDX-License-Identifier: GPL-3.0-or-later
"""A house in use. Pressure pulses, flaring bubbles, cloth and hollow bodies."""
import numpy as np

from players import closed
from resonance import RATE, TAU, air, clock, generator, master, modes, place, pole, rasp, smooth, stack, window

CONTACT = ("door", "fruit", "leaves", "berry", "turn", "simmer", "bell", "serve", "toast", "settle")
LIFE = ("napkin", "saucer", "breath", "thanks", "pour", "spoon")
BEDS = ("street", "canal", "iron", "vapour", "stir")
TAKES = BEDS + CONTACT + LIFE + ("turn_back", "toast_back")
WOOD = [1., 1.76, 2.48, 4.17, 5.62]
PAN = [1., 1.43, 2.18, 3.13, 4.14, 5.84, 7.81]
CHINA = [1., 1.065, 2.63, 2.84, 4.76]
OAK = [(119., 50., .82), (234., 97., .71), (469., 163., .57)]


def strike(y, rng, at, f, body, loss, force, rise=.0017):
    place(y, at, modes(rng, f, body, loss, rise=rise), force)


def cloth(y, rng, at, span, force, stiff=False):
    t = clock(span)
    low = air(rng, t, 236., 940.)
    high = air(rng, t, 1920., 10540.)
    drag = air(rng, t, 23., 92.)
    fibre = (low + (.62 if stiff else .26)*high) * (.74+.26*drag)
    ripple = .17*np.sin(TAU*(43.*t+67.*t*t))
    env = window(t, .23*span, .48*span, .51*span)
    place(y, at, fibre*env*(.83+ripple), force)
    if stiff:
        for _ in range(10):
            p = rng.uniform(.07, .85)
            place(y, at+p*span, rasp(rng,.018,1510.,7160.,.0009), force*rng.uniform(.12, .76))


def scrape(y, rng, at, span, force, pitch=1.):
    t = clock(span)
    drag = air(rng, t, 46., 1350.)
    skids = .48+.39*np.sin(TAU*(26.*t+36.*t*t))+.14*air(rng,t,6.,18.)
    grain = stack(drag*skids, OAK)
    squeak = (1.-smooth(t/span))*np.sin(TAU*pitch*(207.*t+72.*t*t))
    wave = grain + .23*pole(drag, 1270., 144.) + squeak*.28
    place(y, at, window(t, .089*span, .68*span, span*.318) * wave, force)


def drop(y, at, f, force):
    # A shrinking air pocket raises the Minnaert resonance before it dies.
    decay = .009*.8 + 4.1/f
    t = clock(5.*decay)
    phi = TAU*f*t*(1.+.096*t/decay)
    x = np.sin(phi) + .13*np.sin(phi*1.99)
    place(y, at, x*np.exp(-t/decay)*smooth(t/.0013), force)


def liquid(y, rng, at, span, force, pour=False):
    t = clock(span)
    rush = air(rng, t, 430., 4150.)
    belly = pole(rush, 628., 457.)+.62*pole(rush, 1507., 648.)
    env = window(t, span*.16, span*.62, span*.376)
    place(y, at, (rush*.145+belly)*env, force)
    for _ in range(int(span*(99. if pour else 36.))+4):
        p = rng.uniform(.0, 1.)
        f = rng.uniform(317., 1550.)*(.82+.48*p if pour else 1.)
        drop(y, at+p*span, f, rng.uniform(.18,1.52)*force*(1.-p*.42))


def street(y, rng, canal):
    """Quiet yard on the far side of the shutters. Two carts, an answering gate."""
    t = np.arange(len(y))/RATE
    span = len(y)/RATE
    eddy = 1.+.27*np.cos(TAU*t/span)+.16*np.sin(TAU*t*3./span+.42)
    y += eddy*(.046*air(rng,t,87.,530.)+.011*air(rng,t,734.,1810.))
    for offset, n, gap in [(.1, 7, .264), (6.34, 12, .192)]:
        for i in range(n):
            f = .12+.67*np.sin(np.pi*i/(n-1))
            delay = gap*i+rng.uniform(-.026,.026)
            strike(y,rng,offset+delay,104.+i*.73,WOOD,.081,f*.23)
            strike(y,rng,offset+delay+.039,183.,WOOD,.053,f*.13)
        scrape(y,rng,offset+.93,.41,.105)
    if canal:
        for sec in [.31, 3.18, 7.34, 10.7]:
            liquid(y,rng,sec,1.21,.16)
            strike(y,rng,sec+.405,152.,WOOD,.063,.19)
    else:
        for i, f in enumerate([746.,513.,746.,511.]):
            strike(y,rng,4.19+[.0,.418,.954,1.233][i],f,PAN,.109,.19)
    strike(y,rng,9.51,144.,WOOD,.14,.32)
    y[:] = stack(y, [(136.,118.,1.1),(380.,278.,.76),(813.,412.,.36),(1440.,552.,.16)])+.117*y


def hearth(y, rng, hot):
    t = np.arange(len(y))/RATE
    span = len(y)/RATE
    if hot:
        # Pulses of pressure modulate both the narrow gap and a broader jet.
        swell = .53+.23*np.cos(TAU*t/span*3.)+.19*np.sin(TAU*t/span*7.)
        y += swell*(air(rng,t,1320.,7600.)*.19+air(rng,t,539.,1850.)*.24)
        y += .039*swell*np.sin(TAU*(1238.*t+1.73*np.sin(TAU*t/span*4.)))
        for at in [.41,.552,3.24,3.46,5.7,7.31,7.385]:
            strike(y,rng,at,rng.uniform(673.,682.),PAN,.057,rng.uniform(.19,.31))
        for j in range(13):
            liquid(y,rng,j*.663,.401,.134)
    else:
        y += .059*air(rng,t,78.,320.)+.013*air(rng,t,411.,1238.)
        for at in rng.uniform(0.,span,88):
            place(y,at,rasp(rng,rng.uniform(.008,.032),447.,7160.,.00048),rng.uniform(.04,.27))
        for at in [.481,2.145,2.22,4.79,7.22,8.912]:
            strike(y,rng,at,rng.uniform(306.,321.),PAN,.104,rng.uniform(.19,.42))
            place(y,at+.013,rasp(rng,.21,401.,3900.),.047)


def service(y, rng, key):
    if key == "door":
        strike(y,rng,.018,835.,PAN,.061,.33)
        strike(y,rng,.066,354.,WOOD,.042,.6)
        scrape(y,rng,.085,.369,.21,1.58)
        strike(y,rng,.424,89.,WOOD,.102,.68,.005)
        strike(y,rng,.457,176.,WOOD,.051,.395)
        strike(y,rng,.489,964.,PAN,.059,.196)
    elif key == "fruit":
        cloth(y,rng,.011,.165,.237,True)
        strike(y,rng,.156,143.,WOOD,.062,.43)
        strike(y,rng,.191,257.,[1.,1.55,2.42],.034,.74)
        liquid(y,rng,.18,.151,.221)
        strike(y,rng,.378,191.,WOOD,.034,.19)
    elif key == "leaves":
        for at, span, gain in [(.018,.165,.29),(.124,.132,.24),(.229,.327,.31),(.476,.151,.116)]:
            cloth(y,rng,at,span,gain,True)
        strike(y,rng,.368,381.,WOOD,.025,.248)
    elif key == "berry":
        cloth(y,rng,.012,.244,.093)
        for i, at in enumerate([.061,.094,.159,.194,.306]):
            f = rng.uniform(316.,511.)
            for j in range(3):
                strike(y,rng,at+[0.,.097,.159][j],f*(1.+j*.12),WOOD,.014,.54*.54**j)
            drop(y,at+.034,f*1.27,.25)
        strike(y,rng,.09,641.,CHINA,.096,.191)
    elif key in ["turn", "turn_back"]:
        speed = 1. if key == "turn" else 1.19
        scrape(y,rng,.018,.32,.22,speed)
        for at in [.043,.174,.247]:
            strike(y,rng,at,373.*speed,PAN,.038,.316)
        strike(y,rng,.322,121.,WOOD,.077,.622)
        strike(y,rng,.337,735.,PAN,.064,.384)
    elif key == "simmer":
        for f, at in [(311.,.033),(463.,.129),(644.,.191),(333.,.415)]:
            drop(y,at,f,.634)
        liquid(y,rng,.14,.688,.182)
        strike(y,rng,.281,657.,PAN,.133,.36)
        strike(y,rng,.346,652.,PAN,.079,.16)
        t = clock(1.)
        place(y,.202,air(rng,t,1730.,7450.)*window(t,.069,.14,.83),.116)
    elif key == "bell":
        strike(y,rng,.016,238.,WOOD,.037,.24)
        # A flexible bronze wall, partials separated from the ringing lip.
        strike(y,rng,.046,554.365,[1.,1.477,1.988,2.557,3.19,4.87],.387,.66)
        strike(y,rng,.194,276.4,[1.,2.013,3.84,5.52],.238,.229)
        strike(y,rng,.215,778.,WOOD,.034,.078)
    elif key in ["serve", "saucer"]:
        heavy = key == "serve"
        cloth(y,rng,.012,.246,.105)
        strike(y,rng,.169,131. if heavy else 312.,WOOD,.064,.621)
        strike(y,rng,.178,608. if heavy else 943.,CHINA,.091,.552)
        strike(y,rng,.226,599. if heavy else 838.,CHINA,.086,.235)
        scrape(y,rng,.243,.194,.197,2.18)
        if heavy:
            liquid(y,rng,.372,.43,.144,True)
            strike(y,rng,.772,927.,CHINA,.116,.192)
    elif key in ["toast", "toast_back"]:
        a, b = (754., 983.) if key=="toast" else (658., 843.)
        cloth(y,rng,.004,.117,.071)
        strike(y,rng,.085,a,CHINA,.159,.67)
        strike(y,rng,.088,b,CHINA,.118,.39)
        strike(y,rng,.211,b*.993,CHINA,.081,.135)
        liquid(y,rng,.147,.178,.096)
    elif key == "settle":
        scrape(y,rng,.011,.412,.27,.94)
        strike(y,rng,.349,151.,WOOD,.076,.343)
        cloth(y,rng,.343,.46,.15)
        strike(y,rng,.544,98.,WOOD,.085,.288)
    elif key == "napkin":
        cloth(y,rng,.012,.296,.174)
        cloth(y,rng,.175,.479,.219)
        strike(y,rng,.474,195.,WOOD,.038,.083)
    elif key=="pour":
        liquid(y,rng,.022,.888,.267,True)
        strike(y,rng,.031,815.,CHINA,.075,.21)
        drop(y,.969,716.,.24)
        drop(y,1.16,964.,.18)
    elif key=="spoon":
        scrape(y,rng,.021,.214,.144,3.92)
        for at in [.18,.263]:
            strike(y,rng,at,1221.,CHINA,.059,.234)
        strike(y,rng,.42,316.,PAN,.037,.18)
    elif key in ["breath", "thanks"]:
        up = key=="thanks"
        cloth(y,rng,.014,.152,.056)
        place(y,.135,closed(rng,55 if up else 49,.469 if up else .322,.116 if up else -.089),.389)
        cloth(y,rng,.551,.292,.048)
    else:
        raise KeyError(key)


def render(key):
    rng = generator(key)
    span = {"street":12.23,"canal":13.07,"iron":9.89,"vapour":8.83,"stir":2.19,
            "bell":2.37,"simmer":1.39,"pour":1.36,"serve":1.44}.get(key,1.025)
    y = np.zeros(round(span*RATE))
    if key in ["street", "canal"]:
        street(y, rng, key=="canal")
    elif key in ["iron", "vapour"]:
        hearth(y, rng, key=="vapour")
    elif key=="stir":
        for at in [.041,1.164]:
            liquid(y,rng,at,.916,.117)
            scrape(y,rng,at+.176,.416,.114,1.53)
            strike(y,rng,at+.52,613.,PAN,.067,.18)
    else:
        service(y,rng,key)
    if key not in BEDS:
        # Stop weaker modes before the end of the gesture, then let
        # the timber return the tail. There is no loop at the hand.
        y *= 1.-smooth((clock(span)-span+.107)/.107)
        y = y[:min(len(y), np.flatnonzero(abs(y)>.00015)[-1]+int(.012*RATE))]
    return master(y, key in BEDS, -18.9 if key in BEDS else -18.35, .126, .33)
