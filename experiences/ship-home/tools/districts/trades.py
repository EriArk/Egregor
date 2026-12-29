# SPDX-License-Identifier: GPL-3.0-or-later
"""Local tools fitted to one window and one roof saddle, independent of stock."""
from math import pi, cos, sin, tau
import kit as k
from kit import (ALLOY, CANVAS, CORE, DARK, ENAMEL, GOLD, HEMP, INK, IVORY, LIGHT,
                 MIDDLE, NEAR, O, OAK, PLAIN, POT, SIDES, WATER, WOOD,
                 beam, choose, cyl, ell, hoop, level, pitch, place, plank, roll,
                 tube, turn, yaw)
from roofs import copper_flue

CRAFTS = ("mine", "council", "nursery", "research", "exchange", "fishery",
          "range", "lodge", "homes", "loom", "glass", "coolant")
JADE, COPPER, IRON = "479989", "cf723c", "526472"


def dial(at, r):
    with place(at,pitch(pi*.5)):
        cyl(O,(0,.051,0),r,GOLD,ALLOY,14)
        cyl((0,.05,0),(0,.055,0),r*.86,IVORY,PLAIN,14)
        cyl((0,.062,0),(r*.32,.062,-r*.53),r*.046,INK,ALLOY,5)
        for i in range(-3,4):
            with place((0,.059,0),yaw(.563*i)):
                plank((0,0,-r*.713),(.012,.008,.023),DARK,PLAIN,0)


def reel(p,r,h,c):
    with place(p):
        turn(O,[(0,r),(.03,r),(.045,.71*r),(h-.045,.71*r),(h-.03,r),
                (h,r)],OAK,WOOD,10)
        cyl((0,.036,0),(0,h-.036,0),r*.899,c,CANVAS,12)
        with level(NEAR):
            for j in range(7):
                hoop((0,.042+j*(h-.087)/6,0),r*.883,.006,k.shade(c,1.23),CANVAS,10,4)


def scope(p,r,l):
    with place(p,yaw(.57)), place(B=pitch(-.47)):
        with place(B=pitch(pi*.5)):
            turn(O,[(-l*.52,r*.48),(-l*.4,r*.49),(-l*.38,r*.716),(.2*l,r*.84),
                    (.21*l,r),(.54*l,r)],INK,ENAMEL,14)
            for y in (-.38,.17,.51):
                cyl((0,l*y,0),(0,l*(y+.041),0),r*(1.04 if y>0 else .75),GOLD,ALLOY,14)
            cyl((0,l*.54,0),(0,l*.568,0),r*.878,WATER,ENAMEL,14)
            ell((0,l*.568,0),(r*.768,.037,r*.768),"75d5d6",ENAMEL,12,5)


def armillary(p,r):
    with place(p):
        for a in (0.,.764,1.559):
            with place(B=yaw(a)), place(B=pitch(1.06)):
                hoop(O,r,.036*r,GOLD,ALLOY,20,5)
        with place(B=roll(.363)):
            hoop(O,r*.91,.097*r,JADE,ENAMEL,20,5)
            cyl((0,-r*1.144,0),(0,1.292*r,0),.054*r,GOLD,ALLOY,6)
        ell(O,(r*.546,)*3,"f7a353",LIGHT,12,7)


def plant():
    for j in range(3):
        with place(((j-1)*.387,.0,.0)):
            turn(O,[(0,.079),(.164,.118),(.167,.142),(.198,.14)],COPPER,POT,10)
            for i in range(8):
                with place((0,.186,0),yaw(i*tau/8)), place(B=roll(k.rr(.18,1.212))):
                    k.orchard.frond(k.rr(.126,.25),choose(["4f9e47","92a543","3a814f"]))
            for i in range(3):
                ell((k.rr(-.074,.07),k.rr(.321,.413),k.rr(-.046,.032)),
                    (.047,.059,.046),choose(["fbb742","e28640","eb6345"]),POT,8,4)


