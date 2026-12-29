# SPDX-License-Identifier: GPL-3.0-or-later
"""Seven coastal relatives of the native grove families. Seed cups and
strand fragments are separate rooted models. Mature plants face inland."""
from beach import *

# Drowned wood, shaded leaf, young leaf, local fruit, whorl and its pith.
PALETTES = {
    "orchard": ("80472f","197b63","addc48","ffe169","d74935","ffd26a"),
    "autumn": ("69373c","a42931","ff9932","ffda68","248581","ffd57b"),
    "fen": ("5c344a","1c7180","65dca3","95ffe5","a04e88","60f7f2"),
    "reed": ("794a2d","258466","c3d956","f79a59","bf3556","ffe691"),
    "prism": ("493576","345fe6","60fff2","ff8bde","864ac3","7ffae6"),
    "steppe": ("754530","ac6829","f9cb54","ffe7ad","237e8b","fff3bd"),
    "ember": ("37233d","a52028","ff571d","ffb732","df4a16","ffce50"),
}
SERRATE = (.13,.63,.39,1.,.73,.93,.045)
SPEAR = (.25,.63,.72,.51,.018)
FAN = (.13,.41,.86,1.,.093)


def orchard(dark, leaf, berry):
    # Rounded wax leaves and pendulous bunches of three grapes.
    for i in range(8):
        a = i*2.398+.193
        height = .139+.171*(cos(a)**2)
        path = frond((0,.014,0),a,.266+.04*sin(i*1.96),height,.093,
                     .086,leaf if i%3 else dark,WAX,(.16,.32,.786,1.,.951,.07))
        if i%2:
            q = path[-2]
            for j in range(3):
                p = stem(q,2.4*j,.029,-.015-j*.035)
                bead(p,.043-.003*j,.042-.002*j,berry if j!=1 else "f17e43",BUD)
    for s in (-1,1):
        a = .0 if s>0 else pi
        frond((0,.025,.0),a,.209,.386,.083,.061,dark,WAX,FAN)


def autumn(dark, leaf, berry):
    # Flat, repeatedly forked wrack and paired air bladders. Each
    # terminal wing grows from the actual knee of the central blade.
    for i in range(6):
        a = i*2.405+.082
        ink = leaf if i%2 else dark
        height = .101+.234*cos(a)**2
        path = frond((0,.014,0),a,.234,height,.037,.051,ink,LEAF,SERRATE)
        for k in (-1,1):
            start = path[3 if k<0 else 4]
            frond(start,a+k*.89,.151,.067+.037*k,.029,.033,ink,LEAF,(.31,.92,1.,.094))
            pod = bead if k>0 else point
            pod(madd(start,Y,.012),.027,.045,berry,WAX,direction_shift(a,.018),5)


def direction_shift(a,d):
    return scale(direction(a),d)


def fen(dark, leaf, berry):
    # Low, bent knee roots carry pairs of drooping willow tassels.
    for side in (-1,1):
        for j in range(2):
            a = (.0 if side>0 else pi)+(.38 if j else -.51)
            heel = stem(O,a,.116,.169)
            top = stem(O,a,.187,.441 if j else .326)
            elbow = stem(top,a,.092,-.03)
            tube([(0,.0,0),heel,top,elbow],[.026,.018,.015,.011],dark,STEM,5)
            for k in range(3):
                z = a-.976+.954*k
                tail = frond(elbow,z,.079,-.143-.055*(k%2),.042,
                             .028,leaf if k!=2 else dark,LEAF,FAN)
                lantern = bead if k==1 else point
                lantern(tail[-1],.021,.041,berry,BUD,sides=4)
        frond((0,.019,.01),side*1.32,.323,.034,.086,.073,leaf,WAX)


def reed(dark, leaf, berry):
    # Folded rush blades reach past the brown velvet seed flags.
    for i in range(13):
        a = i*2.39+.36
        h = .077+.358*cos(a)**2
        frond((.02,.014,0),a,.184+.125*sin(a)**2,h,.099,.025,
              leaf if i%3 else dark,LEAF,SPEAR,.34*cos(i))
    for i in range(3):
        a = [pi+.38,-.124,pi-.617][i]
        waist = stem(O,a,.211,.331+.042*i)
        stalk = stem(waist,a,.012,.166)
        tube([O,stem(O,a,.16,.132),waist,stalk],[.014,.012,.01,.005],leaf,STEM,4)
        bead(mix(waist,stalk,.42),.033,.104,"b66136",WAX,direction_shift(a,.012),6,.74)
        point(stalk,.019,.051,berry,BUD,sides=5)


