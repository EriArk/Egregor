# SPDX-License-Identifier: GPL-3.0-or-later
"""Handmade dough, transfer pan and local dishes from plaza/recipe.gd."""
from join import *

CRUST = "c95622"
SUGAR = "ffeba5"
BUTTER = "ffb54b"
PAPER = .040


def dough():
    # Exact normalised height of one rising portion. The host compresses the
    # mass from above while broadening its base, keeping board contact fixed.
    turn(O,[(0.,.073,.66),(.011,.098,.83),(.029,.102,.94),
            (.049,.084),(.063,.052),(.069,.0)],"ffeab4",CANVAS,18,False,(1,.89))


def carrier(dish=None):
    # One rigid casting, including the food: bake contact against the actual
    # batch and let the existing transfer drive carry it in a single draw.
    plate_y(cut(0,0,.623,.197,.048),0,.031,GRAPHITE,INOX)
    plate_y(cut(0,0,.589,.168,.044),.031,.037,DULL,BARK)
    for s in SIDES:
        box((0,.033,s*.176),(1.127,.046,.028),DULL,ALLOY,.007)
        box((s*.574,.038,0),(.029,.049,.261),DULL,ALLOY,.007)
        loop((s*.374,.036,.189),.095,.055,.012,GILT)
    plate_y(cut(0,0,.526,.144,.013),.037,PAPER,MILK,MILK,CLOTH)
    if dish is None: dish = orchard
    for x,z,angle in BATCHES[dish]:
        with place((x,PAPER,z),yaw(angle)):
            dish(oven=True)


def serving():
    # A sliding drawer, fired enamel border, three glazed porcelain plates.
    plate_y(cut(0,0,.727,.224,.054),0,.035,CHERRY,MAPLE,WOOD)
    plate_y(cut(0,0,.708,.209,.045),.035,.04,GLAZED,GLAZED,TINT)
    loop((0,.02,.218),.139,.049,.011,GILT)
    for x in (-.562,.55):
        box((x,-.005,0),(.085,.017,.362),DULL,ALLOY,.005)
        for z in (-.143,.143):
            box((x,-.018,z),(.069,.028,.05),GRAPHITE,ALLOY,.005)
    for s in SIDES:
        plank((0,.034,.215*s),(1.324,.014,.014),GILT,ALLOY)
        plank((s*.716,.034,0),(.014,.014,.333),GILT,ALLOY)
    for i in (-1,0,1):
        x=i*.458
        turn((x,0,0),[(.04,.138,.73),(.059,.196),(.088,.208),
                      (.09,.19),(.061,.151),(.061,0)],"fff2d2",ENAMEL,20,False,(1.,.921))
        turn((x,0,0),[(.077,.207),(.088,.209),(.091,.193)],GILT,ALLOY,20,False,(1.,.921))


def leaf(p,s,a,c=STEM):
    with place(p,yaw(a)):
        with place(O,pitch(-.329)):
            ell(O,(s*.36,s*.105,s),c,ENAMEL,7,4,.19)
            cyl((0,s*.1,-s*.7),(0,s*.1,s*.66),s*.046,"c7ce64",ENAMEL,5)


def berry(p,r,c):
    ell(p,(r,r*.927,r),c,ENAMEL,8,5,.42)
    x,y,z=p
    ell((x-r*.31,y+r*.653,z+r*.449),(r*.21,r*.13,r*.142),MILK,ENAMEL,5,3)


def orchard(oven=False):
    # Half-moon pie with a fork-crimped seam, pear leaf and currant glaze.
    m=meshes[PROOF if oven else BREAD]
    row0=[]
    for i in range(17):
        a = pi*i/16
        x = .174*cos(a)
        row=[]
        for j in range(11):
            b = pi*j/10
            y = .031+.094*sin(a)*sin(b)
            z = -.085+.092*(1.-cos(b))*sin(a)
            row.append(m.vertex((x,y,z),norm((cos(a),sin(a)*sin(b),-cos(b)*sin(a))),
                                shade("ffaf49",.79+.21*sin(b)),x,y))
        if row0: m.connect(row0,row)
        row0=row
    # The foot and front roll are the same half disc.
    outline = [(.184*cos(t),-.09+.206*sin(t)) for t in [pi*j/18 for j in range(19)]]
    plate_y(outline,0,.036,CRUST,BUTTER,BREAD)
    for j in range(15):
        t = (j+.5)*pi/15
        with place((.174*cos(t),.039,-.083+.186*sin(t)),yaw(pi*.5-t)):
            ell(O,(.016,.013,.026),SUGAR,BREAD,7,4,.31)
    if oven:
        # Currant filling showing through the vents. The fresh leaves and
        # whole berries are added on the serving plate.
        for i in range(-1,2):
            with place((.069*i,.120-.008*i*i,.005),roll(-.23*i)):
                with place(O,yaw(.34)):
                    ell(O,(.019,.010,.041),SUGAR,BREAD,9,4)
                    ell((0,.004,0),(.011,.009,.032),"a62a42",ENAMEL,8,4)
        return
    for x in (-.083,-.024,.036):
        with place((x,.127-.016*(x/.08)**2,.012),roll(-x*3.4)):
            with place(O,yaw(.4)):
                ell(O,(.009,.006,.029),CRUST,BREAD,7,4)
    leaf((.083,.12,-.006),.071,1.25)
    berry((.058,.131,.009),.022,RUBY)
    berry((.088,.122,.037),.018,RUBY)


