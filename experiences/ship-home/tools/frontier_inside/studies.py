# SPDX-License-Identifier: GPL-3.0-or-later
"""The civil registry, optical laboratory and glassworkers."""
from joinery_mill import *
from craft import LEFT, RIGHT, display, shelves
from outer import observatory
from outer.watch import _atlas
from west import workshop


def scrolls(p):
    with place(p):
        turn(O,[(0,.196),(.12,.211),(.329,.236)],TEAL,ENAMEL,12)
        cuff((0,.321,0),.253,.042,GOLD,ALLOY)
        for j in range(6):
            a=tau*j/6
            with place((.137*cos(a),.069,.137*sin(a)),yaw(-a)),place(B=roll(-.144)):
                h=rr(.548,.832)
                cyl(O,(0,h,0),.062,CREAM,CANVAS,9)
                cuff((0,.451,0),.063,.086,RED if j%2 else TEAL,ENAMEL,9)
                hoop((0,h,0),.037,.008,OCHRE,WOOD,9,4)


def council():
    with place(LEFT):
        # The original Lantern observation-salon planetary stand.
        with place(O,village.uniform(.964)):
            observatory.orrery()
        with place((0,1.138,0),roll(-.441)):
            hoop(O,.703,.022,GOLD,ALLOY,28,5)
    with place(RIGHT):
        shelves([.144,.674,1.23,1.761],DARK)
        for k,y in enumerate((.144,.674,1.23)):
            for j in range(12):
                x=(j-5.5)*.139
                h=rr(.293,.451)
                hue=choose([INDIGO,RED,TEAL,'634277',OAK])
                with place((x,y,-.483),roll(.137 if k==1 and j>8 else .0)):
                    board((0,h*.5,0),(.127,h,.296),hue,CANVAS,.01)
                    for a in (.068,.147,.837):
                        board((0,h*a,.149),(.123,.016,.013),GOLD,ALLOY)
                    if j%3==0:
                        village.diamond((0,h*.544,.148),.049,CREAM,PLAIN)
        display('council',(0,1.76,-.53),.915)
        scrolls((.713,.002,.473))
        scrolls((-.771,.002,.123))
        with place((-.078,0,.48),yaw(-.211)),place(B=village.uniform(2.258)):
            _atlas(INDIGO,True)
    return add(LEFT,(0,1.138,0))


def orbit():
    for j in range(2):
        with place(B=roll(-.383+.862*j)):
            with place(B=village.uniform(.964)):
                observatory.field(j+1)


def book():
    with place(B=village.uniform(.792)):
        _atlas(INDIGO,True)


def bottle(p,h,c,lit=False):
    with place(p):
        turn(O,[(0,.087),(.117,.111),(.563*h,.108),(.736*h,.063),(.946*h,.043)],
             c,LIT if lit else ENAMEL,10)
        cuff((0,.96*h,0),.062,.109*h,BRASS,ALLOY,10)
        cuff((0,.318*h,0),.112,.142*h,CREAM,PLAIN,10)


def research():
    with place(RIGHT):
        # Bench microscope. An indexed carousel passes six specimens under
        # the short objective. The open curved frame clears its entire path.
        top((0,.088,.051),(1.57,.176,1.536),INDIGO,ENAMEL,.308)
        top((0,.164,.051),(1.39,.047,1.37),BRASS,ALLOY,.21)
        arc=[(-.02,.183,-.501),(-.02,.764,-.61),(-.02,1.24,-.615),
             (-.02,1.552,-.471),(-.02,1.694,-.172),(-.02,1.694,.347)]
        tube(arc,.149,INDIGO,ENAMEL,12)
        for s in SIDES:
            tube([add(p,(s*.146,0,0)) for p in arc],.031,GOLD,ALLOY,7)
        with place((-.02,1.695,.283),roll(.417)):
            turn(O,[(-.683,.161),(-.471,.171),(-.332,.271),(.281,.252),
                    (.429,.127),(.591,.116)],TEAL,ENAMEL,18)
            for y,r in ((-.657,.186),(-.422,.232),(.031,.284),(.292,.267),(.61,.158)):
                cuff((0,y,0),r,.069,GOLD,ALLOY)
            cuff((0,-.703,0),.115,.061,AQUA,LIGHT)
            dial((0,.157,.28),.093)
        cuff((0,.273,.108),.349,.19,INK,ALLOY)
        cuff((0,.492,.108),.109,.328,BRASS,ALLOY)
        for i in range(5):
            lens((.147*(i-2),.099,.832),.036,AQUA if i!=1 else HONEY)
        workshop.oil_can((.933,.001,.597))
    with place(LEFT):
        shelves([.166,.806,1.419],TEAK)
        colors=[TEAL,'e25374',INDIGO,'94c35b','f9a24f',AQUA]
        for j,y in enumerate((.166,.806,1.419)):
            for i in range(6):
                bottle(((i-2.5)*.261,y,-.536),rr(.327,.497),colors[(i+j)%6],i==(3*j)%5)
        with place((-.419,0,.446),yaw(.18)):
            display('research',O)
        with place((.676,0,.24),yaw(.317)):
            board((0,.308,0),(.49,.616,.567),TEAL,ENAMEL,.026)
            workshop.drawers((0,.063,.287),.454,3,.16)
            dial((0,.719,.136),.162,-.54)
            board((0,.643,.021),(.313,.064,.319),BRASS,ALLOY,.009)
    return add(RIGHT,(0,.493,.108))


