# SPDX-License-Identifier: GPL-3.0-or-later
"""Exhibits for the two wall bays, gallery mosaic and rear instrument racks."""
from joinery import *
from west.fittings import foliage
from facilities import impeller


def etched_paths():
    # Gilded astrolabe, stand-off plates, orbital guide wires and glass beads.
    with place((0,0,.102),pitch(pi*.5)):
        band(.843,0,.056,.092,GOLD,ALLOY,48)
        for i,r in enumerate((.279,.495,.691,.781)):
            band(r,.014,.014,.017,SILVER,ALLOY,36)
            with place(O,yaw(i*2.317+.44)):
                cyl((0,0,r),(0,.093,r),.047,BRONZE)
                ell((0,.101,r),(.078,.041,.078),ICE if i%2 else LAMP,LIGHT,10,5)
        for i in range(32):
            with place(O,yaw(i*tau/32)):
                box((0,.023,.782),(.017,.031,.079 if i%4 else .137),GOLD,ALLOY,0)
    tube([(cos(i*tau/48)*.658,sin(i*tau/48)*.363,.103+.15*sin(i*tau/48))
          for i in range(49)],.011,GOLD,ALLOY,6,closed=True)
    spoke((0,0,.093),.627,PRISM,SILVER)
    jewel((0,0,.166),.115,.44,ICE)


def shutters():
    # Vertical crystal array mimics the cutter on the roof.
    for i in range(-3,4):
        x=i*.242
        h=.923-.19*abs(i)
        beam((x,-.693,.112),(x,.698,.112),.018,.017,GOLD,ALLOY,0)
        jewel((x,.068,.127),.102,h,ICE if i%3 else PRISM,6)
        for y in (-.663,.68):
            turn((x,y,.114),[(-.06,.058),(.046,.063),(.069,.033)],COPPER,ALLOY,8)
    for y in (-.756,.767):
        box((0,y,.086),(1.866,.038,.162),GOLD,ALLOY,.007)
    with place((0,-.467,.174)):
        for s in SIDES:
            stroke([(s*(.841-.164*i),-.03*i*i*.12) for i in range(6)],.012,OPAL)


def bells():
    # The Cinder night shift's service bells, with visible hammers.
    for i in range(5):
        x=(i-2)*.38
        with place((x,.102,0)):
            cyl((0,-.672,.142),(0,.713,.142),.029,GOLD,ALLOY,10)
            for y in (-.536,.655):cyl((0,y,0),(0,y,.185),.052,COPPER,ALLOY,10)
            with place((0,.137-i*.062,.143)):
                turn(O,[(-.3,.182),(-.236,.182),(-.176,.132),(.137,.124),
                        (.196,.093),(.238,.047)],GOLD,ALLOY,14)
                turn(O,[(-.284,.184),(-.246,.184)],LAMP,LIGHT,16,False)
                ell((0,-.38,0),(.066,.087,.066),BRONZE,ALLOY,10,5)
    for j in range(4):
        box((0,-.593+.372*j,.052),(1.948,.071,.064),STEEL,ALLOY)


def bearing():
    disc((0,0,.064),.838,BRONZE,ALLOY,.063,24)
    disc((0,0,.102),.769,INK,ENAMEL,.051,24)
    with place((0,0,.114)):
        impeller(.724,16,COPPER)
    for i in range(16):
        with place(O,roll(i*tau/16)):bolt((0,.798,.073),Z,.022)
    for s in SIDES:
        for j in SIDES:panel((s*.814,j*.653,.116),(.308,.129,.096),CINDER,LIT)


def contour():
    # Offset depth contours in rolled brass with three suspended transducers.
    for j in range(9):
        points=[]
        for k in range(49):
            a=k*tau/48
            r=(1-.097*j)*(.867+.061*sin(a*4+.63)+.083*cos(a*3.-.24))
            points.append((1.103*r*cos(a),.911*r*sin(a),.046+j*.016))
        tube(points,.012,ICE if j%3==1 else GOLD,LIT if j%3==1 else ALLOY,6,closed=True)
    for x,y in ((.544,.233),(-.59,-.213),(.153,-.26)):
        cyl((x,y,.0),(x,y,.192),.035,GOLD)
        ell((x,y,.193),(.057,.057,.057),SOUNDING,LIGHT,10,5)


