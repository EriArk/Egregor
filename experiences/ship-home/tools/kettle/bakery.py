# SPDX-License-Identifier: GPL-3.0-or-later
"""Seven signature dishes. The same pastry goes on the shelf and the table."""
from math import pi, tau, sin, cos
from pottery import (f, fluted, ellipse, band, leaf, plate, flower, PALETTES, SIGNS, GLAZE,
                     LEAF, BREAD, FRUIT, CHAR, SIGNATURE, FRUIT_TRAY, GREEN, MOSS, MILK,
                     HONEY, CREAM, BARK, ROPE)
from pantry import sample, basket

DISH = {"orchard":"Orchard turnovers", "autumn":"Pumpkin buns",
        "reed":"Rice dumplings", "prism":"Crystal wafers", "fen":"Reed cakes",
        "steppe":"Millet bread", "ember":"Hearth cakes"}
# Position of the garnish fork, in radii above the lowest crumb.
TOP = {"orchard":.827, "autumn":1.27, "reed":1.01, "prism":.702,
       "fen":.738, "steppe":.609, "ember":.797}
FOOD = .141
MIDDLE = .221


def turnover():
    # A folded pocket with a hand-crimped crescent seam and three vents.
    p = (0,.316,-.204)
    f.ell(p,(.97,.37,.472),"cf7831",BREAD,13,5,.44)
    f.ell((0,.321,.023),(.96,.527,.687),"ffa93b",BREAD,16,6,.39)
    edge = [(-.96*cos(i*pi/16),.215,.782*sin(i*pi/16)-.23) for i in range(17)]
    f.tube(edge,.126,"ffd477",BREAD,7)
    for i in range(1,16,2):
        with f.place(edge[i],f.yaw(pi*i/16+.241)):
            f.ell((0,.068,0),(.118,.103,.189),"ffb54d",BREAD,7,3,.26)
    for i in (-1,0,1):
        with f.place((i*.359,.824-abs(i)*.043,.02),f.yaw(.41)):
            f.ell(f.O,(.078,.052,.21),"9a4526",CHAR,8,4)
            f.ell((-.043,.044,0),(.043,.032,.196),"ffe29c",BREAD,6,3)


def bun():
    fluted(f.O,[(0,.07,.55),(.053,.58,.69),(.35,.933,.81),(.73,1.,1.12),
                (1.085,.765,1.04),(1.27,.406,1.),(1.177,.032,.87)],
           "ff962d",BREAD,8,.134,turn=.112,sides=32)
    f.tube([(0,1.165,0),(.04,1.36,0),(.201,1.46,0)],
           [.161,.105,.049],"748332",LEAF,7)
    leaf((.03,1.23,.0),(-.51,1.31,.26),.166,"8eb73d",axis=f.Z,vein=True)
    f.ell((.32,1.204,.336),(.093,.055,.064),CREAM,BREAD,6,3)


def dumpling():
    # A folded emerald leaf boat. Gently bumpy pearl rice sits above
    # the seam with two narrow bands that follow the back of the wrap.
    f.turn(f.O,[(0,.45,.61),(.12,.855,.81),(.4,.97,.91),(.72,.903,1.)],
           "349665",LEAF,7,sc=(1.,.77))
    f.ell((0,.655,0),(.81,.397,.607),"fff5c9",BREAD,11,5,.18)
    for j in range(13):
        t = tau*j/13
        p = (.658*cos(t),.844+.068*sin(t*3.),.48*sin(t))
        with f.place(p,f.yaw(t)):
            f.ell(f.O,(.121,.106,.18),CREAM if j%3 else MILK,BREAD,5,3,.11)
    for s in (-1,1):
        with f.place((0,.0,.0),f.yaw(pi if s==1 else 0)):
            leaf((-.8,.153,.38),(.834,.72,.421),.34,GREEN,
                 axis=f.Y,vein=True,arch=.18)
            leaf((-.77,.124,-.23),(-.956,1.063,-.073),.304,MOSS,axis=f.Z)
    ellipse((0,.43,0),.963,.036,ROPE,BREAD,12,.77,4)


def wafer():
    # Stack of wafer, dark jam, wafer, translucent fruit icing.
    for i in range(3):
        with f.place((0,.214*i,0),f.yaw(.32*i)):
            f.turn(f.O,[(0,.77,.72),(.025,.88,.92),(.116,.88,1.),(.146,.833)],
                   "ffd99c",BREAD,6)
            band((0,.14,0),.81,.08,"ae5ac3" if i!=1 else "4182c4",FRUIT,6)
    f.turn((0,.639,0),[(0,.85),(.047,.837),(.074,.67)],"a6fff4",FRUIT,6)
    for j in range(6):
        with f.place(f.O,f.yaw(tau*j/6)):
            f.tube([(.348,.727,0),(.695,.716,0)],.024,CREAM,BREAD,5)


def reed_cake():
    # Pancake wrapped in narrow rushes around a pale green filling.
    f.turn(f.O,[(0,.735,.56),(.108,.955,.9),(.259,.965,1.),(.3,.9,.96)],
           "b36b34",BREAD,14)
    band((0,.289,0),.927,.138,"aeca64",BREAD,14)
    f.turn((0,.409,0),[(0,.91,.78),(.09,.997,.93),(.259,.925,1.2),
                      (.325,.583,1.05)],"d69c52",BREAD,16)
    for i in (-1,1):
        with f.place((i*.35,0,0),f.yaw(.32)):
            f.tube([(0,.063,.863),(0,.464,.937),(0,.718,.569),
                    (0,.754,0),(0,.718,-.569),(0,.402,-.928)],
                   .078,"40934f",LEAF,6)
    flower((0,.722,.21),.232,CREAM,HONEY,5)


