# SPDX-License-Identifier: GPL-3.0-or-later
"""The joiner's long counter, seed measures, pressing mat and nursery tray."""
from leafwork import blade
from ware import *


def joinery():
    # Recessed plinth, two stiles aside the drawers, a central two-door
    # cupboard and an oiled slab with a copper drip edge.
    f.rounded((0,.069,-.009),(4.916,.138,.891),WALNUT,WOOD,.122,.019,3)
    f.rounded((0,.389,-.008),(4.966,.582,.88),BARK,WOOD,.104,.036,3)
    f.rounded((0,.139,0),(5.04,.078,.932),OAK,WOOD,.115,.019,3)
    f.rounded((0,.649,0),(5.037,.092,.947),HONEY,BRASS,.113,.021,3)
    f.rounded((0,.716,0),(5.06,.066,1.004),BRONZE,BRASS,.123,.014,3)
    f.rounded((0,.760,0),(5.06,.08,1.02),BIRCH,WOOD,.124,.017,4)
    for x in (-2.374,-.73,.73,2.374):
        f.box((x,.39,.442),(.167,.624,.103),OAK,WOOD,.032)
        for y in (.171,.602):
            f.box((x,y,.446),(.195,.058,.115),COPPER,BRASS,.018)
        f.box((x,.393,.494),(.061,.339,.027),SALT,PAINT,.012)
        for y in (.267,.512):
            pin((x,y,.5),f.Z,.018,.015)
    for s in SIDES:
        for j in range(2):
            x=s*1.557
            y=.282+j*.225
            f.box((x,y,.446),(1.435,.193,.068),OAK,WOOD,.021)
            f.box((x,y,.48),(1.261,.139,.027),BARK,WOOD,.012)
            wire([(x-.177,y,.489),(x-.151,y-.034,.522),
                  (x+.151,y-.034,.522),(x+.177,y,.489)],.014,GOLD,BRASS,6)
            for dx in (-.18,.18):
                medallion((x+dx,y,.493),f.Z,.016,.05,COPPER,BRASS)
        f.box((s*.329,.393,.446),(.633,.421,.074),INK,IRON,.019)
        f.box((s*.329,.393,.481),(.583,.389,.028),SALT,PAINT,.013)
        pin((s*.06,.403,.491),f.Z,.031,.034,GOLD,BRASS)
        # Coppered twigs on the cupboard doors, polished at the handle.
        wire([(s*.21,.214,.497),(s*.321,.367,.497),(s*.388,.481,.497),
              (s*.451,.547,.497)],.0089,GOLD,BRASS,5)
        for j in range(5):
            t=j/5.
            x=.213+.237*t
            y=.224+.33*t
            tip=x+(.165 if j%2==0 else -.127)
            blade((s*x,y,.499),(s*tip,y+.086,.501),.047,
                  CREAM if j%2 else GOLD,"orchard",0,f.Z,.033,.174,False,BRASS)
    f.box((0,.637,.481),(4.512,.034,.02),TEAL,GLAZE,.007)
    f.box((0,.766,.509),(4.862,.019,.008),CREAM,STONE,.003)


def hands():
    # The mat is clear of the actor and less than 15 mm above the slab.
    f.rounded((-.673,.806,-.119),(1.143,.016,.753),TEAL,CLOTH,.073,.005,2)
    for z in (.207,.226):
        f.box((-.674,.815,z),(1.032,.003,.008),BIRCH,CLOTH,0.)
    # The peat plug and the hand-operated pump are measured contacts.
    x,y,z=BED
    f.turn((x,y,z),[(-.032,.117),(-.026,.119),(-.013,.107),(-.008,.098)],
           CREAM,GLAZE,15)
    f.turn((x,y,z),[(-.012,.096),(-.004,.092),(.0,.074)],"68382c",LOAM,15)
    f.hoop((x,y-.009,z),.101,.009,HONEY,BRASS,14,5)
    for j in range(6):
        a=tau*j/6.
        f.ell((x+.075*cos(a),y-.002,z+.076*sin(a)),(.009,.005,.011),
              "bd7d47",LOAM,6,3)
    x,y,z=PRIMER
    f.turn((x,y,z),[(-.073,.115),(-.055,.111),(-.052,.084),(-.044,.069)],
           BRONZE,BRASS,16)
    f.hoop((x,y-.054,z),.09,.009,GOLD,BRASS,16,5)
    f.turn((x,y,z),[(-.058,.038),(-.022,.041),(-.018,.081),
                     (-.008,.082),(.0,.068)],"e2582d",PRESS+GLAZE,18)
    f.hoop((x,y-.016,z),.076,.006,GOLD,PRESS+BRASS,16,4)
    wire([(x+.036,.826,z),(-.237,.826,z),(-.144,.826,-.433),
          (.734,.824,-.43),(.888,.851,-.281)],.016,COPPER,BRASS,7,2)
    for u in (-.167,.123,.418):
        f.box((u,.824,-.427),(.049,.047,.063),GOLD,BRASS,.009)
    # Folding secateurs, spare propagation labels and a bud under a lens.
    with f.place((-.862,.833,-.006),f.yaw(.285)):
        for s in SIDES:
            with f.place(f.O,f.yaw(.178*s)):
                f.box((-.081,s*.005,.0),(.164,.013,.021),BARK,WOOD,.005)
                with f.place((-.168,s*.005,0),f.yaw(pi/2)):
                    with f.place(f.O,((1,0,0),f.Y,(0,0,1.339))):
                        f.hoop(f.O,.043,.007,HONEY,BRASS,13,5)
                f.box((.061,s*.005,0),(.159,.011,.033),SALT,IRON,.005)
                f.box((.131,s*.005,.0),(.055,.011,.017),CREAM,IRON,.003)
        pin((0,-.016,0),f.Y,.019,.034,GOLD,BRASS)
    with f.place((-.397,0.,-.009),f.yaw(-.233)):
        f.box((0,.821,0),(.351,.014,.203),CREAM,CLOTH,.006)
        for s in SIDES:
            blade((-.093,.829,0),(.039,.843,.07*s),.032,
                  JADE if s>0 else LIME,"orchard",0,f.Y,.014,.041)
        pin((.031,.851,0),f.Y,.074,.009,"6cbec7",GEM,15)
        f.hoop((.031,.855,0),.077,.011,COPPER,BRASS,16,5)
        f.beam((.104,.857,0),(.237,.829,0),.028,.029,BARK,WOOD,.009)


