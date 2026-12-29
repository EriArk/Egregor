# SPDX-License-Identifier: GPL-3.0-or-later
"""From oven spring to capillary water. No previous recordings in these studies."""
import numpy as np

from loft import RATE, air, clock, level, modes, place, pole, print_take
from loft import rasp, sine, smooth, source, stack, window

BEDS = {"vault": 12.4, "rill": 13.17, "grove": 12.57, "ridge": 13.64,
        "oven": 11.94, "wheel": 8.17, "nib": 7.23, "water": 11.12}
HALL = ("open", "close", "inquiry", "consent", "decline", "depart")
OBJECTS = ("flour", "oven_start", "loaves", "parcel",
           "vellum", "blinds", "atlas", "tube",
           "cuttings", "valve", "leafpot", "hamper")
MARKS = ("dough", "rack", "point", "seal", "glass", "leaf", "mist", "seed", "primer", "slide")
TAKES = tuple(BEDS)+HALL+OBJECTS+tuple(k+str(i) for k in MARKS for i in range(3))
WOOD = (1.,1.74,3.17,4.16,6.08)
IRON = (1.,1.32,1.916,2.39,3.53,5.621)
CHINA = (1.,1.51,2.86,4.17,6.96)
BRASS = (1.,2.712,5.71,8.6,12.41)
CANE = (1.,1.31,1.74,3.12,5.52)
DOUGH = (1.,1.44,2.391,3.26)
GLASS = (1.,1.016,2.64,4.01,6.43)
TUB = [(113.,32.,.78),(176.,51.,.88),(291.,84.,.66),(520.,217.,.44),(1023.,292.,.24)]


def knock(x,rng,at,pitch,material,tail,gain,rise=.0018):
    place(x,at,modes(rng,pitch,material,tail,rise=rise),gain)


def spill(x,rng,at,duration,amount,low=750.,high=7220.,attack=.022):
    place(x,at,rasp(rng,duration,low,high,attack),amount)


def drip(x,rng,at,f,weight):
    """Bubble detachment with a wet second impact."""
    t = clock(.117)
    env = smooth(t/.0016)*np.exp(-t/.014)
    b = sine(f*(t+rng.uniform(2.,8.4)*t*t))*env
    place(x,at,b,weight)
    place(x,at+.009,.19*b,weight)
    spill(x,rng,at+.001,.053,.083*weight,274.,4140.,.004)


def pour(x,rng,at,duration,amount,wet):
    # A falling stream changing in cross section, with a few stray grains.
    t = clock(duration)
    e = window(t,.117*duration,.58*duration,.411*duration)
    grit = air(rng,t,220.,6890. if wet else 3190.)
    base = level(pole(grit,976. if wet else 389.,270.))
    place(x,at,(grit+.54*base)*e*(.92+.1*air(rng,t,13.,42.)),amount*.107)
    for i in range(round(81*duration)):
        u = rng.uniform(0.,1.)
        when = at+u*duration
        strength = amount*rng.uniform(.046,.19)
        if wet:
            drip(x,rng,when,(670.+493.*u)*rng.uniform(.56,1.66),strength)
        else:
            knock(x,rng,when,rng.uniform(223.,537.),CANE,.008,strength*.37)


def rail(x,rng,at,duration,amount,reverse=False,steel=False):
    """Traverse a rough rail. The tooth train changes speed across the throw."""
    t = clock(duration)
    u = t/duration
    r = 1.-u if reverse else u
    i = sine(duration*(18.*r+51.*r*r))
    y = air(rng,t,118.,2689. if steel else 1223.)*(.21+.115*i**7)
    y += .19*i**11+.068*sine(duration*(317.*r+285.*r*r))
    y += stack(y,TUB)
    place(x,at,y*window(t,.071*duration,.68*duration,.309*duration),amount)
    for k in range(5):
        f = .069+.89*(k/4.)**1.58
        when = at+(1.-f if reverse else f)*duration
        knock(x,rng,when,rng.uniform(180.,317.),IRON if steel else WOOD,.026,amount*.42)


def parchment(x,rng,at,amount,fold):
    """A sheet bows first. The edge flicks through last."""
    for delay,u in [(0.,.74),(.088,.49),(.193,.65)]:
        t = clock(rng.uniform(.183,.31))
        e = window(t,.034,.09,t[-1]-.094)
        grains = air(rng,t,855.,10710.)
        paper = grains*.48+level(pole(grains,2110.+delay*2170.,474.))*.32
        place(x,at+delay,e*paper*(.84+.18*air(rng,t,22.,111.)),amount*u)
    if fold:
        knock(x,rng,at+.26,342.,CANE,.027,amount*1.84)
        spill(x,rng,at+.292,.14,amount*.58,1970.,8660.,.007)


