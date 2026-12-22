# SPDX-License-Identifier: GPL-3.0-or-later
"""Cargo, removable power modules and their fixed cradles."""
import re
from pathlib import Path
from math import cos, pi, sin, tau
from foundry import (
    ALLOY, CANVAS, ENAMEL, LIGHT, LIT, O, Z, box, place, roll, rounded, tube,
    yaw,
)
from stock import (
    BAND, BRONZE, DARK, INK, IRON, IVORY, LIP, MINT, PAPER, SEAL, STEEL, TEAL,
    VERDE, bezel, button, face, grille, lamp, line, polygon, rim, screw,
    sticker,
)
from plant import sign

# Sockets are keyed by the yard's actual kit names. The six stamp marks
# represent fuel, discharge, optics, cooling, drive and shielding respectively.
MODULES={
    'economiser':"24696a",'capacitor':"983e2a",'scanner':"44627a",
    'radiator':"927047",'inductor':"5c6570",'regulator':"736283",
}


def rack():
    face((0,1,.057),(1.684,1.795,.274),DARK,ENAMEL,.134,.044,4)
    face((0,.948,.167),(1.64,1.864,.067),STEEL,ALLOY,.117,.028,4)
    face((0,.948,.183),(1.588,1.824,.044),TEAL,ENAMEL,.095,.018,4)
    for x in (-.803,.803):
        face((x,.954,.309),(.097,1.875,.399),DARK,ENAMEL,.046,.028)
        face((x,.943,.506),(.041,1.793,.025),STEEL,ALLOY,.02,.011,2)
        for y in (.141,.447,1.075,1.524,1.761):
            screw((x,y,.521),.012,BRONZE)
    face((0,1.802,.239),(1.644,.219,.26),TEAL,ENAMEL,.081,.017)
    bezel((0,1.803,.37),1.547,.163,.059,.009,STEEL,ALLOY,4,6)
    sign((0,1.801,.378),.962,.148,SEAL)
    for y in (.716,1.372):
        face((0,y,.205),(1.511,.539,.021),SEAL,ENAMEL,.039,.009,2)
        bezel((0,y,.212),1.482,.51,.04,.006,IRON,ALLOY,3,4)
        for i in range(6):
            x=(i-2.5)*.217
            box((x,y,.218),(.026,.391,.009),INK,ENAMEL,.003)
    for y in (.416,1.074,1.684):
        rounded((0,y,.301),(1.681,.089,.431),DARK,ENAMEL,.049,.014,3)
        rounded((0,y-.024,.301),(1.697,.024,.449),IRON,ALLOY,.055,.01,2)
        for x in (-.49,0,.49):
            rounded((x,y-.045,.407),(.345,.028,.124),SEAL,ENAMEL,.059,.008,2)
            rounded((x,y-.058,.407),(.272,.013,.065),IVORY,LIGHT,.031,.005,2)
        for i in (-1,1):
            screw((.73*i,y+.01,.518),.015,BAND)
    # The powered cartridge is independent of the cargo and the straps.
    face((.55,1.08,.455),(.414,.176,.092),DARK,ENAMEL,.045,.018)
    bezel((.55,1.08,.507),.398,.158,.034,.006,LIP,ALLOY,3)
    # A shallow bottom drawer leaves the live sealed consignment visible.
    rounded((0,.044,.268),(1.73,.084,.548),IRON,ALLOY,.087,.018,3)
    for s in (-1,1):
        face((s*.578,.228,.301),(.422,.295,.399),TEAL,ENAMEL,.037,.016)
        grille((s*.564,.229,.502),.307,.177,4)
    face((.025,.23,.204),(.689,.24,.027),SEAL,ENAMEL,.044,.011,3)
    for y in (.547,1.199):
        # The webbing stays in place when a stack is transferred away.
        face((0,y,.537),(1.522,.065,.015),"b99160",CANVAS,.014,.006,2)
        for s in (-1,1):
            x=.761*s
            line([(x,.053+y,.49),(x,.053+y,.551),
                  (x,y-.048,.551),(x,y-.048,.49)],.012,STEEL,ALLOY,.016,6)
            box((0,y+s*.023,.547),(1.481,.004,.002),"745735",CANVAS,0)
        face((0,y,.551),(.129,.092,.027),SEAL,ENAMEL,.017,.007,2)
        bezel((0,y,.557),.121,.089,.017,.009,BAND,ALLOY,3)
        face((0,y,.564),(.067,.047,.009),"997247",CANVAS,.011,.004,2)
    # Wrench sheath on the side of the locker.
    with place((-.855,1.176,.498),yaw(-.25)):
        face((0,-.078,.008),(.186,.389,.083),"713e28",CANVAS,.061,.021)
        bezel((0,-.08,.053),.142,.341,.041,.004,LIP,CANVAS,3,4)
        for i in range(3):
            with place(((i-1)*.049,.128,.014),roll((1-i)*.078)):
                y=.121+(i%2)*.054
                box((0,y*.5,0),(.022,y+.069,.013),STEEL,ALLOY,.005)
                rim((0,y+.041,0),.024,.008,LIP,ALLOY,10,4)
        face((0,-.089,.065),(.209,.058,.021),"99532c",CANVAS,.011,.004,2)
        bezel((.004,-.089,.081),.089,.063,.011,.005,BAND,ALLOY,2,5)