def bread():
    # Tandoor-like sunken centre and raised ring, pressed with grain ears.
    f.turn(f.O,[(0,.627,.52),(.112,.928,.69),(.285,1.,.81),(.612,.865,1.06),
                (.77,.64,1.12),(.688,.443,1.),(.6,.358,.7)],"df8b39",BREAD,18)
    for j in range(13):
        with f.place(f.O,f.yaw(j*tau/13)):
            with f.place((.637,.758,0),f.yaw(.57)):
                f.ell(f.O,(.126,.047,.054),CREAM if j%2 else MILK,BREAD,6,3)
    for j in range(5):
        f.ell((.266*cos(j*tau/5),.602,.266*sin(j*tau/5)),(.05,.022,.05),
              BARK,CHAR,5,3)


def hearth_cake():
    # Dark, ember-baked spiral, with a bright bead of filling in the cut.
    f.turn(f.O,[(0,.626,.58),(.092,.874,.84),(.233,.918,.74),(.479,.946,.94),
                (.641,.858,.98),(.757,.566,1.)],"ae5330",CHAR,14)
    roll = []
    for i in range(28):
        t = i/27.
        a = tau*1.92*t
        r = .042+.735*t
        roll.append((r*cos(a),.772-.14*t*t,r*sin(a)))
    f.tube(roll,.114,"e98939",BREAD,8)
    f.tube([f.add(p,(0,.105,0)) for p in roll],.035,"ffe581",FRUIT,5)
    for i in (8,13,21,27):
        f.ell(f.add(roll[i],(0,.123,0)),(.076,)*3,"ac2623",FRUIT,6,3)


BAKERS = {"orchard":turnover, "autumn":bun, "reed":dumpling, "prism":wafer,
          "fen":reed_cake, "steppe":bread, "ember":hearth_cake}


def pastry(kind, p, r, a):
    with f.place(p,tuple(f.scale(v,r) for v in f.yaw(a))):
        BAKERS[kind]()


def portion(kind, choice, p, r, a=0.):
    # The garnish sits in the centre, beside two short curls of flavoured
    # icing. Keep stems planted in the pastry, including in a high view.
    with f.place(p,f.yaw(a)):
        if choice==0:
            with f.place((0,-r*.084,.0),f.pitch(.53)):
                sample(kind,0,(0,r*.333,0),r*.496,.24)
            f.tube([(r*(t-4)*.184,.003+.005*sin(t*.79),r*(.326+.072*sin(t*3.)))
                    for t in range(9)],r*.078,"ffca5f",FRUIT,5)
        elif choice==1:
            with f.place((0,-r*.143,0),f.pitch(-.37)):
                sample(kind,1,f.O,r*.518,.27)
            for s in (-1,1):
                leaf((0,0,0),(s*r*.685,r*.215,r*.12),r*.192,GREEN,
                     axis=f.Z,vein=True)
        else:
            sample(kind,2,(0,r*.218,.0),r*.493,-.24)
            for s in (-1,1):
                f.ell((s*r*.501,0,.166*r),(.199*r,.125*r,.18*r),
                      "b83855",FRUIT,8,4)
        for j in (-1,1):
            f.ell((r*.606*j,-.006,-r*.21),(.121*r,.107*r,.11*r),
                  MILK,SIGNATURE,7,4)


def ring_points(kind):
    for i in range(6):
        a = tau*i/6.
        r = (.096 if kind!="autumn" else .091)+.004*(i%2)
        yield (.273*cos(a), FOOD, .149*sin(a)), r, -.21+.32*sin(a*2.46)


def feast(kind):
    # Six bites on a low oval etagere and the largest on its high saucer.
    for p,r,a in ring_points(kind):
        pastry(kind,p,r,a)
    w = PALETTES[kind]
    f.turn((0,FOOD,0),[(0,.097),(.031,.064),(.051,.065),(.069,.089)],
           w.lip,GLAZE,16)
    plate((0,.208,0),.128,CREAM,w.accent)
    pastry(kind,(0,MIDDLE,0),.102,.11)


def garnish(kind, choice):
    for i,(p,r,a) in enumerate(ring_points(kind)):
        if i in (0,1,2,4):
            portion(kind,choice,f.add(p,(0,r*TOP[kind]-.002,0)),.052,a)
    portion(kind,choice,(0,MIDDLE+.102*TOP[kind]-.002,0),.077,.14)


def pantry(kind):
    w = PALETTES[kind]
    for choice in range(3):
        with f.place(((choice-1)*.696,0,0)):
            with f.place((0,0,-.109)):
                basket(kind,choice)
            mark = FRUIT_TRAY+choice*16
            # Each small porcelain boat is in front of its own basket.
            plate((0,0,.218),.232,CREAM,SIGNS[choice],.507,22,mark)
            pastry(kind,(-.039,.022,.216),.082,.19)
            portion(kind,choice,(-.039,.02+.082*TOP[kind],.216),.05,.06)
            sample(kind,choice,(.096,(.062,.022,.065)[choice],.223),
                   .044,-.56,False)
            # Taster's brush of syrup on the porcelain.
            for j in range(3):
                f.ell((.055+.031*j,.026,.280),(.011-.002*j,.005,.009-.001*j),
                      SIGNS[choice],FRUIT,7,3)