def atmosphere(x,rng,key):
    t = np.arange(len(x))/RATE
    u = t/(len(x)/RATE)
    draught = air(rng,t,68.,634.)+.35*air(rng,t,780.,3093.)
    x += draught*(.054+.018*sine(3.*u)+.013*sine(7.*u+.16))
    if key == "vault":
        x += .067*stack(draught,TUB)
        for at in [.96,6.23,10.14]:
            rail(x,rng,at,.618,.118,at>3.)
            knock(x,rng,at+.548,135.,WOOD,.082,.191)
        for i in range(12):
            at = i*1.033
            knock(x,rng,at,365. if i%2 else 276.,BRASS,.029,.043)
            knock(x,rng,at+.046,174.,CANE,.041,.061)
    elif key == "rill":
        # A low stone channel against an open transom.
        x += .048*air(rng,t,226.,3160.)*(.79+.21*sine(u*5.))
        for i in range(215):
            drip(x,rng,rng.uniform(0.,13.17),rng.uniform(333.,2237.),rng.uniform(.009,.094))
        for at in [1.63,5.19,8.67,11.77]:
            pour(x,rng,at,rng.uniform(.31,.9),.32,True)
    elif key == "grove":
        for at in rng.uniform(0.,12.57,52):
            spill(x,rng,at,rng.uniform(.22,1.63),rng.uniform(.009,.039),1582.,6490.,.112)
        for at in [1.07,4.69,8.08]:
            # Two slats touching as a branch lifts.
            knock(x,rng,at,424.,CANE,.054,.19)
            knock(x,rng,at+.106,287.,WOOD,.058,.086)
    else:
        # Air through the ridges of a sun-warmed ceramic lattice.
        for i, f in enumerate([178.,365.,475.,548.]):
            x += .023*level(pole(draught,f,8.+3.*i))*(.65+.31*sine(u*(i+3)+.28))
        for at in [1.68,4.23,10.92]:
            knock(x,rng,at,728.,CHINA,.139,.071,.009)
            spill(x,rng,at+.029,.685,.026,638.,4516.,.18)


def bench(x,rng,key):
    t = np.arange(len(x))/RATE
    u = t/(len(x)/RATE)
    if key == "oven":
        draft = air(rng,t,66.,428.)+.135*air(rng,t,847.,5510.)
        x += (.17+.046*sine(u*3.)+.021*sine(u*13.))*draft
        x += .097*stack(draft,TUB)
        x += .085*sine(1263.*u+.143*sine(u*3.))
        for at in rng.uniform(0.,11.94,173):
            r = rng.uniform(.058,.51)
            knock(x,rng,at,rng.uniform(176.,1728.),CANE,rng.uniform(.003,.018),r)
            spill(x,rng,at,.047,r*.13,731.,6750.,.002)
        for k in range(6):
            at = k*1.99
            rail(x,rng,at+.422,.88,.138,k%2==1,True)
            knock(x,rng,at+.72,119.,IRON,.115,.221)
    elif key == "wheel":
        eccentric = sine(7.*u)
        teeth = sine(385.*u+.33*eccentric)
        feed = air(rng,t,137.,2140.)
        x += (.091+.043*teeth**9)*feed
        x += .21*teeth**11+.045*sine(385.*5.*u+.27*eccentric)+.062*sine(934.*u)
        x += stack(x,TUB)
        for i in range(33):
            at = i*8.17/33.
            knock(x,rng,at,307.,BRASS,.022,.167)
            knock(x,rng,at+.046,187.,WOOD,.046,.208 if i%3 else .35)
    elif key == "nib":
        # The pen follows short turns and a longer sweep along the coast.
        for i in range(24):
            at = i*7.23/24.
            d = rng.uniform(.157,.451)
            p = clock(d)
            scratch = air(rng,p,1230.,8020.)
            drag = level(pole(scratch,1640.+337.*(i%3),258.))
            fibre = .63+.081*air(rng,p,64.,247.)+.18*sine(17.*p+47.*p*p)
            place(x,at,(scratch*.41+drag*.24)*fibre*window(p,.018,.47*d,.514*d),rng.uniform(.16,.36))
            knock(x,rng,at+.02,rng.uniform(432.,619.),CANE,.019,.082)
    elif key == "water":
        pipe = air(rng,t,107.,1170.)
        x += .074*pipe+.046*level(pole(pipe,428.,93.))
        x += .039*air(rng,t,1120.,6330.)
        for at in rng.uniform(0.,11.12,564):
            drip(x,rng,at,rng.uniform(341.,1526.),rng.uniform(.03,.291))
        for at in [.31,2.32,4.91,8.03,9.86]:
            knock(x,rng,at,264.,GLASS,.076,.19)
            pour(x,rng,at+.16,.57,.49,True)


