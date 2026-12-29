# SPDX-License-Identifier: GPL-3.0-or-later
"""Six travelling workshops. All motions, grips and contacts are modelled.

Desk coordinates start on the blotter at (0, .588, .32) on the chair.
The other two meshes are in their respective moving frames in cabin.gd.
"""
from math import pi, sin, tau
from pathlib import Path
import sys

from bake import bake
import kit as k
from perch import (AQUA, BRASS, CHECK, CHERRY, COPPER, GOLD, HIDE, INK,
                   IVORY, LINEN, NAVY, OAK, SILVER, TEAL, enamel,
                   perch, pin, ring)


def palm_rest():
    # The left thumb curls around a stop at the inboard edge of the board.
    enamel((.151, .012, -.086), (.091, .022, .057), HIDE, k.CANVAS)
    for s in k.SIDES:
        x = .151+s*.037
        k.cyl((x,.016,-.086), (x,.052,-.086), .008, BRASS, k.ALLOY, 7)
    k.cyl((.11,.052,-.086),(.192,.052,-.086),.011,GOLD,k.ALLOY,9)
    k.cyl((.12,.052,-.086),(.182,.052,-.086),.013,NAVY,k.ENAMEL,9)


def seedling(root, h, color):
    for i in range(5):
        with k.place(root, k.yaw(i * 2.4)):
            d = (.35+.13*i)*h
            peak = (.9-.143*i)*h
            m = (0, peak*.71, d*.42)
            tip = (0, peak, d)
            for sign in k.SIDES:
                wing = k.add(m, (.192*h*sign, -.041*h, -.073*h))
                k.panel(k.O, wing, tip, m, k.shade(color,1.12 if sign==1 else .91),
                        k.LEAF, (0,.44,-.53))
            k.tube([k.O, m, tip], [.0017,.0012,.0004], "bada70", k.LEAF, 4)


def flower(p, scale, color):
    k.tube([p,(p[0]-.022,.126,p[2]-.006),(p[0]-.018,.058,p[2])],
           .0028,"4c994e",k.LEAF,6)
    with k.place(p, k.pitch(.94)):
        for i in range(6):
            with k.place(k.O,k.yaw(tau*i/6)):
                with k.place((0, .009*scale, .016*scale), k.pitch(-.49)):
                    k.ell(k.O, (.011*scale,.004*scale,.019*scale), color,k.LEAF,7,3,.22)
        k.ell((0,.01,0),(.013*scale,.009*scale,.013*scale),"ffc146",k.LEAF,9,4,.18)


def botanist_desk():
    # A tiny travelling conservatory. The moss roots sit in a drain tray
    # under three ribs. Leave a gap at the left for the swan-neck spout.
    palm_rest()
    enamel((.042,.013,.032),(.313,.024,.154),TEAL)
    for x, z, r in ((.022,.011,.067),(.144,.042,.044)):
        k.turn((x,0,z),[(.022,.72*r),(.052,.91*r),(.054,r),(.069,r),(.072,.92*r)],
               "da7248",k.POT,14)
        k.cyl((x,.069,z),(x,.074,z),.908*r,"41262c",k.PLAIN,12)
        k.hoop((x,.057,z),.984*r,.0037,GOLD,k.ALLOY,14,4)
    seedling((.138,.072,.04),.06,"6aa946")
    seedling((.045,.073,.007),.075,"2b996d")
    flower((.056,.158,.009),1., "ff534a")
    flower((.023,.135,.045),.71, "ffc646")
    for i in range(3):
        with k.place((.144,.067,.041),k.yaw(tau*i/3)):
            k.tube([(.046,.0,0),(.047,.045,0),(.033,.083,0),(.0,.1,0)],
                   .0023,GOLD,k.ALLOY,5)
    k.ell((.144,.17,.041),(.009,)*3,AQUA,k.LIGHT,8,4)
    enamel((-.217,.018,.034),(.099,.036,.103),NAVY)
    for j in range(3):
        with k.place((-.217,.048,.033-.022*j), k.roll(.077*j-.13)):
            k.box(k.O,(.074,.065,.018),[LINEN,"b3e0ae","f49562"][j],k.CANVAS,.004)
            pin((0,0,.008),.013,TEAL)
            pin((0,.003,.011),.007,IVORY)