def fields():
    # The containment lamps go out with service.fields. Keep the smaller
    # illuminated tick marks sparse so that a half-full bay stays legible.
    for y in (.723,1.374):
        for s in (-1,1):
            lamp((s*.724,y,.226),.014,.194,MINT)
        for i in range(7):
            box(((i-3)*.161,y,.226),(.094,.007,.008),"3b7876",LIT,0)
    for s in (-1,1):
        lamp((s*.632,1.804,.371),.122,.017,MINT)


def inventory_specs():
    # The original stack order, space claim and colours are authoritative.
    # Pull their exact dimensions from ServiceRacks at rebuild time.
    source=Path(__file__).resolve().parents[2]/"scripts"/"service_racks.gd"
    cases=re.findall(r'^\s+case_at\(([^)]+)\)',source.read_text(),re.M)
    if len(cases)!=12:raise ValueError("Check the ServiceRacks case list and CARGO models together.")
    for index,values in enumerate(cases):
        _,_,w,h,tint=values.split(",")
        yield index,float(w),float(h),tint.strip().strip('"')


def case(index,w,h,tint):
    d=max(.179,min(.237,w*.65))
    z=d*.5
    r=min(.046,h*.23)
    face((0,h*.5,0),(w-.013,h-.008,d-.009),tint,ENAMEL,r,.016,3)
    bezel((0,h*.51,z-.004),w-.03,h-.027,r*.63,.005,
          LIP if index%2 else BRONZE,ALLOY,3,4)
    for s in (-1,1):
        x=(w*.5-.042)*s
        box((x,h*.5,z-.005),(.013,h-.036,.013),IRON,ALLOY,.004)
        for y in (.026,h-.027):
            face((x,y,z-.003),(.065,.047,.031),IRON,ALLOY,.015,.009,2)
            screw((x,y,z+.015),.007,LIP)
    if h>.18:
        x=0
        y=h*.64
        width=min(w*.34,.161)
        face((x,y,z-.005),(width+.012,.068,.022),SEAL,ENAMEL,.016,.006,2)
        line([(-width*.41,y+.012,z),(-width*.41,y+.012,z+.026),
              (width*.41,y+.012,z+.026),(width*.41,y+.012,z)],
             .009,STEEL,ALLOY,.009,6)
        for x in (-.43*width,.43*width):
            button((x,y+.011,z+.007),.014,.008,BRONZE,ALLOY,8)
        if w>.419:
            sticker((w*.264,h*.48,z+.004),min(.046,w*.091),
                    VERDE if index%2==0 else TEAL,PAPER,BRONZE)
    else:
        face((0,h*.53,z),(.066,.033,.018),BAND,ALLOY,.008,.006,2)


def sockets():
    face((0,1.056,.082),(1.887,2.11,.221),DARK,ENAMEL,.166,.042,4)
    face((0,1.063,.154),(1.864,2.036,.109),STEEL,ALLOY,.147,.029,4)
    face((0,1.071,.181),(1.777,1.948,.059),TEAL,ENAMEL,.119,.022,4)
    bezel((0,1.061,.214),1.732,1.881,.112,.011,BRONZE,ALLOY,4)
    for s in (-1,1):
        x=s*.846
        face((x,1.034,.297),(.094,1.912,.268),DARK,ENAMEL,.046,.021,3)
        face((x,1.051,.426),(.038,1.841,.026),IRON,ALLOY,.018,.008,2)
        for y in (.231,.723,1.39,1.885):
            screw((x,y,.441),.015,BAND)
    for i in range(6):
        x=(i%3-1)*.49
        y=.72 if i<3 else 1.39
        with place((x,y,.216)):
            face(O,(.458,.522,.028),SEAL,ENAMEL,.058,.01)
            bezel((0,0,.018),.439,.509,.05,.014,STEEL,ALLOY,3)
            for s in (-1,1):
                box((s*.185,.006,.043),(.028,.358,.057),IRON,ALLOY,.009)
            for j in range(5):
                box(((j-2)*.046,-.106,.037),(.019,.081,.027),BAND,ALLOY,.006)
            # Narrow sill behind the actual kit legend.
            face((0,-.312,.006),(.406,.081,.014),SEAL,ENAMEL,.023,.005,2)
    face((0,1.858,.263),(1.656,.366,.223),TEAL,ENAMEL,.083,.029,4)
    sign((0,1.8,.377),1.175,.163)
    lamp((0,1.952,.379),.621,.043,MINT)
    for i in range(3):
        rounded(((i-1)*.49,1.666,.346),(.304,.027,.081),IVORY,LIGHT,.039,.011,2)
    rounded((0,.054,.226),(1.832,.104,.46),IRON,ALLOY,.075,.024)
    face((0,.218,.286),(1.628,.283,.242),TEAL,ENAMEL,.066,.026)
    for s in (-1,1):
        grille((s*.492,.219,.421),.519,.201,4)
        screw((s*.151,.218,.411),.014,BRONZE)
    for i in (-1,0,1):
        lamp((i*.063,.214,.417),.022,.089,MINT)