def autumn(oven=False):
    # Separate rounded lobes and browned ridges of a pumpkin bun.
    for i in range(9):
        with place(O,yaw(i*tau/9)):
            if oven:
                ell((0,.069,.072),(.046,.069,.063),"ff902a",PROOF,8,5,.42)
                ell((0,.130,.071),(.010,.009,.026),SUGAR,BREAD,6,3,.23)
            else:
                ell((0,.069,.077),(.05,.069,.069),"ff902a",BREAD,10,6,.42)
                ell((0,.124,.071),(.009,.009,.031),SUGAR,BREAD,7,4,.23)
    turn(O,[(0,.101),(.117,.061),(.13,.025)],CRUST,BREAD,12)
    turn((0,.119,0),[(0,.026),(.019,.018),(.049,.013)],WALNUT,BREAD,8)
    if not oven: leaf((-.052,.148,.007),.067,-1.3)


def dumpling():
    turn(O,[(0,.063,.67),(.02,.079,.85),(.057,.078),
         (.091,.055),(.125,.019,.92),(.13,0)],GLAZED,BREAD,14,False)
    for i in range(9):
        with place(O,yaw(i*tau/9)):
            tube([(-.005,.122,.014),(.011,.09,.052),(.015,.061,.073)],
                  [.008,.009,.004],"f5d89b",BREAD,5)
    berry((0,.121,.01),.014,"e29f31")


def reed(oven=False):
    # Pleated rice dumplings in a folded leaf boat.
    if oven:
        # Steam individually in little flared leaf cups before pairing.
        turn(O,[(0,.078,.67),(.013,.095),(.041,.105),(.043,.098),
                (.014,.087),(.014,0)],"639441",ENAMEL,12,False)
        for s in SIDES:
            with place((s*.092,.049,0),roll(s*1.15)):
                ell(O,(.041,.008,.033),STEM,ENAMEL,8,4,.24)
        with place((0,.014,0)):
            dumpling()
        return
    plate_y(cut(0,0,.15,.112,.05),0,.014,"326752","699d4d",ENAMEL)
    for s in SIDES:
        with place((s*.067,.012,0),yaw(s*.4)):
            dumpling()
        with place((0,.023,s*.093),pitch(-s*.24)):
            ell(O,(.131,.021,.03),STEM,ENAMEL,10,4,.29)
        with place((s*.136,.041,0),roll(s*.65)):
            ell(O,(.063,.014,.039),STEM,ENAMEL,8,5,.21)


def prism(oven=False):
    # Faceted wafers with layers of cream, silver basil and blue starberries.
    if oven:
        # The six points of the wafer iron leave a star on the upper face.
        # Stack the warm hexagons dry, before the cold filling and garnish.
        for i in range(3):
            with place((0,i*.031,0),yaw(i*.42)):
                turn(O,[(0,.119,.59),(.012,.135),(.026,.131),(.031,.113)],"efa44f",PROOF,6)
        with place((0,.093,0),yaw(.84)):
            for i in range(6):
                with place(O,yaw(i*pi/3)):
                    plate_y([(-.019,.041),(0,.027),(.019,.041),(0,.095)],
                            0,.009,CRUST,SUGAR,BREAD)
            turn(O,[(0,.033),(.010,.030),(.021,.019)],"7167eb",ENAMEL,6)
        return
    for i in range(3):
        with place((0,i*.037,0),yaw(i*.42)):
            turn(O,[(0,.145,.66),(.013,.161),(.023,.149)],"efa44f",BREAD,6)
            turn(O,[(.023,.134),(.031,.139),(.038,.114)],MILK,BREAD,6)
    for i in range(6):
        with place(O,yaw(i*pi/3)):
            turn((0,.109,.1),[(0,.032),(.022,.029),(.053,0)],"79e8ed",ENAMEL,5,False)
    leaf((.036,.127,.028),.054,1.058,"c4ebbe")
    for a in (0.,2.1,4.2):
        berry((.036*cos(a),.13,.036*sin(a)),.031,"7167eb")