def botanist_tool():
    # The centre of the bent brass handle is the right-hand pivot.
    k.tube([(.04,-.033,.015),(.012,-.034,0),(0,-.017,0),(0,.028,0),(.017,.04,.013),
            (.046,.024,.016)],.006,GOLD,k.ALLOY,6)
    k.turn((.061,0,.032),[(-.047,.03),(-.034,.041),(.016,.034),(.022,.027)],
           "2a9abb",k.ENAMEL,14)
    for h,r in ((-.031,.041),(.02,.03)):
        k.hoop((.061,h,.032),r,.003,GOLD,k.ALLOY,14,5)
    k.cyl((.061,.022,.032),(.061,.024,.032),.023,NAVY,k.ENAMEL,12)
    k.tube([(.08,-.023,.049),(.117,-.006,.066),(.132,.032,.077),(.145,.042,.085)],
           [.015,.01,.006,.005],SILVER,k.ALLOY,8)
    k.ell((.145,.042,.085),(.01,.008,.01),BRASS,k.ALLOY,8,4)
    pin((.06,-.009,.071),.012,IVORY)


def botanist_motion():
    # Unit-height narrowing thread. Four separate beads catch the light.
    k.cyl(k.O,k.Y,.0016,"37b1c6",k.ENAMEL,5)
    for j in range(4):
        k.ell((.002*sin(j*4),.105+.239*j,0),(.004,.053,.004),AQUA,k.LIGHT,6,4)


def cog(p, radius, teeth, dye):
    with k.place(p):
        ring(k.O, .77*radius, .153*radius, dye, teeth*2)
        for i in range(teeth):
            with k.place(k.O,k.roll(i*tau/teeth)):
                k.box((0,.925*radius,0),(.23*radius,.284*radius,.182*radius),dye,k.ALLOY,0)
                if i%3==0:
                    k.box((0,.389*radius,0),(.165*radius,.711*radius,.176*radius),dye,k.ALLOY,0)
        k.cyl((0,0,-.014),(0,0,.014),.23*radius,BRASS,k.ALLOY,10)
        pin((0,0,.013),.128*radius,INK)


def fitter_desk():
    # Red portable blower with two shafts, air gauge and wound field coil.
    palm_rest()
    enamel((-.033,.018,.004),(.363,.035,.154),CHERRY)
    enamel((-.034,.066,.004),(.318,.074,.065),NAVY)
    for j in range(7):
        k.box((-.169+j*.024,.06,.039),(.011,.034,.008),SILVER,k.ALLOY,.002)
    for x in (-.118,.022):
        k.cyl((x,.108,-.029),(x,.108,.075),.031,INK,k.ENAMEL,12)
        k.box((x,.084,0),(.058,.105,.029),BRASS,k.ALLOY,.006)
    ring((.022,.108,.073),.084,.009,CHERRY,24,k.ENAMEL)
    ring((.022,.108,.083),.082,.0029,GOLD,24)
    for s in k.SIDES:
        k.beam((.022+s*.053,.039,.064),(.022+s*.031,.02,.042),.015,.019,BRASS,k.ALLOY,.002)
    for x in (.147,.224):
        k.turn((x,.0,.03),[(0,.036),(.011,.037),(.016,.028),(.106,.027),(.11,.031),
                             (.125,.031)],NAVY,k.ENAMEL,10)
        for i in range(7):
            k.hoop((x,.031+i*.011,.03),.028,.0047,COPPER,k.ALLOY,12,5)
    k.cyl((.148,.126,.028),(.221,.126,.028),.008,SILVER,k.ALLOY,8)
    with k.place((.187,.12,.064)):
        k.cyl((0,0,-.015),k.O,.044,NAVY,k.ENAMEL,18)
        ring(k.O,.042,.004)
        pin(k.O,.037,IVORY)
        for j in range(7):
            with k.place(k.O,k.roll((j-3)*.575)):
                k.box((0,.028,.004),(.004,.008,.003),INK,k.PLAIN,0)
        k.beam((0,-.006,.008),(.021,.018,.008),.005,.005,CHERRY,k.ENAMEL,.001)
        pin((0,0,.008))