def work(x,rng,key):
    # Short releases called from the measured gesture, never a 4 s drum loop.
    family, i = key[:-1], int(key[-1])
    relative = [.97,1.046,1.][i]
    if family == "dough":
        rail(x,rng,.005,.26,.263,i==1)
        for j,at in enumerate([.082,.319]):
            damp = 1. if i%2 == j else .73
            knock(x,rng,at,119.*relative,DOUGH,.064,.72*damp,.009)
            knock(x,rng,at+.017,186.,WOOD,.049,.273*damp)
            spill(x,rng,at+.01,.182,.076,166.,2187.,.014)
            for when in at+rng.uniform(.04,.175,8):
                drip(x,rng,when,rng.uniform(352.,751.),rng.uniform(.04,.1))
        spill(x,rng,.483,.192,.037,750.,3868.,.062)
    elif family == "rack":
        knock(x,rng,.012,171.*relative,IRON,.091,.58)
        rail(x,rng,.045,.46+i*.041,.19,i!=0,True)
        knock(x,rng,.51+i*.041,323.,IRON,.054,.31)
    elif family == "point":
        knock(x,rng,.005,424.*relative,BRASS,.028,.27)
        knock(x,rng,.019,213.,WOOD,.043,.386)
        spill(x,rng,.027,.178,.062,1190.,6370.,.012)
    elif family == "seal":
        knock(x,rng,.011,128.*relative,WOOD,.068,.83,.007)
        knock(x,rng,.027,318.,BRASS,.057,.297)
        spill(x,rng,.025,.107,.115,340.,3210.)
        # Wax parts from the die at the release, roughly .32 s later.
        spill(x,rng,.243,.128,.066,680.,5710.)
        knock(x,rng,.317,481.*relative,BRASS,.042,.146)
    elif family == "seed":
        knock(x,rng,.008,208.*relative,DOUGH,.043,.416,.008)
        spill(x,rng,.014,.128,.104,337.,2723.,.024)
        for at in rng.uniform(.012,.113,12):
            knock(x,rng,at,rng.uniform(233.,517.),CANE,.013,.081)
    elif family == "primer":
        knock(x,rng,.011,353.*relative,BRASS,.057,.462)
        knock(x,rng,.049,194.,WOOD,.041,.363)
        spill(x,rng,.017,.162,.064,431.,2528.,.019)
        drip(x,rng,.143,419.*relative,.173)
    elif family == "slide":
        rail(x,rng,.003,.218,.23,True)
        knock(x,rng,.247,193.*relative,WOOD,.043,.38)
        knock(x,rng,.273,470.,CHINA,.056,.119)
    elif family == "glass":
        knock(x,rng,.008,538.*relative,GLASS,.143,.38,.005)
        knock(x,rng,.072,371.,BRASS,.056,.11)
        knock(x,rng,.118,915.,GLASS,.065,.087)
        drip(x,rng,.211,1242.,.078)
    elif family == "leaf":
        for at in rng.uniform(.001,.245,13):
            spill(x,rng,at,rng.uniform(.118,.364),.042,1380.,7740.,.034)
        knock(x,rng,.159,416.*relative,CANE,.043,.241)
        spill(x,rng,.294,.174,.065,526.,3410.)
    elif family == "mist":
        knock(x,rng,.015,261.*relative,BRASS,.037,.34)
        spill(x,rng,.037,.88+i*.071,.117,872.,8680.,.047)
        for at in rng.uniform(.121,.53,16):
            drip(x,rng,at,rng.uniform(471.,1589.),rng.uniform(.03,.127))
    else:
        raise KeyError(key)


def hall(x,rng,key):
    if key in ["open","close"]:
        reverse = key=="close"
        knock(x,rng,.011,190.,WOOD,.069,.53)
        knock(x,rng,.051,316.,BRASS,.043,.36)
        rail(x,rng,.049,.259 if reverse else .622,.29,reverse)
        at = .206 if reverse else .644
        knock(x,rng,at,106.,WOOD,.193,.72,.008)
        knock(x,rng,at+.032,238.,IRON,.073,.219)
        if not reverse:
            knock(x,rng,.271,687.,CHINA,.201,.12,.019)
            knock(x,rng,.423,939.,BRASS,.148,.071,.023)
    elif key=="inquiry":
        parchment(x,rng,.012,.135,False)
        knock(x,rng,.321,223.,WOOD,.066,.358)
        knock(x,rng,.401,509.,CANE,.049,.127)
    elif key=="consent":
        # Two initials on the ledger, then the pen back in its socket.
        for at in [.015,.153,.207]:
            spill(x,rng,at,rng.uniform(.09,.156),.096,1105.,6530.)
            knock(x,rng,at,552.,CANE,.032,.134)
        knock(x,rng,.387,223.,WOOD,.068,.464)
        knock(x,rng,.404,717.,CHINA,.087,.133)
    elif key=="decline":
        parchment(x,rng,.01,.117,True)
        knock(x,rng,.369,141.,WOOD,.062,.51)
        spill(x,rng,.417,.193,.054,125.,1990.)
    elif key=="depart":
        # Apron ties and a buckle, leaving space for real footfalls.
        for at in [.021,.206,.536]:
            spill(x,rng,at,.425,.071,271.,4180.,.097)
        knock(x,rng,.032,356.,BRASS,.068,.23)
        knock(x,rng,.085,471.,CANE,.049,.172)
        knock(x,rng,.421,256.,WOOD,.063,.284)


