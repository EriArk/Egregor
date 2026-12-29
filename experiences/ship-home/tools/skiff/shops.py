# SPDX-License-Identifier: GPL-3.0-or-later
"""Twelve afterdecks. Each fits its Crown workshop's actual service."""
from rib import *


def slip():
    # Recovery winch. The hub and its lugs turn inside fixed A-frames.
    for s in SIDES:
        for dz in SIDES:
            f.beam((.788*s,.035,.782*dz),(.821*s,.668,0),.141,.147,RED,IRON,.042)
        disc((s*.567,.651,0),(s,0,0),.186,.355,GUN,IRON,14)
        disc((s*.92,.651,0),(s,0,0),.134,.061,BELL,BRASS,12)
        ring((s*.64,.658,0),f.X,.431,.061,STEEL,PROBE+IRON,16)
        for j in range(6):
            a = tau*j/6
            f.cyl((s*.64,.658,0),(s*.641,.658+.429*cos(a),.429*sin(a)),
                  .036,SALT,PROBE+ENAMEL,7)
    disc((-.649,.658,0),f.X,.286,1.298,BRONZE,PROBE+BRASS,16)
    for j in range(11):
        ring((-.521+j*.105,.658,0),f.X,.299,.055,OCHRE if j%3 else BELL,
             PROBE+BRASS,16,6)
    rail([(-.29,.465,.267),(-.324,.317,.77),(-.689,.324,.932)],.049,AMBER,BRASS)
    f.box((0,.26,.845),(1.595,.194,.175),GUN,IRON,.046)
    for x in (-.57,-.412,.42):
        f.box((x,.371,.841),(.143,.052,.113),WHITE,WORKLIGHT+LIGHT,.02)


def blower():
    # Twin air scrolls, flame arrestors and return manifold.
    for s in SIDES:
        with f.place((0,.606,s*.441),f.roll(-pi/2)):
            f.turn(f.O,[(-.974,.481),(-.863,.464),(-.682,.299),(-.419,.256),
                        (.036,.389),(.423,.256),(.636,.268),(.91,.427)],RED,ENAMEL,16)
            for y in (-.979,.91):
                f.hoop((0,y,0),.443,.054,COPPER,BRASS,16,6)
                disc((0,y,0),f.Y,.351,.035,INK,IRON,12)
                for j in range(5):
                    f.box((.108*(j-2),y+.019,0),(.055,.1,.516),BELL,BRASS,.017)
        f.box((.0,.244,s*.441),(.563,.536,.49),GUN,IRON,.084)
        rail([(s*.37,.627,.466),(s*.39,1.094,.415),
              (s*.42,1.127,-.351),(s*.418,.691,-.462)],.098,SILVER,IRON,8)
    f.box((0,.866,0),(.285,.281,.568),BELL,BRASS,.073)
    disc((0,.928,0),f.Y,.137,.298,AMBER,WORKLIGHT+LIGHT,10)


def derricks():
    disc(f.O,f.Y,.672,.147,GUN,IRON,18)
    f.hoop((0,.153,0),.551,.052,COPPER,BRASS,20,5)
    disc((0,.169,0),f.Y,.523,.11,SILVER,TURN+IRON,18)
    for s in SIDES:
        root=(s*.376,.251,-.243)
        tip=(s*.11,1.278,.522)
        f.beam(root,tip,.153,.21,RED,TURN+ENAMEL,.049)
        f.beam((s*.31,.237,.241),f.mix(root,tip,.65),.091,.116,GUN,TURN+IRON,.02)
        rail([(s*.29,.218,-.437),(s*.219,.79,-.602),tip],.033,BELL,TURN+BRASS)
        disc((s*.261,1.258,.47),(s,0,0),.121,.042,BELL,TURN+BRASS,10)
    f.cyl((-.3,1.258,.47),(.3,1.258,.47),.107,SEAM,TURN+IRON,12)
    rail([(0,1.278,.492),(0,1.32,.787),(0,.722,.829)],.051,STEEL,TURN+IRON)
    f.ell((0,.76,.829),(.089,.099,.089),COPPER,TURN+BRASS,8,4)
    rail([(0,.761,.829),(0,.622,.91),(0,.536,.792),
          (0,.668,.681)],.065,AMBER,TURN+BRASS,7)