def fitter_tool():
    cog((0,0,.047),.051,12,GOLD)
    cog((0,0,-.045),.044,12,BRASS)
    # The handle is on the passenger's side. A matching sweep on
    # the pilot's side makes the slow crank legible through the shroud.
    k.cyl((0,0,.074),(0,0,.081),.026,TEAL,k.ENAMEL,12)
    ring((0,0,.081),.024,.0023,GOLD,12)
    k.beam((-.007,0,.083),(.020,0,.083),.006,.004,IVORY,k.ENAMEL,0)
    pin((0,0,.085),.006)
    pin((-.015,0,.081),.0035,IVORY)
    k.cyl((0,0,-.07),(0,0,.046),.01,SILVER,k.ALLOY,9)
    k.box((.022,0,-.067),(.06,.015,.009),CHERRY,k.ENAMEL,.004)
    k.cyl((.042,0,-.07),(.042,0,-.129),.011,HIDE,k.WOOD,9)


def fitter_motion():
    for i in range(6):
        with k.place(k.O,k.roll(tau*i/6)):
            with k.place((0,.043,0),k.yaw(.49)):
                k.ell(k.O,(.019,.03,.004),["55d5c1","38a4ae"][i%2],k.ENAMEL,9,4,.18)
    k.cyl((0,0,-.018),(0,0,.006),.022,COPPER,k.ALLOY,12)
    k.ell((0,0,.007),(.016,.016,.017),GOLD,k.ALLOY,9,4)


def cartographer_desk():
    # A real layered relief map. Survey pins on the peaks, an estuary
    # and a line of shoals run across the folded paper.
    palm_rest()
    enamel((0,.012,.016),(.506,.023,.177),HIDE)
    k.box((0,.025,.016),(.483,.005,.169),LINEN,k.CANVAS,.002)
    k.box((0,.029,.02),(.453,.005,.132),"339eb2",k.ENAMEL,.002)
    for s in k.SIDES:
        k.cyl((.234*s,.039,-.065),(.234*s,.039,.103),.014,IVORY,k.CANVAS,10)
        k.cyl((.234*s,.039,.058),(.234*s,.039,.074),.015,BRASS,k.ALLOY,9)
    for x,z,h,r in [(-.078,.032,.074,.052),(-.147,.051,.036,.044),(.10,.028,.073,.057),
                    (.163,.009,.042,.041),(.035,-.015,.032,.027)]:
        k.turn((x,.03,z),[(0.,r),(.01,r*.88),(.011,r*.74),(.024,r*.67)],"7eb659",k.LEAF,10)
        k.turn((x,.03,z),[(.024,r*.64),(.027,r*.51),(h,r*.15)],"b8784e",k.WOOD,9)
        if h>.05:
            k.turn((x,.03,z),[(h-.019,r*.35),(h+.006,.004)],IVORY,k.CANVAS,9)
            k.cyl((x,.03+h,z),(x,.071+h,z),.002,BRASS,k.ALLOY,5)
            k.panel((x,.055+h,z),(x,.071+h,z),(x+.025,.066+h,z),(x+.024,.052+h,z),
                    CHERRY,k.CANVAS,k.Z)
    for j in range(9):
        k.ell((-.019+.006*sin(j),.032,.073-.012*j),(.005,.003,.004),IVORY,k.CANVAS,6,3)
    k.cyl((-.157,.042,.106),(.158,.042,.106),.0035,GOLD,k.ALLOY,6)


