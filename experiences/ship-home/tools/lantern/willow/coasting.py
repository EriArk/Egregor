# SPDX-License-Identifier: GPL-3.0-or-later
"""A Willow-line launch. Aft is +Z, tangent entrance on the port side."""
from foundry import (
    ALLOY, ENAMEL, GLASS, LIGHT, LIT, O, WOOD, X, Y, Z,
    box, cos, cyl, hoop, pi, pitch, place, roll, rounded,
    sin, tube, turn, yaw,
)
from outer.sections import (
    BRASS, BURNISHED, COPPER, CREAM, DARK, EDGE, GLAZE, GUN, HONEY, IRON, LEAD,
    MINT, PETROL, RUBBER, SHELL, SIDES, bolt, face, loft,
)

# Tangent centres at each corner of the windscreen. The lower apron projects
# farther forward. Profiles meet at the waist and again below the canopy.
A = .838
B = 2.027
WAIST = 1.143


def skin(profile, c, mat=ENAMEL, caps=False):
    loft(A, B, profile, c, mat, 9, caps)


def fuselage():
    # Separation of the cushion, waterline, lower trim and wrap-around glass
    # gives a continuous profile through the nose and both passenger doors.
    skin([(-.716,.563),(-.666,.758),(-.607,.882),(-.469,.995),
          (-.237,1.05),(-.214,1.03)], DARK, ALLOY, True)
    for y, r, c in [(-.581,.946,COPPER),(-.493,.999,BRASS),(-.372,1.047,BRASS)]:
        skin([(y-.023,r-.019),(y-.011,r),(y+.013,r),(y+.028,r-.012)],c,ALLOY)
    skin([(-.421,.995),(-.367,1.042),(-.305,1.112),(-.169,1.168),
          (-.074,1.178),(-.021,1.151)], PETROL)
    skin([(-.112,1.177),(-.093,1.19),(-.075,1.178)],BRASS,ALLOY)
    # Floor and waist are separate, to avoid a cap across the passenger cabin.
    skin([(-.093,1.077),(-.078,1.168),(.004,1.182),(.145,1.18),
          (.41,1.138),(.529,1.115),(.556,1.07),(.506,1.024),(.0,1.034)], SHELL)
    skin([(.471,1.125),(.49,1.142),(.531,1.153),(.579,1.146),
          (.603,1.123),(.60,1.008),(.536,.987),(.493,1.055)], PETROL)
    skin([(.492,1.144),(.51,1.164),(.531,1.153)],BRASS,ALLOY)
    skin([(.559,1.062),(.628,1.131),(.994,1.148),(1.286,1.134),(1.63,1.082),
          (1.815,1.054)],"6de3d8",GLASS)
    for y,r,colour in [(.61,1.112,BRASS),(1.712,1.092,BURNISHED),(1.787,1.083,BRASS)]:
        skin([(y-.021,r-.035),(y-.008,r+.014),(y+.016,r+.009),(y+.027,r-.02)],colour,ALLOY)
    skin([(1.782,.954),(1.766,1.067),(1.818,1.122),(1.922,1.111),
          (2.058,1.018),(2.213,.818),(2.283,.654),(2.326,.306)],SHELL,ENAMEL)
    skin([(1.875,1.136),(1.937,1.118),(2.035,1.065),(2.217,.838),(2.305,.639),
          (2.335,.366),(2.327,.29)],PETROL,ENAMEL)
    rounded((0.,2.30,0.),(2.43,.048,4.864),PETROL,ENAMEL,.36,.018,6)
    skin([(1.893,1.131),(1.91,1.148),(1.933,1.141),(1.95,1.102)],COPPER,ALLOY)
    # The corners and mullions use a strip that follows the windscreen rake.
    for s in SIDES:
        for r in SIDES:
            for k in (0,pi/6,pi/3,pi/2):
                pillar(A*s,B*r,s*cos(k),r*sin(k),k in (0,pi/2))
            for x in (-.52,0.,.52):
                if s<0 and x!=0:continue
                if s>0 and x==0:continue
                pillar(x,B*r,0,r,False)
        for z in (-1.474,-.764,.033,.817,1.508):
            if s<0 and z>.6:continue
            pillar(A*s,z,s,0,False)
        # Keep the long side windows clear. A belt and cove lights pick out
        # the destination at a glance when approaching from behind the crane.
        with place((1.98*s,0,0),yaw(s*pi/2)):
            for j in range(-3,4):
                if s<0 and j>1:continue
                z=j*.539
                bolt((z,.423,.006),Z,.012,BRASS)
                bolt((z,.067,.039),Z,.012,BRASS)
                if j in (-3,-2):
                    face((z,.218,.035),.4,.13,.041,BURNISHED,ALLOY,.049)
                    face((z,.218,.058),.328,.049,.021,MINT,LIGHT,.024)
            for j in range(4):
                z=-1.648+j*1.071
                face((z,1.877,-.014),.804,.054,.034,DARK,ENAMEL,.022)
                face((z,1.875,.013),.587,.022,.021,CREAM,LIGHT,.009,.004)
            for j in range(9):
                bolt((j*.454-1.83,1.951,-.029),Z,.011,COPPER)
    # Meteor shield, fine capline, roof trunking and transmitter.
    rounded((0,2.315,.182),(2.087,.112,3.961),GUN,ALLOY,.409,.036)
    rounded((0,2.369,.175),(2.018,.093,3.901),GLAZE,ENAMEL,.349,.03)
    for s in SIDES:
        with place((0,2.383,s*.853+.176)):
            rounded(O,(1.492,.076,1.367),BURNISHED,ALLOY,.21,.025)
            rounded((0,.048,0),(1.404,.06,1.272),PETROL,ENAMEL,.186,.026)
            for i in range(-4,5):
                rounded((0,.081,i*.112),(.963,.019,.057),DARK,ALLOY,.021,.007,2)
    for x in (-1.057,1.057):
        for z in (-1.387,1.421):
            cyl((x,2.321,z),(x,2.446,z),.042,BRASS,ALLOY,10)
        tube([(x,2.308,-1.658),(x,2.428,-1.495),(x,2.45,-1.39),
              (x,2.45,1.41),(x,2.428,1.514),(x,2.309,1.65)],.028,BRASS,ALLOY)
    # Leading bumper and paired marker lights under the brass chevron.
    for end in SIDES:
        with place((0,0,end*3.152),yaw(pi if end<0 else 0.)):
            for s in SIDES:
                face((s*.728,.257,.055),.345,.208,.119,BURNISHED,ALLOY,.091,.026)
                face((s*.728,.257,.115),.32,.177,.053,DARK,ALLOY,.074,.017)
                for k in (-1,1):
                    with place((s*.728+k*.071,.258,.145),pitch(pi*.5)):
                        turn(O,[(-.016,.062),(.012,.065),(.023,.052)],BRASS,ALLOY,12)
                        cyl((0,.021,0),(0,.029,0),.043,CREAM if end<0 else "fd7357",LIGHT,16)
                tube([(0,.17,.081),(s*.163,.229,.086),(s*.514,.298,.076)],.019,BRASS)
            face((0,.329,.087),.184,.186,.039,DARK,ENAMEL,.087)
            with place((0,.329,.111),pitch(pi*.5)):
                hoop(O,.084,.008,BRASS,ALLOY,16,5)
                turn(O,[(0,.058),(.013,.056),(.023,.049)],MINT,LIT,12)
            face((0,-.079,.026),1.529,.091,.13,IRON,ALLOY,.038)
            for i in range(7):
                face((i*.182-.546,-.071,.104),.097,.019,.029,HONEY,LIGHT,.008,.004)


