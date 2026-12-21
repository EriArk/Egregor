# SPDX-License-Identifier: GPL-3.0-or-later
"""Segmented pressure ring, rounded ceiling returns and port/starboard pipework."""
from math import cos, pi, sin, sqrt, tan, tau
from foundry import (
    ALLOY, CORD, ENAMEL, FLOOR, LIGHT, O, X, Y, Z, add, box, cyl, ell, hoop,
    madd, norm, pitch, place, rounded, scale, sub, tube, turn, yaw,
)
from stock import (
    BAND, BRONZE, CABLE, DARK, INK, IRON, IVORY, LIP, RED, SEAL, STEEL, bezel,
    button, face, ferrule, grille, line, polygon, rim, screw,
)

# Coordinates relative to the pressure room, whose centre is 55 cm
# forward of the ship's origin.
SHAFT=(-1.6,0,3.10)
WINDOW="203337"
PANEL="293f44"
HEADLINER="48484a"


def sector(angle,radius):
    return place((sin(angle)*radius,0,cos(angle)*radius),yaw(pi+angle))


def porthole():
    """Fixed inspection panel. The real gravity emitter remains exposed."""
    face((0,1.13,.008),(1.443,1.524,.115),IRON,ALLOY,.245,.032,4)
    face((0,1.13,.053),(1.364,1.449,.069),SEAL,ENAMEL,.211,.019,4)
    bezel((0,1.13,.069),1.402,1.468,.231,.022,STEEL,ALLOY,5,7)
    face((-.16,1.23,.067),(.861,.891,.051),DARK,ENAMEL,.145,.021)
    # The powered lens is drawn on the original axis (z = .095).
    with place((-.16,1.23,.078)):
        button(O,.306,.014,IRON,ALLOY,32)
        button((0,0,.031),.117,.009,INK,ENAMEL,26)
        rim((0,0,.041),.114,.005,DARK,ENAMEL,24,5)
        rim((0,0,.014),.288,.026,BAND,ALLOY,32,7)
        rim((0,0,.019),.241,.020,SEAL,ENAMEL,28)
        rim((0,0,.021),.221,.007,STEEL)
        for i in range(8):
            screw((.318*cos(i*tau/8),.318*sin(i*tau/8),.018),.012,BAND)
    for i in range(5):
        face((.434,1.455-i*.101,.095),(.156,.037,.016),STEEL,ALLOY,.018,.007,2)
    face((-.04,.632,.092),(.788,.065,.023),DARK,ENAMEL,.032,.009,2)
    for i in range(6):
        screw((.604*(-1 if i%2 else 1),.594+.53*(i//2),.089),.015,IRON)


def wall():
    # Faceted tongue and groove panels over a continuous curved backing.
    turn(O,[(2.49,6.119),(2.435,6.212),(2.319,6.274),(2.182,6.308),
            (.121,6.308),(.027,6.249),(-.045,6.233)],SEAL,ENAMEL,80,False)
    for y,r,c in ((.141,6.24,IRON),(1.948,6.258,STEEL),(2.005,6.252,INK),
                  (2.354,6.164,BRONZE)):
        hoop((0,y,0),r,.014,c,ALLOY,72,5)
    for i in range(32):
        a=(i+.5)*tau/32
        # Most of the aft arc is hidden inside the shutter recesses.
        if abs(a-pi)<.698:continue
        if i in (10,11,20,21):continue  # recessed tool cupboards
        with sector(a,6.26):
            w=2.*6.236*tan(pi/32)
            face((0,.101,.003),(w-.012,.196,.094),WINDOW,ENAMEL,.024,.009,1)
            face((0,1.061,-.012),(w-.016,1.744,.092),PANEL if i%4 else INK,
                 ENAMEL,.027,.014,2)
            face((0,2.157,-.003),(w-.018,.379,.075),WINDOW,ENAMEL,.032,.011,2)
            for x in (-.544,.544):
                screw((x,1.873,.036),.016,IRON)
                screw((x,.271,.036),.016,IRON)
            for y in (.381,.438,1.835):
                box((0,y,.035),(w-.035,.011,.004),SEAL,ENAMEL,.001)
            if i%2==0:
                grille((0,2.158,.042),.672,.184,4)
            else:
                for x in (-.44,.44):screw((x,2.151,.042),.017,IRON)
            if i%2==0:
                x=w*.5
                face((x,.972,.048),(.073,1.911,.067),DARK,ENAMEL,.026,.009,2)
                for y in (.143,.879,1.701):
                    screw((x,y,.081),.014,BRONZE)
                line([(x,1.943,.086),(x,2.297,.086),(x,2.423,.225),
                      (x,2.434,.389)],.027,IRON,ALLOY,.051)
    for d in (-26.,26.,-116.,116.,-56.,60.):
        with sector(d*pi/180,6.168):
            sconce()
    # Two junctions carry parallel slender drops behind the engine lights.
    for d in (-26.,26.,-56.,60.):
        with sector(d*pi/180,6.18):
            for x in (-.038,.038):
                line([(x,.069,-.139),(x,.069,0),(x,1.353,0),
                      (x,1.452,.068)],.013,STEEL,ALLOY,.041,8)
                ferrule((x,.068,-.061),Z,.023,.064,BRONZE,8)
                ferrule((x,1.315,0),Y,.024,.054,IRON,8)
                for y in (.232,.658,1.249):
                    ferrule((x,y,0),Y,.019,.059,BRONZE,8)
            face((0,.739,.018),(.154,.196,.063),DARK,ENAMEL,.027,.013,2)
            for x in (-.051,.051):
                for y in (.681,.797):screw((x,y,.052),.009)


def sconce():
    """Warm caged work light with a sealed gland."""
    y=1.595
    face((0,y,-.049),(.221,.424,.118),DARK,ENAMEL,.101,.029,3)
    with place((0,y,.069)):
        ell(O,(.084,.177,.084),"ffd49a",LIGHT,14,8)
        for s in (-1,1):
            hoop((0,s*.078,0),.093,.007,IRON,ALLOY,18,5)
            ferrule((0,s*.155,0),Y,.077,.044,BRONZE,16)
            ferrule((0,s*.185,0),Y,.048,.038,IRON,12)
        for j in range(6):
            with place(O,yaw(j*tau/6)):
                tube([(0,-.162,.051),(0,-.13,.082),(0,-.073,.094),
                      (0,.073,.094),(0,.13,.082),(0,.162,.051)],.006,IRON,ALLOY,5)


def downlight(x,z):
    with place((x,2.475,z)):
        turn(O,[(-.048,.147),(-.041,.176),(-.029,.19),(.014,.198)],INK,ENAMEL,24)
        hoop((0,-.047,0),.145,.015,STEEL,ALLOY,22,6)
        cyl((0,-.055,0),(0,-.035,0),.113,IVORY,LIGHT,24)
        hoop((0,-.055,0),.118,.006,BAND,ALLOY,22,5)


def ceiling():
    up=scale(Y,-1)
    last=None
    for i in range(81):
        a=tau*i/80
        edge=(6.156*cos(a),2.478,6.156*sin(a))
        rimpoint=madd(SHAFT,norm(sub((edge[0],0,edge[2]),SHAFT)),.853)
        inner=add(rimpoint,(0,2.478,0))
        if last:polygon([last[0],inner,edge,last[1]],up,HEADLINER,FLOOR)
        last=(inner,edge)
    with place(SHAFT):
        turn(O,[(2.479,1.022),(2.441,.996),(2.438,.879),
                (2.453,.853),(2.488,.851)],STEEL,ALLOY,48,False)
        hoop((0,2.442,0),.881,.012,BAND,ALLOY,48,5)
        hoop((0,2.451,0),.997,.014,IRON,ALLOY,48,5)
        for i in range(20):
            with place(O,yaw(tau*i/20)):
                cyl((0,2.438,.937),(0,2.423,.937),.014,IRON,ALLOY,6)
    for i in range(-4,5):
        z=i*1.235+.117
        span=sqrt(6.113**2-z**2)
        dy=z-SHAFT[2]
        if abs(dy)<1.018:
            margin=sqrt(1.018**2-dy**2)
            cuts=[(-span,SHAFT[0]-margin),(SHAFT[0]+margin,span)]
        else:cuts=[(-span,span)]
        for x0,x1 in cuts:
            box(((x0+x1)/2,2.476,z),(x1-x0,.008,.016),SEAL,ENAMEL,.002)
    for i in range(-4,5):
        x=i*1.12
        span=sqrt(6.103**2-x**2)
        dx=x-SHAFT[0]
        if abs(dx)<1.018:
            margin=sqrt(1.018**2-dx**2)
            cuts=[(-span,SHAFT[2]-margin),(SHAFT[2]+margin,span)]
        else:cuts=[(-span,span)]
        for z0,z1 in cuts:
            if z1-z0>.022:
                box((x,2.474,(z0+z1)/2),(.014,.008,z1-z0),SEAL,ENAMEL,.002)
    for s in (-1,1):
        for z in (-2.281,-.139,1.934):
            with place((s*.628,2.457,z),pitch(pi*.5)):
                grille(O,.308,.584,9)
        for x,z in ((4.512,-2.959),(1.464,4.789),(3.966,1.895)):
            downlight(s*x,z)
        for z in (-4.244,-1.771,.686,4.34):
            x=1.19*s
            for d in (-1,1):
                cyl((x,2.465,z+d*.046),(x,2.479,z+d*.046),.012,STEEL,ALLOY,6)
    # The live diffusers are still driven by ShipInterior's light circuit.
    for z in (-3.3,3.5):
        # The shorter forward unit does not bridge the lift opening.
        half=.52 if z>0 else .805
        rounded((0,2.446,z),(2.*half+.142,.071,.305),DARK,ENAMEL,.091,.018)
        for s in (-1,1):
            cyl((-half,2.403,z+s*.114),(half,2.403,z+s*.114),.014,IRON,ALLOY,8)
            rounded((s*(half+.027),2.409,z),(.085,.071,.286),STEEL,ALLOY,.04,.017,2)
            for k in (-1,1):
                x=s*(half+.028)
                cyl((x,2.366,z+k*.078),(x,2.393,z+k*.078),.013,BRONZE,ALLOY,6)


def supply(side):
    """Two insulated runs and the thin return between double saddle bands."""
    for i,(x,r,col) in enumerate(((2.746,.059,CABLE),(2.885,.063,"c3ad8b"),
                                  (3.009,.041,"9c3f2d"))):
        a=x*side
        y=2.346 if i!=2 else 2.352
        stop=(1.717+i*.15)*side
        z=5.472-i*.051
        points=[(stop,2.023,z),(stop,y,z),(side*(2.109+i*.143),y,z),
                (a,y,4.743-i*.157),(a,y,-3.858+i*.09),
                ((x-.394)*side,y,-4.221),((x-.394)*side,y,-4.486)]
        line(points,r,col,CORD if i==1 else ENAMEL,.129,12)
        for v in (-3.484,-1.935,-.412,1.076,2.58,4.142):
            ferrule((a,y,v),Z,r+.008,.112,DARK,12)
            for t in (-.051,.051):
                ferrule((a,y,v+t),Z,r+.013,.018,STEEL,12)
        for v in (-2.62,.44,3.49):
            ferrule((a,y,v),Z,r+.005,.032,BRONZE,10)
        ferrule((stop,2.148,z),Y,r+.02,.093,STEEL)
        ferrule((stop,2.118,z),Y,r+.023,.029,BAND)
    for z in (-3.484,-1.935,-.412,1.076,2.58,4.142):
        x=side*2.872
        rounded((x,2.449,z),(.521,.049,.133),DARK,ENAMEL,.053,.017,2)
        for s in (-1,1):
            cyl((x+s*.199,2.398,z),(x+s*.199,2.461,z),.018,IRON,ALLOY,6)
    # Distribution cable and a thinner return leading into the central bus.
    for i,col in enumerate((STEEL,RED)):
        x=side*(2.577+i*.072)
        end=side*(.253+i*.089)
        y=2.404
        x0=side*(2.28+i*.085)
        line([(end,2.125,5.923),(end,y,5.923),(side*1.513,y,5.71),
              (side*2.08,y,5.302),(x,y,4.884),(x,y,-3.907),
              (x0,y,-4.201),(x0,y,-4.511)],.021,col,ALLOY,.083)
        for z in (-3.484,-.412,2.58,4.142):
            ferrule((x,y,z),Z,.034,.068,BRONZE,10)
        ferrule((end,2.204,5.923),Y,.035,.071,STEEL,10)
    face((side*2.299,2.35,-4.514),(.617,.215,.092),DARK,ENAMEL,.051,.019)
    bezel((side*2.299,2.35,-4.466),.592,.198,.047,.008,IRON,ALLOY,3,5)


def mains():
    supply(-1)
    supply(1)
    for s in (-1,1):
        for i in range(2):
            y=.36+.138*i
            line([(s*.479,y,5.70),(s*.88,y,5.70),(s*1.14,y,5.55),
                  (s*1.29,y,5.68)],.048,STEEL if i else CABLE,ALLOY,.063,10)
            for x in (.707,.844):
                ferrule((x*s,y,5.70),X,.058,.054,IRON,10)
    # Side branch carried over both core towers and the fuel return.
    for a,b in ((-1.382,-.337),(.401,1.145)):
        for i,col in enumerate((CABLE,"c8aa88",BRONZE)):
            r=5.571+i*.129
            y=2.353
            path=[(sin(t)*r,y,cos(t)*r)
                  for t in [a+(b-a)*j/22 for j in range(23)]]
            tube(path,.051 if i<2 else .035,col,ENAMEL if i<2 else ALLOY,10)
            for j in range(0,23,4):
                t=a+(b-a)*j/22
                ferrule(path[j],(cos(t),0,-sin(t)),.066 if i<2 else .049,.064,IRON,10)
        for k in (2,8,14,20):
            angle=a+(b-a)*k/22
            with sector(angle,5.692):
                rounded((0,2.449,0),(.126,.058,.468),IRON,ALLOY,.051,.013,2)
                for side in (-1,1):
                    cyl((0,2.363,side*.187),(0,2.446,side*.187),.012,BRONZE,ALLOY,6)
                box((0,2.351,0),(.078,.134,.368),DARK,ENAMEL,.02)
                button((0,2.341,.171),.024,.029,IRON,ALLOY,8)
                screw((0,2.341,.202),.012,LIP)
        for angle in (a,b):
            with sector(angle,5.74):
                with place((0,y,0),yaw(pi*.5)):
                    face(O,(.53,.214,.104),DARK,ENAMEL,.073,.018,2)
                    for side in (-1,1):
                        box((side*.21,.101,0),(.066,.078,.119),IRON,ALLOY,.013)
                        for u in (-1,1):
                            with place((side*.211,.045,u*.054),yaw(pi if u<0 else 0)):
                                screw(O,.017,STEEL)