def cartographer_tool():
    # Brass dividers with two needle points, ink well in the joint.
    k.cyl((0,0,-.027),(0,0,.031),.011,HIDE,k.WOOD,9)
    for s in k.SIDES:
        k.beam((.006*s,0,.014),(.035*s,-.056,.058),.009,.014,GOLD,k.ALLOY,.003)
        k.cyl((.035*s,-.056,.058),(.043*s,-.072,.066),.0025,INK,k.ALLOY,5)
    pin((0,0,.031),.013,TEAL)
    pin((0,0,.034),.005)


def cartographer_motion():
    # An aerostat on a sliding traveller just above the coast.
    k.cyl((0,-.113,0),k.O,.0022,BRASS,k.ALLOY,6)
    k.cyl((-.018,-.113,0),(.018,-.113,0),.006,INK,k.ENAMEL,8)
    k.ell((0,.012,0),(.067,.03,.03),CHERRY,k.ENAMEL,14,7,.32)
    for s in k.SIDES:
        with k.place((.029*s,.012,0),k.roll(pi/2)):
            k.hoop(k.O,.027,.0036,IVORY,k.CANVAS,12,4)
        k.cyl((.017*s,-.009,0),(.012*s,-.033,0),.0024,GOLD,k.ALLOY,5)
        with k.place((-.052,.012,0),k.roll(.33*s)):
            k.ell((-.012,.018*s,0),(.018,.023,.005),GOLD,k.ALLOY,8,4)
    enamel((0,-.032,0),(.036,.018,.022),NAVY)
    for j in range(3):
        pin((.009*(j-1),-.031,.011),.0026,IVORY)


def baker_desk():
    # Gingham over a wooden cutting board, a turntable and a pot of glaze.
    palm_rest()
    enamel((-.021,.012,.033),(.496,.022,.156),CHECK_COLOR,CHECK)
    enamel((-.053,.027,.022),(.279,.015,.159),OAK,k.WOOD)
    k.cyl((-.054,.03,.018),(-.054,.048,.018),.066,TEAL,k.ENAMEL,16)
    with k.place((.135,.02,.039)):
        k.turn(k.O,[(0,.042),(.012,.048),(.069,.048),(.081,.04),(.094,.04)],
               "bc3926",k.ENAMEL,14)
        k.cyl((0,.021,0),(0,.063,0),.049,IVORY,k.CANVAS,14)
        k.hoop((0,.091,0),.04,.004,GOLD,k.ALLOY,14,5)
        k.cyl((0,.094,0),(0,.096,0),.037,"e56f1e",k.POT,12)
        pin((0,.045,.049),.018,CHERRY)
        pin((0,.048,.052),.007,IVORY)
    for x in (-.219,.219):
        for j in range(2):
            with k.place((x,.047,.061-j*.049), k.roll(-.091+j*.15)):
                k.ell(k.O,(.038,.022,.028),"ffa13f",k.PLAIN,10,5,.28)
                for s in k.SIDES:
                    k.ell((.008*s,.019,.005),(.0035,.0035,.013),IVORY,k.PLAIN,7,3)
    k.cyl((.172,.038,.069),(.254,.038,.095),.0055,"af5616",k.WOOD,7)


def baker_tool():
    k.cyl((0,.01,-.034),(.026,-.019,.067),.009,CHERRY,k.ENAMEL,9)
    k.cyl((.018,-.01,.044),(.026,-.019,.069),.013,GOLD,k.ALLOY,8)
    k.box((.029,-.026,.078),(.048,.021,.023),SILVER,k.ALLOY,.004)
    for i in range(7):
        k.beam((.014+.005*i,-.028,.083),(.009+i*.007,-.048,.104),
               .0065,.007,["ffc76a","e88b38"][i%2],k.LEAF,.001)