def prism(dark, leaf, berry):
    # Salt facets rise in open fans like the long crystals inland.
    for i in range(11):
        a = i*2.4
        r = .071+.021*(i%3)
        h = .104+.273*cos(a)**2+.04*sin(i*4.3)
        heel = stem(O,a,.036,.0)
        end = stem(heel,a,.173+.043*(i%3),h)
        point(mix(heel,end,.52),r,h*.53,leaf if i%2 else dark,WAX,
              direction_shift(a,.091+.021*(i%3)),5)
        point(end,.027,.049,berry if i%4==0 else AQUA,BUD,direction_shift(a,.021),4)
        frond(heel,a+.34,.301,.061,.083,.044,dark if i%2 else leaf,LEAF,FAN)


def steppe(dark, leaf, berry):
    # A windswept comb of dry seed oats, each barb individually folded.
    for i in range(9):
        a = i*2.4
        frond((0,.014,0),a,.341,.047+.13*cos(a)**2,.126,
              .037,dark if i%3==0 else leaf,LEAF,SPEAR,.42)
    for i in range(4):
        s = -1 if i%2 else 1
        a = (.0 if s>0 else pi)+(.46 if i<2 else -.41)
        first = stem(O,a,.143,.164)
        top = stem(O,a,.25,.343+.038*i)
        tube([O,first,top],[.014,.012,.006],dark,STEM,4)
        for j in range(6):
            at = mix(first,top,.26+.136*j)
            tip = direction_shift(a+(-1 if j%2 else 1)*.89,.035)
            point(add(at,tip),.017,.052,berry if j%2 else leaf,LEAF,tip,4)


def ember(dark, leaf, berry):
    # Splayed clinker rose. A charred folded husk around the hot bud.
    for i in range(12):
        a = i*2.39
        height = .089+.27*cos(a)**2
        start = stem(O,a,.084,-.012)
        path = frond(start,a,.223,height,.062,.067,dark,WAX,(.34,.972,1.,.719,.03))
        point(path[3],.049,.074,leaf,WAX,direction_shift(a,.041),5)
        point(path[4],.024,.044,berry,BUD,direction_shift(a,.019),4)
    for i in range(3):
        a = i*2.18-.26
        frond(O,a,.294,.04,.096,.071,leaf,LEAF,FAN)


def fallen(kind, wood, dark, leaf, berry, husk, pith):
    # Material still recognisable where the run-up left a broken branch.
    floodwood(wood,leaf,dark,berry)
    base = (-.074,.05,.009)
    if kind=="orchard":
        frond(base,2.431,.212,.042,.053,.094,leaf,WAX,FAN)
        for j in range(4):
            bead(stem(base,j*2.19,.064,.017+.019*j),.043,.045,husk if j%2 else berry,WAX)
    elif kind=="autumn":
        for i in range(3):
            frond(base,1.32+.62*i,.241,.008,.051,.039,leaf if i else dark,LEAF,SERRATE)
        point(madd(base,Y,.041),.031,.054,berry,BUD,sides=4)
    elif kind=="fen":
        for i in range(4):
            a = i*2.41
            q = stem(base,a,.116,.094)
            stem_end = stem(q,a,.092,-.05)
            tube([base,q,stem_end],[.018,.012,.007],leaf,STEM,3)
            point(stem_end,.019,.027,berry,BUD,sides=4)
    elif kind=="reed":
        for i in range(4):
            frond(base,i*2.35,.201,.058+i*.029,.069,.022,dark if i==3 else leaf,LEAF)
        point((.058,.073,.092),.052,.029,berry,WAX,(-.071,0,.019))
    elif kind=="prism":
        for i in range(4):
            a = i*2.31
            point(stem(base,a,.077,.039),.047,.076,leaf if i%2 else dark,
                  WAX,direction_shift(a,.071),5)
        frond(base,1.273,.172,.064,.019,.051,berry,LEAF,FAN)
    elif kind=="steppe":
        for i in range(5):
            a = 1.313+i*.579
            frond(base,a,.239,.031,.091,.017,pith if i%2 else leaf,LEAF,(.4,1.,.09))
            point(stem(base,a,.205,.069),.014,.022,leaf,WAX,direction_shift(a,.032),4)
    else:
        for i in range(3):
            q = stem(base,2.412*i,.095,-.031)
            point(q,.058,.091,wood,BARK,direction_shift(i,.027),6)
            point(madd(q,Y,.062),.026,.042,leaf,BUD,sides=4)


SPECIES = dict(orchard=orchard,autumn=autumn,fen=fen,reed=reed,
               prism=prism,steppe=steppe,ember=ember)


def grow(kind,small):
    wood,dark,leaf,berry,husk,pith = PALETTES[kind]
    sand(wood,dark,small)
    if small:
        fallen(kind,wood,dark,leaf,berry,husk,pith)
    else:
        SPECIES[kind](dark,leaf,berry)
        fruit(wood,leaf,husk,pith)
