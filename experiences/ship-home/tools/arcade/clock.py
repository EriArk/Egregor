# SPDX-License-Identifier: GPL-3.0-or-later
"""A daylight regulator by the door. The long hand is the local skylight."""
from math import pi, tau
from forge import O, box, cyl, place, roll, tube, yaw
from casting import band, disk, rim, slab
from joinery import (BOB, BRASS, CEDAR, COPPER, CREAM, FIR, GOLD, HONEY, HOT, HOUSE, INK, IRON,
                     METAL, MINT, OAK, OPAL, PAINT, PINION, POINTER, SEA, SIDES, SKY, SOAP, SUN,
                     TRIM, WHEEL, WOOD, candle, ellipse, petal, plaque, star)

AXIS = 3.618


def leaves():
    # Centred on local z=.07, flush against the rebate. Two fully inset
    # shoulder windows and cased lower kick plates, safe at camera distance.
    for s in SIDES:
        x = s*.563
        box((x,1.251,.045),(1.116,2.502,.05),OAK,WOOD,.009)
        for i in range(6):
            box((x+(i-2.5)*.179,1.174,.072),(.178,2.25,.038),SOAP,HOUSE,.008)
        for h in (.109,.693,1.22,2.281):
            box((x,h,.091),(1.101,.107,.054),SEA,PAINT,.011)
            slab((x,h,.119),(1.074,.022,.009),BRASS,METAL)
        for side in SIDES:
            box((x+.52*side,1.19,.107),(.077,2.38,.055),FIR,WOOD,.009)
            slab((x+.52*side,1.19,.138),(.022,2.339,.011),BRASS,METAL)
        for h in (.357,1.15,2.101):
            box((s*.93,h,.147),(.375,.088,.039),COPPER,METAL,.009)
            disk((s*.761,h,.157),.051,.019,GOLD,METAL,8)
            disk((s*.89,h,.168),.023,.016,IRON,METAL,8)
        box((x,.225,.103),(.93,.16,.018),HONEY,WOOD,.009)
        for i in range(7):
            disk((x+.13*(i-3),.23,.112),.018,.01,BRASS,METAL,6)
        with place((x,1.749,.091)):
            disk(O,.426,.013,FIR,WOOD,20)
            disk((0,0,.014),.365,.015,"71d0c8",SKY,20)
            rim((0,0,.034),.38,.034,BRASS,METAL,20,5)
            for a in (0,pi/2):
                with place((0,0,.047),roll(a)):
                    slab(O,(.039,.715,.02),SEA,PAINT)
            star((0,0,.062),.182,SUN,HOT,4)
        plaque((s*.237,.988,.097),.17,.38,FIR,WOOD)
        for h in (.848,1.128):
            disk((s*.233,h,.104),.068,.051,COPPER,METAL,10)
        tube([(s*.233,.85,.123),(s*.233,.872,.167),
              (s*.233,1.09,.167),(s*.233,1.119,.123)],.023,GOLD,METAL,8)
        box((s*1.172,1.225,.129),(.164,2.45,.25),CEDAR,WOOD,.022)
        plaque((s*1.172,1.222,.257),.067,2.399,SOAP,TRIM)
    box((0,2.441,.152),(2.576,.223,.284),HONEY,WOOD,.025)
    box((0,2.42,.307),(2.473,.154,.034),SEA,PAINT,.013)
    for x in (-.913,-.741,-.562,.562,.741,.913):
        disk((x,2.43,.328),.034,.026,SUN,HOT,8)
    disk((0,2.396,.307),.322,.062,INK,PAINT,24)
    rim((0,2.396,.359),.31,.03,GOLD,METAL,20)
    for h in (2.391,2.527):
        band([(-.173,h,.392),(0,h-.112,.392),(.173,h,.392)],.052,.026,MINT,HOT)