def emblem(kind):
    if kind=="economiser":
        points=[(0,.155,0)]+[(.11*cos(pi*(.84+j*.11)),.108*sin(pi*(.84+j*.11))-.032,0)
                              for j in range(13)]
        polygon(points,Z,PAPER)
        tube([(-.066,-.057,.004),(-.051,-.086,.004),(-.02,-.093,.004)],.009,DARK,ENAMEL,6)
    elif kind=="capacitor":
        bezel(O,.288,.18,.019,.009,PAPER,ENAMEL,2,5)
        box((.165,0,0),(.029,.071,.009),PAPER,ENAMEL,0)
        for points in [[(-.068,-.017),(.017,.142),(.012,.012)],
                       [(-.068,-.017),(.012,.012),(.07,.012)],
                       [(.07,.012),(-.037,-.136),(-.009,.002)]]:
            polygon([(x,y,.005) for x,y in points],Z,PAPER)
    elif kind=="scanner":
        with place(O,roll(-.659)):
            button(O,.113,.005,PAPER,ENAMEL,20)
            button((0,0,.005),.077,.007,DARK,ENAMEL,18)
            button((-.025,.025,.012),.024,.003,PAPER,ENAMEL,10)
            box((0,-.135,0),(.036,.122,.012),PAPER,ENAMEL,.006)
    elif kind=="radiator":
        rim(O,.143,.009,PAPER,ENAMEL,24,5)
        button(O,.025,.005,PAPER,ENAMEL,8)
        for i in range(3):
            with place(O,roll(i*tau/3)):
                polygon([(-.016,.009,0),(-.056,.072,0),(-.008,.123,0),
                         (.055,.106,0),(.041,.061,0),(.016,.019,0)],Z,PAPER)
    elif kind=="inductor":
        rim(O,.079,.035,PAPER,ENAMEL,18,6)
        for i in range(8):
            with place(O,roll(i*tau/8)):
                box((0,.12,0),(.042,.061,.012),PAPER,ENAMEL,.004)
    elif kind=="regulator":
        points=[(0,.146,0),(.126,.101,0),(.12,-.034,0),(.07,-.113,0),
                (0,-.154,0),(-.07,-.113,0),(-.12,-.034,0),(-.126,.101,0)]
        tube(points+[points[0]],.016,PAPER,ENAMEL,6,closed=True)
        polygon([(0,.121,0),(.1,.083,0),(.095,-.037,0),(0,-.126,0)],Z,PAPER)


def module(kind):
    # item scales (0.55,0.51,0.69) and the front of the original rack
    # all come from ServiceRacks, not from the visual inventory.
    face((0,0,.116),(.626,.831,.218),INK,ENAMEL,.073,.031)
    face((0,.003,.189),(.607,.804,.118),MODULES[kind],ENAMEL,.066,.027)
    bezel((0,.003,.243),.577,.777,.056,.013,BAND,ALLOY,4)
    for s in (-1,1):
        for t in (-1,1):
            screw((s*.233,t*.332,.251),.022,BRONZE)
        face((s*.127,-.211,.267),(.081,.142,.054),IRON,ALLOY,.022,.014,2)
        button((s*.127,-.176,.294),.029,.016,BAND,ALLOY,8)
    line([(-.127,-.178,.307),(-.127,-.254,.361),
          (.127,-.254,.361),(.127,-.178,.307)],.022,STEEL,ALLOY,.029,8)
    face((0,.363,.269),(.164,.081,.061),STEEL,ALLOY,.019,.012,2)
    button((0,.364,.306),.018,.009,IRON,ALLOY,6)
    with place((0,.045,.264)):emblem(kind)
    button((.187,.234,.256),.047,.018,IRON,ALLOY,12)
    button((.187,.234,.274),.029,.009,MINT,LIGHT,10)