def return_line():
    f.rounded((0,.103,0),(1.799,.222,1.812),SEAM,IRON,.234,.047,2)
    for j in range(6):
        f.hoop((0,.25+j*.149,0),.739,.081,COPPER if j%2 else BELL,BRASS,20,6)
    for s in SIDES:
        for dz in SIDES:
            f.box((s*.542,.664,dz*.542),(.163,1.067,.206),GUN,IRON,.041)
            f.box((s*.542,1.178,dz*.542),(.201,.112,.231),SALT,CERAMIC,.039)
    f.turn(f.O,[(.173,.445),(.391,.616),(.952,.46),(1.079,.23)],RED,ENAMEL,16)
    f.hoop((0,1.053,0),.262,.039,AMBER,WORKLIGHT+LIGHT,16,5)


def transit():
    # Access canopy carries a lit bay for every berth in the transfer ward.
    skin=[(-1.04,.615,.342,.269,.6),(-.834,.92,.398,.377,.44),
          (.816,.92,.398,.377,.44),(1.037,.618,.346,.279,.57)]
    loft(skin,[TEAL,SALT,TEAL],n=16)
    for i in range(4):
        z = (i-1.5)*.437
        with f.place((0,.716,z),f.roll(pi/2)):
            f.rounded(f.O,(.459,1.77,.39),BLUE,FOIL,.126,.041,3)
        for s in SIDES:
            portlight((s*.918,.374,z),(s,0,0),.184,i!=1,GUN,sides=10)
    for s in SIDES:
        rail([(s*.699,.356,-.979),(s*.692,1.011,-.787),
              (s*.692,1.011,.787),(s*.7,.35,.973)],.046,BELL,BRASS)


def heliograph():
    # A flower of nine individually bevelled heliostat tiles.
    disc(f.O,f.Y,.45,.106,SEAM,IRON,14)
    disc((0,.071,0),f.Y,.157,.482,COPPER,TURN+BRASS,12)
    with f.place((0,.682,.012),f.pitch(.529)):
        for j in range(9):
            with f.place(f.O,f.yaw(j*tau/9)):
                pts = [(-.068,.0,.201),(-.219,.145,.649),(-.129,.167,.941),
                       (.136,.167,.941),(.219,.145,.649),(.068,.0,.201)]
                shield(pts,["5cd7f7","317cc7","ddccff"][j%3],TURN+FOIL,
                       (0,.063,0),BELL,TURN+BRASS)
                rail([(0,-.093,.076),(0,.014,.357),(0,.162,.863)],.031,SILVER,TURN+IRON)
        disc((0,-.151,0),f.Y,.252,.253,BELL,TURN+BRASS,14)
        f.ell((0,.137,0),(.183,.161,.183),AQUA,TURN+LIGHT,10,5)


def harmonic():
    for i in range(5):
        h = 1.316-.151*abs(i-2)
        z = (i-2)*.37
        c = LILAC if i%2 else AQUA
        rail([(-.734,h,z),(-.701,.23,z),(-.433,.111,z),
              (.433,.111,z),(.701,.23,z),(.734,h,z)],.089,TEAL,ENAMEL,8)
        for s in SIDES:
            disc((s*.723,h-.181,z),f.Y,.121,.147,BELL,BRASS,9)
            f.ell((s*.734,h-.026,z),(.086,.115,.086),WHITE,WORKLIGHT+LIGHT,8,4)
        f.turn((0,0,z),[(.0,.09),(.177,.203),(h-.28,.164),(h,.018)],
               c,FOIL,6)
    f.box((0,.106,0),(1.033,.192,1.961),GUN,IRON,.044)


def duplex():
    for s in SIDES:
        with f.place((.483*s,.558,.0)):
            # Hexagonal seed vault and two pairs of split service panels.
            lathe(f.O,f.Z,[(-.963,.184),(-.766,.497),(.688,.511),(.94,.306)],
                  TEAL,STRIPE,8)
            for j in (-.824,-.464,.476,.792):
                ring((0,0,j),f.Z,.48,.047,BELL,BRASS,8,6)
            for j in range(6):
                z=(j-2.5)*.243
                rail([(s*.419,.228,z),(s*.233,.469,z),(0,.497,z),
                      (-s*.251,.446,z)],.045,LILAC if j%2 else AQUA,FOIL)
            disc((0,0,-.956),REVERSE,.141,.034,AQUA,WORKLIGHT+LIGHT,10)
            f.box((0,-.437,0),(.496,.242,1.443),GUN,IRON,.042)


