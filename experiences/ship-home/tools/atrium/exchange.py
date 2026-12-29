# SPDX-License-Identifier: GPL-3.0-or-later
"""The single trade counter, from pressure seals down to the balance chains."""
from fittings import *


def balance():
    """Beam on a fork with two brass bowls. The right pan holds weights."""
    top((0,.029,0),(.642,.058,.292),DARKWOOD,WOOD,.048)
    top((0,.062,0),(.603,.018,.256),BRASS,ALLOY,.054)
    turn((0,.07,0),[(0,.074),(.034,.052),(.05,.025),(.39,.017),(.46,.029)],
         EDGE,ALLOY,12)
    for s in SIDES:
        beam((0,.513,.021*s),(s*.267,.509,.021*s),.021,.016,EDGE,ALLOY,.004)
    disc((0,.51,.043),.053,BRASS,ALLOY,.085,16)
    disc((0,.51,.049),.031,AQUA,LIT,.011,12)
    for s in SIDES:
        x = s*.209
        ell((x,.51,0),(.022,.022,.033),EDGE,ALLOY,8,5)
        for j in range(3):
            a = j*tau/3
            cyl((x,.505,0),(x+.112*sin(a),.202,.112*cos(a)),.003,BRASS,ALLOY,4)
        turn((x,0,0),[(.148,.066),(.164,.084),(.198,.115),(.203,.106),(.16,.066)],
             GOLD,ALLOY,18)
    for j in range(2):
        turn((.184+j*.061,.165,0),[(0,.029),(.05+.022*j,.022),(.054+.022*j,.012),
                                   (.066+.022*j,.016)],PEWTER,ALLOY,8)


def receiver():
    # The small pedestal and bank of three worn ivory keys face the pilot.
    top((0,.031,0),(.426,.068,.296),NAVY,ENAMEL,.06)
    top((0,.074,0),(.387,.021,.256),EDGE,ALLOY,.057)
    slab((0,.169,-.023),(.111,.211,.127),PEWTER,ALLOY)
    with place((0,.222,.006),pitch(-.657)):
        for z,w,h,d,c,m in ((0,.467,.34,.079,WHITE,COAT),(.041,.427,.297,.034,BRASS,ALLOY),
                            (.061,.407,.277,.031,INK,ENAMEL)):
            plate((0,0,z),(w,h,d),c,m,.049,.011,3)
        with place((-.107,.006,.078)):
            exchange_icon(O,.165)
        for i in range(6):
            w = (.104,.077,.128,.096,.139,.069)[i]
            box((.016+w*.5,.076-i*.029,.079),(w,.011,.003),MILK if i<2 else AQUA,LIT,0)
        for i in range(3):
            slab((.136*(i-1),-.122,.09),(.104,.039,.044),FOAM if i else HONEY,ENAMEL,.012,.004)


def paper():
    # Animated manifest, including the divider, folded edge and round seal.
    top((0,0,0),(.347,.018,.214),WINE,ENAMEL,.019)
    box((0,.013,0),(.329,.012,.186),FOAM,PLAIN,.004)
    for j in range(6):
        w = rr(.09,.18)
        box((.111-w*.5,.02,-.061+j*.024),(w,.0016,.006),TILE,ENAMEL,0)
    cuff((-.113,.021,.043),.026,.005,WINE,ENAMEL,10)
    box((.0,.022,-.083),(.288,.006,.012),EDGE,ALLOY,0)


def shutter():
    """Rolled awning, blind side wings and double-sided address board."""
    for s in SIDES:
        x = 1.303*s
        turn((x,.77,-.213),[(0,.071),(.09,.087),(.187,.046),(.93,.046),(1.08,.079),
                              (1.203,.074)],REDWOOD,WOOD,12)
        for y,r in ((.859,.091),(1.673,.063),(1.836,.099)):
            cuff((x,y,-.213),r,.039,EDGE,ALLOY,12)
        # Brass awning stays, with a turned milk-glass finial.
        tube([(x,1.486,-.213),(x,1.491,-.023),(x,1.54,.151),(x,1.696,.27),(x,1.923,.349)],
             .026,GOLD,ALLOY,8)
        cyl((x,.788,-.213),(x,1.661,-.213),.013,GOLD,ALLOY,7)
        bell_lamp((x*.72,1.668,.005),.33,.666)
    top((0,1.979,-.103),(3.296,.142,1.428),DARKWOOD,WOOD,.263,.027)
    top((0,2.041,-.103),(3.422,.099,1.544),EDGE,ALLOY,.292,.021)
    top((0,2.101,-.103),(3.361,.115,1.481),WHITE,COAT,.259,.021)
    top((0,2.181,-.103),(3.141,.101,1.298),WHITE,COAT,.279,.023)
    for s in SIDES:
        # Address plate. Front face of this sign at z=-2.982.
        with place((0,2.14,.655 if s==1 else -.854),yaw(0 if s==1 else pi)):
            plate(O,(2.709,.644,.107),BRASS,ALLOY,.214,.027,4)
            plate((0,0,.047),(2.627,.59,.064),BLACK,ENAMEL,.197,.019,4)
            strip((0,0,.081),2.492,.503,.165,.013,EDGE,ALLOY,6)
            if s==1:
                exchange_icon((-.916,0,.084),.341)
                exchange_icon((.916,0,.084),.341)
            else:
                exchange_icon((0,0,.084),.386)
                for end in SIDES:
                    for j in range(3):
                        box((end*(.42+j*.22),0,.081),(.143,.019,.009),BRASS,ALLOY,0)
    for s in SIDES:
        # Scalloped silk edging and heavy end caps.
        with place((1.527*s,2.033,-.119),yaw(pi*s*.5)):
            slab((0,0,.142),(1.018,.233,.088),WHITE,COAT,.085)
            strip((0,0,.189),.961,.179,.073,.014,GOLD)
    for k in range(-5,6):
        slab((k*.237,1.883,.535),(.236,.182,.069),FOAM if k%2 else WHITE,
             ENAMEL if k%2 else COAT,(.02,.02,.082,.082),.012)