def specimens():
    cuff(O,.602,.085,INK,ENAMEL,32)
    hoop((0,.027,0),.589,.034,BRASS,ALLOY,32,6)
    for j,c in enumerate((AQUA,HONEY,MINT,'ec6489','8d90ff','e5812c')):
        with place(O,yaw(j*tau/6)):
            bottle((0,.044,.413),.293,c,True)


def test_tubes():
    for i,c in enumerate((TEAL,RED,INDIGO)):
        with place(((i-1)*.086,.001,0),village.uniform(.329)):
            bottle(O,.519,c,True)


def goblet(p,c,h):
    with place(p,village.uniform(h)):
        turn(O,[(0,.311),(.047,.323),(.114,.056),(.437,.044),(.457,.174),
                (.629,.28),(.866,.341),(.973,.327),(.984,.304),(.867,.301),
                (.639,.238),(.498,.037)],c,ENAMEL,10)
        for y,r in ((.093,.174),(.427,.084),(.977,.323)):
            hoop((0,y,0),r,.022,GOLD,ALLOY,10,4)


def glass():
    # A jewelled chandelier over a polished grinding wheel.
    with place(LEFT):
        top((0,.083,0),(1.776,.167,1.468),INDIGO,ENAMEL,.451)
        with place((0,.169,0)):
            cuff((0,.067,0),.671,.164,COPPER,ALLOY,22)
            cuff((0,.132,0),.617,.107,'5ed4de',LIT,20)
            for s in SIDES:
                x=s*.823
                cyl((x,.016,0),(x,1.798,0),.046,BRASS,ALLOY)
                for h in (.161,.344,1.552,1.744):
                    cuff((x,h,0),.078,.038,TEAL,ENAMEL,10)
                beam((x,1.787,0),(0,2.021,0),.071,.061,GOLD,ALLOY)
                jewel((x,1.872,0),.105,.286,'e773da')
        cuff((0,2.104,0),.096,.167,GOLD,ALLOY)
        for s in SIDES:
            for j in range(3):
                jewel((s*(.441+.201*j),.339,.524),.11,.361+.131*j,
                      [MINT,'a59bff',AQUA][j])
    with place(RIGHT):
        shelves([.163,.876,1.503],OAK)
        for k,y in enumerate((.163,.876,1.503)):
            for i in range(5):
                h=.432+.09*((k+i)%2)
                c=['6cc7ed','8359c4','27b1b6','f17b8b','b4c1ee'][(k+i)%5]
                goblet(((i-2)*.329,y,-.508),c,h)
        display('glass',(.318,0,.525))
        with place((-.654,0,.119),yaw(.432)):
            turn(O,[(0,.181),(.083,.241),(.329,.314),(.438,.293),(.563,.132),
                    (.823,.122),(.862,.227),(.91,.228)],'844fd7',ENAMEL,14)
            for y,r in ((.105,.244),(.441,.302),(.611,.139),(.859,.226)):
                hoop((0,y,0),r,.019,GOLD,ALLOY,14,5)
    return add(LEFT,(0,1.296,0))


def chandelier():
    cyl((0,.456,0),(0,.837,0),.039,BRASS,ALLOY,9)
    jewel(O,.387,1.427,'70ecff',7)
    for y,r in ((.219,.57),(.527,.37)):
        hoop((0,y,0),r,.028,GOLD,ALLOY,24,6)
    for j in range(8):
        with place(B=yaw(j*pi/4)):
            tube([(0,.736,0),(.37,.527,0),(.57,.219,0)],.026,BRASS,ALLOY,6)
            h=.011 if j%2 else -.328
            cyl((.57,.218,0),(.57,h,0),.011,GOLD,ALLOY,6)
            jewel((.57,h-.14,0),.102,.351,'ac81eb' if j%2 else 'ff76c7')


def prism():
    for i,c in enumerate(('9f83fc',AQUA,'ff87bd')):
        h=.143+.064*(i%2)
        cuff(((i-1)*.109,.014,0),.053,.028,GOLD,ALLOY,7)
        jewel(((i-1)*.109,.023+h*.5,0),.061,h,c)


RECIPES = {
    "glass": (glass, chandelier, prism),
    "research": (research, specimens, test_tubes),
    "council": (council, orbit, book),
}