def pillar(x,z,nx,nz,thick):
    points=[(x+(r+.008)*nx,y,z+(r+.008)*nz)
            for y,r in [(.546,1.123),(.635,1.131),(.994,1.148),(1.286,1.134),
                        (1.63,1.082),(1.796,1.064)]]
    tube(points,.056 if thick else .034,DARK,ENAMEL,8)
    trim=.054 if thick else .034
    tube([(a+nx*trim,b,c+nz*trim) for a,b,c in points],.012,BRASS,ALLOY,6)
    if thick:
        for p in [points[1],points[-2]]:
            bolt((p[0]+nx*.057,p[1],p[2]+nz*.057),(nx,0,nz),.014,BRASS)


def thrusters():
    for s in SIDES:
        with place((s*1.838,-.298,.026)):
            rounded((0,.138,0),(.561,.179,4.812),DARK,ALLOY,.224,.047)
            for end in SIDES:
                with place((0,0,end*1.93),pitch(end*pi*.5)):
                    turn(O,[(-.684,.078),(-.516,.157),(-.395,.21),
                            (.236,.228),(.416,.207),(.487,.177)],PETROL,ENAMEL,20)
                    for y in (-.383,.26,.438):
                        turn((0,y,0),[(0,.217),(.02,.244),(.067,.234),(.089,.21)],BRASS,ALLOY,20,False)
                    turn(O,[(.47,.218),(.524,.225),(.582,.196),(.606,.147)],IRON,ALLOY,20)
                    hoop((0,.605,0),.156,.017,COPPER,ALLOY,20,6)
                    cyl((0,.602,0),(0,.612,0),.132,MINT,LIGHT,20)
                    hoop((0,.614,0),.091,.008,LEAD,ALLOY,16,6)
            for j in range(-2,3):
                rounded((0,-.016,j*.431),(.51,.136,.375),PETROL,ENAMEL,.061,.026)
            for end in SIDES:
                with place((-.345*s,-.24,1.723*end)):
                    turn(O,[(-.166,.231),(-.103,.299),(.141,.311)],GUN,ALLOY,20)
                    hoop((0,-.149,0),.257,.022,BRASS,ALLOY,20)
                    cyl((0,-.183,0),(0,-.161,0),.18,MINT,LIGHT,20)


def hatch():
    # This air curtain and its retractable gangboard align with EXIT at z=1.85.
    with place((-1.987,0,1.774),yaw(-pi*.5)):
        face((0,.916,-.046),1.174,1.895,.171,PETROL,ENAMEL,.143,.025)
        for side in SIDES:
            x=side*.257
            face((x,.916,.048),.498,1.806,.059,BRASS,ALLOY,.073,.012)
            face((x,.917,.083),.471,1.768,.036,SHELL,ENAMEL,.064,.01)
            face((x,1.167,.102),.373,.981,.03,DARK,ENAMEL,.125,.008)
            face((x,1.167,.118),.309,.865,.021,"174449",ENAMEL,.111,.005)
            for j in range(4):
                face((x,.245+.05*j,.113),.28,.026,.02,PETROL,ALLOY,.01,.003)
        face((0,1.815,.066),.794,.031,.039,MINT,LIGHT,.012)
        for s in SIDES:
            face((s*.556,.916,.069),.042,1.651,.07,COPPER,ALLOY,.02)
        face((0,1.035,-.163),1.183,1.84,.123,PETROL,ENAMEL,.145)
        for s in SIDES:
            face((s*.247,1.131,-.23),.394,1.289,.043,DARK,ALLOY,.137)
            face((s*.246,1.131,-.254),.332,1.218,.039,"255357",ENAMEL,.132)
            face((s*.041,1.004,-.289),.043,.314,.071,BRASS,ALLOY,.018)
        face((0,1.931,-.292),.635,.038,.045,HONEY,LIGHT,.016)