def baker_motion():
    # The fruit tart turns under the pastry brush. Twisted crust with
    # alternating cherry and blueberry rosettes over the custard.
    k.turn(k.O,[(0,.054),(.004,.087),(.014,.093)],IVORY,k.POT,18)
    k.hoop((0,.013,0),.093,.003,GOLD,k.ALLOY,18,4)
    k.turn(k.O,[(.014,.061),(.032,.078),(.038,.073)],"dc6b27",k.PLAIN,18)
    k.cyl((0,.034,0),(0,.042,0),.068,"ffdf8e",k.PLAIN,16)
    for i in range(17):
        with k.place(k.O,k.yaw(tau*i/17)):
            with k.place((0,.039,.072),k.roll(.36)):
                k.ell(k.O,(.019,.008,.009),"ffad48",k.PLAIN,8,3)
    for i in range(10):
        with k.place(k.O,k.yaw(tau*i/10)):
            k.ell((0,.046,.045),(.012,.011,.016),CHERRY if i%2 else "553568",k.POT,8,4)
            k.ell((.003,.055,.043),(.002,.002,.003),IVORY,k.PLAIN,5,3)
    k.ell((0,.046,0),(.024,.012,.024),"eb6623",k.POT,10,4)


def envelope(p, size, hue):
    with k.place(p):
        k.box(k.O,(.157*size,.009,.087*size),hue,k.CANVAS,.003)
        for s in k.SIDES:
            k.beam((.074*size*s,.005,.039*size),(0,.005,-.007*size),.003,.003,OAK,k.CANVAS,0)


def courier_desk():
    # Tabletop press with two rails, a lacquered postbox and tied dispatches.
    palm_rest()
    enamel((-.091,.012,.006),(.263,.024,.196),NAVY)
    for x in (-.158,-.024):
        k.cyl((x,.024,-.073),(x,.024,.081),.005,GOLD,k.ALLOY,8)
        k.cyl((x,.015,.081),(x,.181,.081),.009,BRASS,k.ALLOY,9)
        k.ell((x,.18,.081),(.016,)*3,GOLD,k.ALLOY,8,4)
    k.box((-.091,.161,.08),(.169,.026,.029),CHERRY,k.ENAMEL,.007)
    k.box((-.091,.161,.019),(.042,.021,.129),CHERRY,k.ENAMEL,.006)
    k.cyl((-.091,.141,-.018),(-.091,.19,-.018),.019,BRASS,k.ALLOY,10)
    with k.place((.093,0,.024)):
        enamel((0,.048,0),(.123,.096,.111),CHERRY)
        with k.place((0,.097,0), k.pitch(pi/2)):
            k.cyl((0,-.054,0),(0,.054,0),.061,CHERRY,k.ENAMEL,14)
        k.box((0,.099,.057),(.091,.016,.009),INK,k.ENAMEL,.003)
        k.box((0,.086,.059),(.097,.005,.011),GOLD,k.ALLOY,0)
        k.box((0,.047,.06),(.072,.037,.01),IVORY,k.CANVAS,.002)
        pin((0,.047,.066),.013,CHERRY)
        for s in k.SIDES:
            k.beam((.035*s,.063,.066),(0,.047,.066),.003,.003,HIDE,k.CANVAS,0)
    with k.place((.219,0,.012),k.yaw(-.14)):
        enamel((0,.049,0),(.104,.098,.103),"bc7547",k.CANVAS)
        for a in (0,pi/2):
            with k.place(k.O,k.yaw(a)):
                k.box((0,.051,0),(.013,.103,.109),IVORY,k.CANVAS,.002)
        pin((0,.101,0),.012,CHERRY,k.Y)
    for j in range(3):
        envelope((-.208,.007+j*.011,.032-.018*j),.7,[IVORY,LINEN,"98d7e1"][j])


def courier_tool():
    # Striker in the central sleeve. A broad horizontal lever reaches back
    # from its collar to the courier's right palm.
    k.cyl(k.O,(0,.182,0),.011,SILVER,k.ALLOY,10)
    k.cyl(k.O,(0,.032,0),.029,GOLD,k.ALLOY,12)
    k.cyl((0,.0,0),(0,.004,0),.023,CHERRY,k.ENAMEL,12)
    k.ell((0,.18,0),(.021,)*3,BRASS,k.ALLOY,10,5)
    k.cyl((0,.035,0),(-.027,.044,-.109),.009,COPPER,k.ALLOY,9)
    k.cyl((-.016,.041,-.069),(-.03,.045,-.126),.014,TEAL,k.ENAMEL,10)