def object_take(x,rng,key):
    if key=="flour":
        knock(x,rng,.027,103.,DOUGH,.107,.89,.012)
        spill(x,rng,.042,.335,.174,146.,1884.,.057)
        pour(x,rng,.29,.853,.79,False)
    elif key=="oven_start":
        knock(x,rng,.01,139.,IRON,.092,.481)
        rail(x,rng,.049,.53,.32,False,True)
        spill(x,rng,.284,.741,.16,137.,1390.,.157)
        for at in rng.uniform(.46,.92,19):
            knock(x,rng,at,rng.uniform(181.,571.),CANE,.012,rng.uniform(.043,.197))
    elif key=="loaves":
        rail(x,rng,.014,.614,.29,True,True)
        knock(x,rng,.556,171.,IRON,.084,.589)
        knock(x,rng,.587,113.,WOOD,.092,.49)
        for at in rng.uniform(.58,1.142,24):
            spill(x,rng,at,.079,.056,1254.,6860.,.002)
    elif key=="parcel":
        knock(x,rng,.031,134.,DOUGH,.086,.66)
        parchment(x,rng,.052,.094,True)
        parchment(x,rng,.39,.132,True)
    elif key=="vellum":
        knock(x,rng,.012,161.,CANE,.078,.56)
        for at in [.073,.158,.388]:
            parchment(x,rng,at,.086,False)
        knock(x,rng,.477,309.,WOOD,.047,.25)
    elif key=="blinds":
        rail(x,rng,.022,.794,.217)
        for i in range(9):
            at = .124+.43*(i/8.)**1.36
            knock(x,rng,at,324.+i*16.,WOOD,.037,.241)
            spill(x,rng,at,.1,.03,986.,6210.)
        knock(x,rng,.823,162.,CANE,.071,.47)
    elif key=="atlas":
        parchment(x,rng,.005,.119,False)
        knock(x,rng,.391,176.,WOOD,.062,.481)
        knock(x,rng,.417,438.,BRASS,.149,.222)
        knock(x,rng,.523,221.,BRASS,.058,.166)
    elif key=="tube":
        rail(x,rng,.003,.39,.16)
        parchment(x,rng,.071,.089,False)
        knock(x,rng,.422,360.,CANE,.047,.399)
        knock(x,rng,.478,782.,BRASS,.056,.207)
    elif key=="cuttings":
        knock(x,rng,.012,240.,CHINA,.108,.474)
        work(x,rng,"leaf2")
        pour(x,rng,.273,.416,.64,False)
    elif key=="valve":
        knock(x,rng,.021,169.,BRASS,.093,.51)
        rail(x,rng,.058,.278,.113,True,True)
        pour(x,rng,.244,.873,.87,True)
    elif key=="leafpot":
        knock(x,rng,.012,267.,CHINA,.097,.53)
        knock(x,rng,.04,388.,CHINA,.068,.234)
        for at in [.152,.371,.401]:
            drip(x,rng,at,rng.uniform(621.,933.),.17)
        knock(x,rng,.339,763.,GLASS,.162,.121,.025)
    elif key=="hamper":
        for at in [.036,.231,.408]:
            spill(x,rng,at,.29,.077,922.,5762.,.061)
            knock(x,rng,at+.027,293.,CANE,.042,.159)
        knock(x,rng,.159,169.,WOOD,.08,.34)
        knock(x,rng,.194,383.,CHINA,.11,.207)
    else:
        raise KeyError(key)


def render(key):
    rng = source(key)
    if key in BEDS:
        x = np.zeros(round(BEDS[key]*RATE))
        if key in ("vault","grove","ridge","rill"):
            atmosphere(x,rng,key)
        else:
            bench(x,rng,key)
        return print_take(x, loop=True, db=-19.8)
    x = np.zeros(round(2.23*RATE))
    if key in HALL:
        hall(x,rng,key)
    elif key in OBJECTS:
        object_take(x,rng,key)
    else:
        work(x,rng,key)
    return print_take(x, db=-18.6)