def dewar():
    for j in range(6):
        a=tau*j/6.
        with f.place((.681*cos(a),0,.681*sin(a))):
            f.turn(f.O,[(0,.204),(.112,.317),(.873,.317),(1.012,.174),(1.053,.086)],
                   SALT,CERAMIC,12)
            for y in (.157,.822):
                f.hoop((0,y,0),.316,.034,DEEPSEA,ENAMEL,12,5)
            disc((0,1.,0),f.Y,.106,.097,COPPER,BRASS,8)
            rail([(0,1.08,0),(-.033*cos(a),1.199,-.034*sin(a)),
                  (-.673*cos(a),1.204,-.673*sin(a))],.037,SILVER,IRON)
    disc(f.O,f.Y,.189,1.271,GUN,IRON,12)
    f.ell((0,1.25,0),(.154,.153,.154),AQUA,WORKLIGHT+LIGHT,10,4)


def nautilus():
    disc(f.O,f.Y,.543,.177,GUN,IRON,16)
    f.box((0,.406,0),(.388,.511,.468),STEEL,TURN+IRON,.102)
    for s in SIDES:
        axis=(s,0,0)
        disc((0,.733,0),axis,.404,.279,DEEPSEA,TURN+IRON,16)
        with f.place((s*.6,.732,0),f.roll(-s*pi/2)):
            f.turn(f.O,[(-.354,.272),(-.082,.557),(.142,.669),
                       (.176,.642),(.047,.487),(-.143,.212)],OCHRE,TURN+ENAMEL,20)
            f.hoop((0,.148,0),.653,.052,SALT,TURN+CERAMIC,20,5)
            coil=[]
            for i in range(39):
                t=i/38.
                a=t*2.1*tau
                coil.append((.611*t*cos(a),-.121+.291*t,.611*t*sin(a)))
            rail(coil,.037,BELL,TURN+BRASS,6)
            disc((0,-.139,0),f.Y,.089,.349,GUN,TURN+IRON,10)
            f.ell((0,.212,0),(.109,.109,.109),AQUA,TURN+LIGHT,8,4)


def manifold():
    f.rounded((0,.182,0),(1.822,.386,1.778),STEEL,IRON,.186,.06,2)
    for i in range(5):
        z=(i-2)*.358
        v=.813+.137*(2-abs(i-2))
        for s in SIDES:
            disc((s*.645,.276,z),f.Y,.159,.246,GUN,IRON,10)
            disc((s*.645,.432,z),f.Y,.166,.061,BELL,BRASS,10)
        rail([(-.645,.436,z),(-.645,v,z),(-.376,v+.122,z),
              (.314,v+.122,z),(.645,v,z),(.645,.436,z)],
             .112,COPPER if i%2 else DEEPSEA,BRASS,8)
        ring((0,v+.122,z),f.X,.117,.026,AQUA,WORKLIGHT+LIGHT,10,4)


def collector():
    disc(f.O,f.Y,.777,.159,SEAM,IRON,18)
    disc((0,.136,0),f.Y,.559,.826,DEEPSEA,ENAMEL,16)
    for j in range(8):
        with f.place(f.O,f.yaw(tau*j/8)):
            f.beam((0,.247,.473),(0,.494,.813),.122,.161,BELL,TURN+BRASS,.026)
            with f.place((0,.424,.767),f.pitch(.177)):
                f.turn(f.O,[(-.101,.132),(.176,.184),(.641,.162),(.773,.102)],
                       AQUA if j%2 else JADE,TURN+FOIL,9)
                disc((0,.706,0),f.Y,.158,.093,SALT,TURN+CERAMIC,9)
    f.ell((0,.886,0),(.451,.34,.451),OCHRE,ENAMEL,16,6,.32)


JOBS = {
    "cinder_slip":slip, "cinder_blower":blower, "cinder_derricks":derricks,
    "cinder_return_line":return_line, "prism_transit":transit,
    "prism_heliograph":heliograph, "prism_harmonic":harmonic, "prism_duplex":duplex,
    "sounding_dewar":dewar, "sounding_nautilus":nautilus,
    "sounding_manifold":manifold, "sounding_collector":collector
}


def works(key):
    with f.place((0,1.5,2.68)):
        JOBS[key]()