def fen(oven=False):
    # A rice cake bound in reeds. The plum centre peeps through the cream.
    turn(O,[(0,.107,.68),(.014,.126),(.092,.128),(.111,.118),(.122,.109)],
         "eed290",PROOF if oven else BREAD,17)
    for i in range(14):
        with place(O,yaw(i*tau/14)):
            box((0,.055,.123),(.054,.089,.011),shade(STEM,rr(.76,1.)),ENAMEL,0 if oven else .006)
    for y in (.035,.07):
        hoop((0,y,0),.13,.005,SUGAR,BREAD,18,5)
    if oven:
        # A raised crust around the plum preserve, no cream in the oven.
        hoop((0,.120,0),.088,.017,BUTTER,PROOF,18,6)
        turn((0,.122,0),[(0,.073),(.011,.068),(.019,.048)],"953861",ENAMEL,14)
        return
    hoop((0,.117,0),.086,.021,MILK,BREAD,20,7)
    turn((0,.122,0),[(0,.067),(.018,.059)],"953861",ENAMEL,16)
    for i in range(4):
        berry((.045*cos(i*pi/2),.145,.045*sin(i*pi/2)),.023,"ff9420")
    leaf((-.082,.139,-.012),.055,-1.56)


def steppe(oven=False):
    # A scored oval loaf dusted with millet.
    turn(O,[(0,.116,.56),(.024,.154,.84),(.064,.171),(.096,.144),(.127,.075),
            (.131,0)],"ef9830",PROOF if oven else BREAD,18,False,(1.3 if oven else 1,.678))
    for i in range(-2,3):
        if oven:
            # The mouths of the cuts open up as the dough rises. Plant the
            # kernels in the exposed crumb, following the crown at each cut.
            with place((i*.067,.127-.005*i*i,0),roll(-.17*i)):
                with place(O,yaw(.36)):
                    ell(O,(.023,.012,.065),CRUST,BREAD,10,5)
                    ell((0,.006,0),(.016,.010,.053),SUGAR,BREAD,10,4)
                    for j in range(-1,2):
                        ell((.005*(-1)**j,.014,.025*j),(.006,.004,.009),MILK,BREAD,6,3)
            continue
        x=i*.052
        with place((x,.13-.005*i*i,0),roll(-.23*i)):
            with place(O,yaw(.38)):
                ell(O,(.014,.007,.056),SUGAR,BREAD,10,4)
                ell((0,.005,0),(.007,.005,.041),CRUST,BREAD,9,4)
                for j in range(3):
                    ell((.023,-.001,-.026+j*.021),(.005,.005,.008),MILK,BREAD,6,3)


def ember(oven=False):
    # The hearth cakes have a dark-fired rim, a spiral of honey and split fig.
    turn(O,[(0,.117,.56),(.009,.142),(.063,.151),(.084,.131),(.094,.117)],
         "9f3f23",PROOF if oven else BREAD,19,True,(.88,.88) if oven else (1,1))
    for i in range(12):
        with place(O,yaw(tau*i/12)):
            ell((0,.078,.106 if oven else .123),(.033,.023,.028),CRUST,BREAD,7,4,.39)
    if not oven:
        tube([(.103*t/48*cos(t*.29),.097,.103*t/48*sin(t*.29))
              for t in range(49)],.006,YOLK,ENAMEL,5)
    for s in SIDES:
        with place((s*(.044 if oven else .039),.116,0),roll(-s*.523)):
            ell(O,(.043,.034,.06),"6c2848",ENAMEL,10,5)
            ell((0,.019,0),(.039,.021,.058),"f2794c",BREAD,10,4)
            for j in range(4):
                height = (.035,.038,.038,.036)[j] if oven else .039
                ell((.011*(-1)**j,height,j*.016-.029),(.004,.003,.006),MILK,BREAD,5,3)


# (X, Z, yaw) on the same parchment. The portions illustrate a single
# working turn, independent of either the stock or the served plate count.
BATCHES = {
    orchard: ((-.238,-.011,.12),(.238,-.014,-.14)),
    autumn:  ((-.328,0,.19),(0,0,-.07),(.328,0,.34)),
    reed:    ((-.375,-.018,.14),(-.125,.018,-.27),(.125,-.017,.34),(.375,.018,-.11)),
    prism:   ((-.331,0,.22),(0,0,-.18),(.331,0,.36)),
    fen:     ((-.334,0,-.11),(0,0,.19),(.334,0,-.24)),
    steppe:  ((-.252,-.006,-.11),(.252,.006,.13)),
    ember:   ((-.336,0,-.36),(0,0,.12),(.336,0,.47)),
}