def daylight():
    with place((0,AXIS,.122)):
        disk(O,1.073,.147,FIR,WOOD,32)
        disk((0,0,.146),.95,.054,"193447",PAINT,32)
        for r,d,c in ((1.012,.06,HONEY),(.946,.034,BRASS),(.685,.022,GOLD),(.398,.022,COPPER)):
            rim((0,0,.205),r,d,c,METAL,36,5)
        for i in range(24):
            with place((0,0,.203),roll(tau*i/24)):
                if i%3==0:
                    petal((0,.672,0),0,.093,.244,SOAP if i!=12 else MINT,OPAL)
                else:
                    slab((0,.806,.008),(.037,.118,.031),GOLD,METAL)
                if i%2==0:
                    disk((0,1.021,.01),.043,.05,CREAM,METAL,8)
        for i in range(12):
            with place((0,0,.206),roll(i*pi/6)):
                petal((0,.087,0),0,.08,.277,"3a9485",PAINT)
        # Long hand, sun and crescent move as a single physical piece.
        slab((0,0,.264),(.045,1.23,.046),GOLD,POINTER)
        with place((0,.547,.301)):
            star(O,.202,GOLD,POINTER,8)
            disk((0,0,.012),.11,.033,SUN,POINTER,16)
        disk((0,-.55,.287),.134,.032,MINT,POINTER,16)
        disk((.049,-.514,.321),.11,.012,INK,POINTER,16)
        disk((0,0,.257),.15,.091,BRASS,METAL,12)
        disk((0,0,.342),.096,.039,HONEY,METAL,12)
        disk((0,0,.38),.051,.019,SUN,HOT,10)


def gear(x,y,r,teeth,mat):
    with place((x,y,.26)):
        rim(O,r*.851,r*.106,BRASS,mat,teeth*2,5)
        for i in range(teeth):
            with place(O,roll(tau*i/teeth)):
                slab((0,r*.97,0),(.073,r*.225,.075),HONEY,mat)
                if not i%3:
                    slab((0,r*.441,0),(.045,r*.81,.043),GOLD,mat)
        disk((0,0,-.07),.098,.139,COPPER,METAL,10)
        disk((0,0,.062),.046,.04,CREAM,METAL,8)


def sidework(s):
    x = 1.714*s
    with place((x,0,.023)):
        box((0,1.49,.079),(.91,2.98,.147),OAK,WOOD,.018)
        plaque((0,1.513,.161),.809,2.694,INK)
        for k in SIDES:
            box((k*.387,1.543,.199),(.071,2.933,.223),CEDAR,WOOD)
            slab((k*.387,1.548,.312),(.026,2.923,.017),BRASS,METAL)
        for h in (.197,.332,2.323,2.948):
            box((0,h,.201),(.886,.093,.225),HONEY,WOOD,.014)
        for a in (-.44,0,.44):
            with place((0,2.179,.17),roll(a)):
                petal(O,pi,.044,1.391 if not a else .646,"4b6571",PAINT,.007)
        dish = ellipse(0,1.181,.194,.32,.352,12,pi,2*pi)
        band(dish,.043,.025,BRASS,METAL)
        for i,k in enumerate(dish):
            if i%2==0:
                disk(k,.027,.04,CREAM,OPAL,7)
        # Escapement pivot and bob are behind the lower sash.
        disk((0,2.153,.201),.12,.091,COPPER,METAL,12)
        slab((0,1.572,.233),(.041,1.179,.04),GOLD,BOB)
        disk((0,1.033,.209),.139,.077,GOLD,BOB,14)
        disk((0,1.033,.289),.089,.015,CREAM,BOB,12)
        for k in SIDES:
            cyl((k*.273,1.381,.223),(k*.273,2.361,.223),.012,COPPER,METAL,6)
            cyl((k*.273,1.381,.223),(k*.273,1.605,.223),.049,BRASS,METAL,8)
        candle((0,2.629,.303),1.127,.168)
        disk((0,3.412,.027),.522,.106,INK,PAINT,20)
        disk((0,4.044,.024),.354,.079,SEA,PAINT,16)
        gear(0,3.412,.378,15,WHEEL)
        gear(0,4.044,.247,9,PINION)
        for k in SIDES:
            cyl((k*.227,3.771,.144),(k*.227,4.507,.144),.036,BRASS,METAL,7)


def gate():
    with place((0,0,5.75),yaw(pi)):
        leaves()
        daylight()
        for s in SIDES:
            sidework(s)
        box((0,4.561,.152),(4.418,.179,.258),CEDAR,WOOD)
        slab((0,4.566,.304),(4.423,.033,.055),GOLD,METAL)