def wave():
    for i in range(9):
        x=.201*(i-4)
        y=-.212+.244*sin(i*.814)
        cyl((x,-.741,.153),(x,.696,.153),.056,STEEL)
        cyl((x,y,.153),(x,.744,.153),.064,SOUNDING,LIT)
        cyl((x,y-.038,.153),(x,y+.038,.153),.076,GOLD)
        for k in range(6):
            box((x,-.71+k*.264,.216),(.056,.017,.018),IVORY,ENAMEL,0)
        for y in (-.74,.742):
            cyl((x,y-.036,.152),(x,y+.039,.152),.079,COPPER)
    for y in (-.785,.801):
        box((0,y,.129),(1.964,.086,.207),COPPER,ALLOY)


def gallery(bays, tint):
    for i,s in enumerate(SIDES):
        with place((s*2.552,1.443,20.416),yaw(pi)):
            bays[i]()
            for dx in SIDES:
                for y in (-.828,.828):bolt((dx*.981,y,.001),Z,.029)
            table((0,-.787,.106),(2.196,.046,.321),WOOD_DARK,WOOD,.045)
            panel((0,.961,.082),(1.487,.104,.211),COPPER,ALLOY,.036)
            box((0,.908,.131),(1.24,.025,.111),LAMP,LIGHT,0)
    # Console gear on the sealed wall behind the already interactive workshop.
    with place((0,1.337,26.258),yaw(pi)):
        panel((0,0,0),(2.621,1.469,.14),STEEL,ALLOY,.162)
        panel((0,.028,.058),(2.534,1.322,.096),INK,ENAMEL,.143)
        for j in range(3):
            instrument(((j-1)*.801,.237,.143),.302,tint,j*1.123-.87)
        for side in SIDES:
            for j in range(4):
                box((side*(.225+j*.256),-.221,.147),(.151,.062,.077),tint if j==2 else GOLD,LIT)
            pipe([(side*.107,-.707,.114),(side*.107,-.462,.159),
                  (side*.225,-.377,.159),(side*1.166,-.377,.159),(side*1.197,-.377,.024)],.027)
    # Tessellated floor-piece stays entirely flush with the wayfinding path.
    with place((0,.011,16.894)):
        for j,r in enumerate((.916,.837,.732)):
            band(r,0,.03 if j==0 else .015,.004,GOLD,ALLOY,48)
        for j in range(24):
            with place(O,yaw(j*tau/24)):
                box((0,0,.787),(.021,.006,.069),tint if j%3==0 else GOLD,LIT if j%3==0 else ALLOY,0)
        with place(O,pitch(-pi*.5)):
            if tint==PRISM:
                spoke(O,.714,GOLD,PRISM)
            elif tint==CINDER:
                for j in range(7):
                    with place(O,roll(j*tau/7)):
                        stroke([(-.049,.144),(.169,.352),(.182,.654)],.072,GOLD,ALLOY)
            else:
                for j in range(5):
                    stroke([((i-12)*.048,.091*sin(i*.367)+(j-2)*.14) for i in range(25)],.033,SOUNDING,LIT)


def herbarium():
    # A pair of small window gardens with a lip for the tired travelling crew.
    for s in SIDES:
        with place((s*3.455,0,19.847)):
            turn(O,[(0,.18),(.063,.25),(.434,.304),(.481,.328),(.524,.328)],GLAZE,COAT,16)
            band(.322,.459,.036,.047,GOLD,ALLOY,18)
            turn(O,[(.49,.297),(.529,.299)],WOOD_DARK,PLAIN,16)
            foliage((0,.536,0),.74,.284,923+s,flowers=True)