def worktop(craft):
    if craft=="mine":
        # The anvil is mounted in a split elm stump. Tongs rest on its heel.
        turn((-.234,0,0),[(0,.139),(.217,.145)],DARK,WOOD,9)
        turn((-.234,.217,0),[(0,.167),(.043,.172),(.059,.086),(.108,.073),(.162,.17)],
             IRON,ALLOY,8,sc=(1.,.531))
        plank((-.234,.403,0),(.469,.059,.197),"8495a3",ALLOY,.012)
        for s in SIDES:
            cyl((-.13,.438,s*.061),(.291,.38,-s*.047),.012,GOLD,ALLOY,6)
        for j in range(3):
            for i in range(3-j):
                plank((.27+.116*(i+.5*j),.042+j*.083,0),(.109,.081,.22),
                      "a5bac4" if j==1 else COPPER,ALLOY,.017)
    elif craft=="lodge":
        # A framed field pack, rolled quilt and a walking pole.
        plank((-.081,.222,-.042),(.429,.433,.277),"566844",CANVAS,.04)
        plank((-.081,.361,.093),(.438,.168,.066),"839855",CANVAS,.018)
        plank((-.081,.161,.118),(.279,.163,.059),OAK,WOOD,.023)
        cyl((-.383,.509,-.037),(.221,.509,-.037),.103,COPPER,CANVAS,12)
        for side in SIDES:
            x=-.081+.154*side
            cyl((x-.013,.509,-.037),(x+.013,.509,-.037),.112,DARK,WOOD,12)
            plank((x,.24,.132),(.033,.482,.043),DARK,WOOD,.008)
            plank((x,.293,.157),(.053,.052,.02),GOLD,ALLOY,.004)
        with place((.423,-.01,0),roll(.19)):
            cyl(O,(0,.599,0),.021,OAK,WOOD,7)
            cyl((0,.462,0),(0,.615,0),.035,INK,ENAMEL,8)
            ell((0,.628,0),(.068,.047,.048),GOLD,ALLOY,8,5)
        k.orchard.lantern((-.512,.213,.008))
    elif craft=="council":
        dial((-.32,.233,-.079),.228)
        plank((-.32,.036,0),(.461,.074,.19),OAK)
        for i in range(4):
            with place((.08+.121*i,0,.007),roll(.065*(i-1))):
                length=.38+.054*(i%3)
                cyl(O,(0,length,0),.055,IVORY,CANVAS,9)
                cyl((0,.143,0),(0,.224,0),.058,COPPER if i%2 else JADE,ENAMEL,9)
                hoop((0,length,0),.033,.008,HEMP,WOOD,9,4)
    elif craft=="fishery":
        cyl((-.637,.654,0),(.637,.654,0),.019,GOLD,ALLOY,8)
        for x in (-.471,-.235,.0,.235,.471):
            with place((x,0,0),yaw(-.33+x*.46)):
                k.fish()
    elif craft=="nursery":
        plant()
    elif craft=="homes":
        plank(O,(1.16,.067,.267),OAK,WOOD,.009)
        for j in range(5):
            x=(j-2)*.211
            with place((x,.05,.009),roll(.089)):
                ell((0,.182,0),(.094,.246,.103),"cc733e",POT,10,7)
                for i in range(3):
                    with place((0,.163+.071*i,.092),roll(-.284)):
                        ell(O,(.06,.014,.016),IVORY,PLAIN,7,4)
    elif craft in ("loom","range"):
        for j in range(5):
            reel(((j-2)*.226,0,0),.103,.261+.136*(j%2),
                 [COPPER,HEMP,IVORY,JADE,"a13d39"][j] if craft=="loom" else IVORY)
        cyl((-.619,.536,-.094),(.619,.536,-.094),.017,GOLD,ALLOY,7)
        for i in range(7):
            x=(i-3)*.15
            plank((x,.388,-.108),(.136,.339,.025),JADE if i%2 else IVORY,CANVAS)
    elif craft=="exchange":
        for j in range(3):
            x=(j-1)*.377
            with place((x,.187,0),pitch(pi*.5)):
                hoop(O,.132,.032,COPPER if j==1 else IRON,ALLOY,14,6)
                for a in range(12):
                    with place(B=yaw(tau*a/12)):
                        plank((0,0,.169),(.049,.067,.058),GOLD,ALLOY)
                        if a%3==0:plank((0,0,.068),(.038,.047,.126),GOLD,ALLOY)
                cyl((0,-.09,0),(0,.077,0),.045,IRON,ALLOY,9)
    elif craft=="glass":
        for i in range(6):
            with place(((i-2.5)*.181,.0,.0),roll((2-i)*.069)):
                h=.22+.149*(i%3)
                turn(O,[(0,.075),(.15,.086),(h,.067),(h+.083,.003)],
                     ["4bcbd2","94d0e8","a68be6"][i%3],ENAMEL,6)
                hoop((0,.117,0),.08,.012,GOLD,ALLOY,6,4)
    else:
        for j in range(4):
            x=(j-1.5)*.275
            h=.336 if j in (0,3) else .442
            turn((x,0,0),[(0,.088),(.063,.101),(h-.092,.097),(h,.046)],
                 ["659491","de7f42","3797bd","76b199"][j] if craft=="research" else WATER,ENAMEL,10)
            cyl((x,h-.02,0),(x,h+.049,0),.051,GOLD,ALLOY,8)
            plank((x,h*.51,.099),(.103,.084,.009),IVORY,CANVAS,0)
            if craft=="coolant":
                tube([(x,h,0),(x,h+.108,0),(x,h+.108,-.23)],.018,IRON,ALLOY,6)


def rooftop(craft):
    if craft in ("mine","homes","fishery"):
        for s in SIDES:
            copper_flue((s*.467,2.062,-.362),INK if s==1 else COPPER,
                        .882 if s==1 else 1.264)
    elif craft in ("lodge","research","council","glass"):
        turn((0,2.,-.387),[(0,.22),(.611,.243),(.709,.12),(.958,.098)],INK,ENAMEL,10)
        hoop((0,2.587,-.387),.241,.034,GOLD,ALLOY,12,5)
        if craft in ("research","lodge"):scope((0,3.171,-.387),.216,1.472)
        else:armillary((0,3.399,-.387),.566)
    elif craft in ("loom","range","exchange"):
        for s in SIDES:
            p=(s*.561,2.157,-.342)
            reel(p,.322,1.151,IVORY if craft=="range" else COPPER if s<0 else JADE)
            cyl(p,(s*.561,3.463,-.342),.061,GOLD,ALLOY,8)
        cyl((-.608,3.416,-.342),(.608,3.416,-.342),.048,IRON,ALLOY,8)
    else:
        for s in SIDES:
            x=s*.585
            turn((x,2.02,-.37),[(0,.303),(.883,.311),(1.073,.181),(1.110,.082)],
                 JADE if craft=="nursery" else INK,ENAMEL,12)
            for y in (2.439,2.828):
                cyl((x,y,-.37),(x,y+.047,-.37),.324,GOLD,ALLOY,12)
            tube([(x,3.119,-.37),(x,3.29,-.37),(x*.823,3.42,-.37),(0,3.42,-.37)],
                 .045,GOLD,ALLOY,8)
            dial((x,2.657,-.081),.114)


def outfit(craft):
    with level(CORE):rooftop(craft)
    with place((.738,.686,1.578)), level(MIDDLE):
        worktop(craft)
