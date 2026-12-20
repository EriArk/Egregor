# SPDX-License-Identifier: GPL-3.0-or-later
"""Willow station stub, aligned with the working ticket and transfer points."""
from foundry import (
    ALLOY, ENAMEL, FLOOR, LIGHT, LIT, O, WOOD, X, Y, Z, box, cyl, hoop,
    pi, pitch, place, rounded, shade, tube, turn, yaw,
)
from outer.sections import (
    BRASS, BURNISHED, COPPER, CREAM, DARK, EDGE, GLAZE, GUN, HONEY, IRON, LEAD,
    MINT, PETROL, RUBBER, SHELL, SIDES, bolt, face,
)
from west.fittings import star


def deck():
    for y,w,h,d,c in [(-.468,2.306,.218,3.21,IRON),(-.385,2.674,.126,3.63,BRASS),
                      (-.242,2.798,.263,3.742,PETROL),(-.102,2.803,.045,3.806,BRASS),
                      (-.048,2.756,.118,3.783,GUN)]:
        rounded((-.114,y,.593),(w,h,d),c,ALLOY,.267,min(h*.25,.048),4)
    for i in range(4):
        for j in range(4):
            x=-1.071+.637*i
            z=-.756+.888*j
            rounded((x,.012,z),(.626,.011,.872),shade(GUN,1.+.071*((i+j)%3)),FLOOR,.067,.003,2)
    for x in (-1.4,1.179):
        box((x,.019,.62),(.031,.015,3.41),BRASS,ALLOY,.006)
        for i in range(5):
            box((x,.028,-.942+i*.716),(.029,.01,.252),MINT,LIGHT,.004)
    for i in (-1,0,1):
        x=i*1.031-.1
        for sign in SIDES:
            z=2.33 if sign>0 else -1.197
            turn((x,0,z),[(.019,.094),(.066,.086),(.111,.049),(.39,.032),
                           (.404,.056),(.511,.054)],BRASS,ALLOY,12)
            turn((x,.491,z),[(0,.044),(.064,.039),(.093,.02)],MINT,LIGHT,12)
    for end in (-1.197,2.33):
        for h in (.157,.316,.445):
            cyl((-1.116,h,end),(.922,h,end),.018 if h>.4 else .011,
                BRASS if h>.4 else DARK,ALLOY,8)


def punch():
    # A fluted ticket machine with a lit top and a recessed brass output.
    rounded((0,.122,0),(.689,.205,.593),DARK,ALLOY,.114,.024)
    rounded((0,.248,0),(.626,.057,.513),BRASS,ALLOY,.082,.012)
    rounded((0,.579,0),(.604,.663,.498),PETROL,ENAMEL,.101,.031)
    for s in SIDES:
        for x in (.191,.215):
            cyl((x*s,.323,.24),(x*s,.806,.24),.008,BRASS,ALLOY,8)
    face((0,.666,.25),.359,.241,.059,BRASS,ALLOY,.036)
    face((0,.672,.28),.316,.171,.036,DARK,ENAMEL,.024)
    face((0,.718,.306),.218,.016,.016,MINT,LIGHT,.006)
    face((0,.665,.304),.236,.028,.01,RUBBER,ALLOY,.003)
    with place((.008,.649,.349),pitch(-.254)):
        box(O,(.141,.004,.12),SHELL,WOOD,.001)
        box((0,.003,.016),(.101,.001,.018),COPPER,ENAMEL,0)
    for i in (-1,0,1):
        bolt((.076*i,.422,.258),Z,.022,COPPER,10)
    rounded((0,.87,0),(.686,.07,.574),BRASS,ALLOY,.108,.021)
    with place((0,.987,-.072),pitch(-.456)):
        face(O,.595,.308,.147,GLAZE,ENAMEL,.071,.018)
        face((0,0,.078),.528,.257,.045,BRASS,ALLOY,.047)
        face((0,0,.099),.491,.224,.016,DARK,ENAMEL,.03)
        star((-.132,0,.112),.071,True)
        for j in range(3):
            face((.091,.052-.052*j,.115),.2-.03*j,.016,.008,MINT if j==0 else HONEY,LIT,.004,.002)
    for s in SIDES:
        for x in (.196,.126):
            cyl((x*s,.903,.218),(x*s,.926,.218),.019,MINT if x<.155 else BURNISHED,LIT,12)


def beacon():
    x,z=-.127,1.044
    with place((x,0,z),yaw(pi)):
        punch()
    for x in (-.638,.422):
        z=1.298
        turn((x,0,z),[(0,.108),(.091,.096),(.121,.058),(.286,.051),
                       (.309,.039),(1.725,.039)],PETROL,ENAMEL,12)
        for y in (.288,.339,1.444,1.495):
            cyl((x,y,z),(x,y+.027,z),.047,BRASS,ALLOY,10)
        cyl((x,1.092,z),(x,1.324,z),.044,HONEY,LIGHT,10)
    for j in range(2):
        with place((-.108,1.744,1.298),yaw(j*pi)):
            face(O,1.783,.487,.112,BURNISHED,ALLOY,.222,.02)
            face((0,0,.056),1.726,.451,.057,BRASS,ALLOY,.211)
            face((0,0,.094),1.694,.415,.056,PETROL,ENAMEL,.187)
            face((0,0,.124),1.614,.337,.023,DARK,ENAMEL,.136)
            for s in SIDES:
                face((s*.721,0,.138),.051,.111,.019,HONEY,LIGHT,.022,.007)
    turn((-.108,1.948,1.298),[(0,.105),(.068,.079),(.078,.056)],BRASS,ALLOY,12)
    turn((-.108,2.013,1.298),[(0,.063),(.086,.057),(.119,.021)],MINT,LIGHT,16)


def pier():
    with place((4.58,0,7.15)):
        deck()
        beacon()