def kiosk():
    with place((0,0,-3.69)):
        # Clerk's footwell is inset, the sales counter does not float.
        top((0,.064,-.782),(2.652,.128,1.029),DARKWOOD,WOOD,.173)
        top((0,.191,-.678),(2.209,.131,.742),OAK,WOOD,.119)
        top((0,.256,-.678),(2.168,.02,.729),OCEAN,CANVAS,.118)
        top((0,.125,0),(2.946,.23,.728),NAVY,ENAMEL,.157)
        top((0,.177,0),(3.005,.087,.764),EDGE,ALLOY,.167)
        top((0,.428,0),(2.958,.484,.722),WHITE,COAT,.151)
        for s in SIDES:
            # Walnut flutes on the corner, matching the handrail at the back.
            for i in range(6):
                x = s*(.736+.103*i)
                box((x,.437,.369),(.083,.396,.038),REDWOOD,WOOD,.013)
            for y in (.256,.626):
                box((s*.953,y,.382),(.818,.039,.052),BRASS,ALLOY,.01)
            with place((s*1.457,.4,0),yaw(s*pi/2)):
                slab((0,0,0),(.401,.311,.074),NAVY,ENAMEL)
                strip((0,0,.041),.362,.275,.048,.014,GOLD)
                exchange_icon((0,0,.045),.166)
        plate((0,.435,.378),(1.126,.386,.066),BLACK,ENAMEL,.146,.021,4)
        strip((0,.435,.414),1.064,.337,.137,.021,EDGE)
        for s in SIDES:
            lens((s*.411,.435,.428),.032,AQUA)
        slab((0,.444,.427),(.582,.105,.037),PEWTER,ALLOY,.047)
        box((0,.444,.451),(.47,.033,.021),AQUA,LIGHT,.009)
        # Knuckle rail, pad, ticket slot and horizontal work lamp.
        top((0,.677,0),(3.084,.082,.788),EDGE,ALLOY,.159)
        top((0,.736,0),(3.12,.067,.816),OAK,WOOD,.166,.021)
        top((0,.773,.023),(1.077,.012,.629),OCEAN,CANVAS,.049)
        with place((0,.782,.023),pitch(-pi/2)):
            strip(O,1.029,.572,.039,.008,EDGE)
        top((0,.764,.38),(.65,.076,.14),BRASS,ALLOY,.052)
        box((0,.792,.406),(.434,.029,.071),BLACK,ENAMEL,.01)
        box((0,.798,.429),(.319,.018,.034),AQUA,LIGHT,.006)
        for s in SIDES:
            for x in (.659,1.249):
                rivet((s*x,.698,.389),.017)
        with place((-1.034,.771,.124)):
            balance()
        with place((.852,.771,.091),yaw(-.179)):
            receiver()
        # Service flag, consumables and a neatly bound stack of manifests.
        for i in range(3):
            with place((1.177,.797+.043*i,.174),yaw(rr(-.149,.115))):
                box(O,(.231,.038,.222),FOAM,PLAIN,.004)
                box((0,.016,0),(.235,.012,.227),RUSSET,WOOD,.004)
        for s in SIDES:
            # Ends of the kiosk where the pressure stanchions attach.
            top((1.195*s,.358,-.707),(.346,.619,.772),WHITE,COAT,.085)
            top((1.195*s,.684,-.707),(.388,.061,.805),OAK,WOOD,.089)
            with place((.89*s,.11,-.746),yaw(-s*pi/2)):
                trunk(O,.568,.357,.33,LAGOON if s==1 else WINE)
        shutter()