def courier_motion():
    enamel(k.O,(.191,.018,.119),TEAL)
    envelope((0,.012,0),.96,IVORY)
    k.cyl((0,.017,0),(0,.021,0),.021,CHERRY,k.ENAMEL,12)
    pin((0,.021,0),.009,GOLD,k.Y)
    k.box((0,.009,.059),(.073,.029,.012),HIDE,k.CANVAS,.004)
    for x in (-.024,.024):
        pin((x,.011,.065))


def astronomer_desk():
    # Brass tracking telescope, red book of phases and a second little
    # ringed world with two moons on a clockwork ecliptic.
    palm_rest()
    with k.place((-.083,0,.009)):
        k.turn(k.O,[(.0,.087),(.009,.087),(.021,.059),(.031,.044),(.045,.04)],
               "1a4460",k.ENAMEL,16)
        k.hoop((0,.014,0),.072,.004,GOLD,k.ALLOY,16,4)
        for s in k.SIDES:
            x=.051*s
            k.beam((x,.019,0),(x,.112,0),.012,.016,BRASS,k.ALLOY,.004)
            k.face((x,.112,0),(.99*s,0,0),.018,GOLD,k.ALLOY,9,.01)
    with k.place((.134,0,.036),k.yaw(.065)):
        k.box((0,.013,0),(.173,.026,.126),HIDE,k.CANVAS,.004)
        k.box((0,.014,0),(.167,.014,.128),LINEN,k.CANVAS,.002)
        k.cyl((0,.026,0),(0,.04,0),.055,BRASS,k.ALLOY,14)
        k.cyl((0,.04,0),(0,.136,0),.009,GOLD,k.ALLOY,8)
        k.ell((0,.135,0),(.046,)*3,"337eaa",k.ENAMEL,14,7,.39)
        with k.place((0,.135,0),k.roll(.26)):
            k.hoop(k.O,.063,.0067,GOLD,k.ALLOY,20,5)
            k.hoop(k.O,.054,.0034,IVORY,k.CANVAS,20,4)
        for j in range(5):
            pin((-.034+j*.016,.015,.064),.003,GOLD)


def astronomer_tool():
    k.cyl((-.058,0,0),(.059,0,0),.007,SILVER,k.ALLOY,9)
    with k.place(k.O,k.pitch(pi/2)):
        k.turn(k.O,[(-.117,.014),(-.087,.014),(-.083,.021),(-.046,.022),
                    (-.042,.031),(.058,.033),(.067,.044),(.123,.044)],
               "313052",k.ENAMEL,14)
        for y,r in [(-.076,.024),(-.039,.034),(.064,.044),(.123,.046)]:
            k.cyl((0,y-.006,0),(0,y+.006,0),r,GOLD,k.ALLOY,14)
        k.cyl((0,.128,0),(0,.132,0),.038,"1dbacb",k.ENAMEL,14)
        k.ell((.008,.132,.013),(.017,.004,.009),AQUA,k.LIGHT,8,4)
        k.cyl((-.03,-.028,0),(-.056,-.027,0),.006,BRASS,k.ALLOY,7)
        k.cyl((-.053,-.115,0),(-.053,.014,0),.011,COPPER,k.ALLOY,9)


def astronomer_motion():
    with k.place(k.O,k.pitch(.71)):
        k.hoop(k.O,.082,.0026,SILVER,k.ALLOY,26,5)
        k.ell((.082,0,0),(.014,)*3,"ff9748",k.LIGHT,9,4)
        k.ell((-.082,0,0),(.01,)*3,AQUA,k.LIGHT,9,4)


CHECK_COLOR = "fff1d5"

if __name__ == "__main__":
    output = Path(sys.argv[1])
    bake(output, "boarder_perch", perch)
    for trade in ("botanist","fitter","cartographer","baker","courier","astronomer"):
        for part in ("desk","tool","motion"):
            stem = trade + "_" + part
            bake(output, "boarder_" + stem, globals()[stem])