def packets():
    # Three visible sockets. Seed packets are independent stock instances.
    f.rounded((-1.885,.827,-.051),(1.182,.054,.593),WALNUT,WOOD,.091,.016,3)
    f.box((-1.885,.859,-.122),(1.149,.031,.366),BARK,WOOD,.013)
    for s in SIDES:
        x=-1.885+.558*s
        f.box((x,1.052,-.315),(.069,.496,.077),OAK,WOOD,.022)
        f.box((x,1.269,-.315),(.078,.069,.081),GOLD,BRASS,.018)
    wire([(-2.449,1.27,-.311),(-2.38,1.362,-.307),(-1.885,1.423,-.29),
          (-1.398,1.363,-.307),(-1.327,1.27,-.311)],.032,HONEY,BRASS,7,2)
    for x in (-2.25,-1.885,-1.52):
        pin((x,.848,-.091),f.Y,.144,.031,INK,IRON,12)
        f.hoop((x,.88,-.091),.137,.013,HONEY,BRASS,14,5)
        f.box((x,.879,.177),(.161,.057,.048),SALT,PAINT,.016)
        f.box((x,.88,.204),(.087,.021,.013),GOLD,BRASS,.006)
    f.box((-1.885,.823,.242),(1.087,.049,.045),COPPER,BRASS,.018)


def tray():
    # Slides short of the working edge. Negative sockets remain when emptied.
    for x in (1.812,2.308):
        f.box((x,.818,-.008),(.056,.039,.881),WALNUT,WOOD,.009)
        f.box((x,.832,.008),(.029,.028,.832),GOLD,BRASS,.009)
    f.rounded((2.06,.859,-.082),(.86,.046,.643),LAGOON,TRAY+GLAZE,.085,.013,2)
    for j in range(3):
        x=1.789+j*.271
        z=.049 if j!=1 else -.167
        pin((x,.874,z),f.Y,.118,.012,INK,TRAY+IRON,14)
        f.hoop((x,.885,z),.116,.009,COPPER,TRAY+BRASS,14,4)
    for s in SIDES:
        f.box((2.06+.404*s,.891,-.078),(.036,.073,.514),BIRCH,TRAY+WOOD,.013)
    wire([(1.953,.865,.214),(1.975,.894,.266),(2.145,.894,.266),
          (2.167,.865,.214)],.013,GOLD,TRAY+BRASS,7)


def sachet(style):
    # Same volume of material. Different local packaging and closures.
    m=SLEEVE
    if style=="terrace":
        f.turn(f.O,[(0,.079),(.023,.108),(.129,.136),(.251,.121),(.316,.067),
                    (.372,.052),(.391,.089)],"e6b565",m+CLOTH,12,sc=(1.,.746))
        for j in range(8):
            t=tau*j/8
            u,v=cos(t),sin(t)*.746
            wire([(.105*u,.018,.105*v),(.134*u,.136,.135*v),
                  (.119*u,.251,.119*v),(.058*u,.325,.058*v)],.006,
                 "bf8243",m+CLOTH,4)
        f.hoop((0,.332,0),.063,.014,CREAM,m+CLOTH,12,5)
        pin((0,.378,0),f.Y,.061,.036,BRONZE,m+WOOD,10)
    elif style=="basin":
        f.turn(f.O,[(0.,.074),(.039,.124),(.247,.12),(.294,.105),
                    (.326,.068),(.353,.067)],"66b9b0",m+GLAZE,12)
        for y,r in ((.041,.118),(.263,.114),(.345,.073)):
            f.hoop((0,y,0),r,.015,COPPER,m+BRASS,12,5)
        pin((0,.34,0),f.Y,.061,.064,BIRCH,m+WOOD,10)
    else:
        f.turn(f.O,[(0,.068),(.045,.096),(.272,.122),(.32,.116)],
               OAK,m+CLOTH,12)
        for j in range(6):
            f.hoop((0,.055+j*.049,0),.095+j*.004,.012,CREAM,m+CLOTH,12,4)
        droplet((0,.343,0),(.086,.112,.074),BIRCH,m+SEED,4,8)
    medallion((0,.18,.101),f.Z,.023,.096,CREAM,m+GLAZE,12)
    droplet((0,.18,.125),(.044,.068,.022),BIRCH,m+PAINT,0,8)


def bench():
    joinery()
    hands()
    packets()
    tray()
