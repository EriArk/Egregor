# SPDX-License-Identifier: GPL-3.0-or-later
"""Three mechanical landmarks built around the same front pillar bearing."""
from mill import *


def yoke(edition):
    x,y,z=AXLE
    tint=TINT[edition]
    # Plinth around the joint between the public counter and the awning.
    table((x,3.621,z-.281),(1.182,.142,.677),NAVY,ENAMEL,.139,.027,2)
    table((x,3.693,z-.274),(.91,.057,.636),GOLD,ALLOY,.058,.016,2)
    for s in SIDES:
        lug((x+s*.251,3.691,z-.367),(x+s*.51,y-.421,z-.073),.12,.148,COPPER)
        cyl((x+s*.401,3.65,z-.32),(x+s*.401,3.65,z+.096),.068,GOLD,ALLOY,9)
        rivet((x+s*.401,3.65,z+.107),.044)
    with place(AXLE):
        race((0,0,-.052),.824,.126,.232,GLAZE,COAT,48)
        race((0,0,.076),.774,.049,.063,GOLD,ALLOY,48)
        race((0,0,-.178),.828,.083,.027,COPPER,ALLOY,36)
        with place((0,0,.093),pitch(pi*.5)):
            hoop(O,.879,.019,GOLD,ALLOY,42,5)
        for j in range(24):
            with place(B=roll(j*pi/12)):
                major=j%6==0
                box((0,.823,.093),(.08 if major else .029,.093 if major else .057,.041),
                    BONE if major else tint,LIT,.003)
        if edition=='prism':
            observatory()
        elif edition=='cinder':
            gearbox()
        else:
            sounding()


def observatory():
    # The clock is open all the way through the outer two orbits. The
    # enamel image of the sky occupies only the central medallion.
    for i in range(8):
        with place(B=roll(i*pi*.25)):
            lug((0,.2,-.058),(0,.816,-.058),.049 if i%2 else .068,.047,BRONZE)
            if not i%2:
                jewel((0,.894,.037),.123,.269,VIOLET,6)
            else:
                roundel((0,.881,.109),.066,OPAL)
    race((0,0,-.018),.489,.026,.033,OPAL,LIT,32)
    disc((0,0,.006),.371,INDIGO,ENAMEL,.311,32)
    race((0,0,.014),.357,.037,.023,GOLD,ALLOY,32)
    disc((0,0,.311),.074,GOLD,ALLOY,.452,16)
    for i in range(10):
        with place(B=roll(i*tau/10)):
            box((0,.29,.037),(.027,.043,.027),BONE,LIT,0)
    # Slender equatorial ellipses, carried by the two horizontal pivots.
    for j in SIDES:
        pts=[(.749*cos(a),.237*sin(a)*j,-.031+.218*sin(a))
             for a in (k*tau/36 for k in range(37))]
        tube(pts,.014,GOLD,ALLOY,5,closed=True)


def planets(stage):
    # Two independently geared discs around the same sun.
    with stage.section(1,AXLE), place(AXLE):
        race((0,0,.238),.613,.023,.029,VIOLET,LIT,40)
        for i in range(3):
            with place(B=roll(i*tau/3)):
                lug((0,.054,.236),(0,.612,.236),.019,.026,GOLD)
                ell((0,.612,.234),(.089,.089,.089),[OPAL,VIOLET,AQUA][i],LIT,12,7)
                if i==0:
                    with place((0,.612,.243),pitch(.49)):
                        hoop(O,.136,.014,CITRUS,ALLOY,24,6)
    with stage.section(2,AXLE), place(AXLE):
        spoke((0,0,.321),.319,CITRUS,IVORY,12)
        ell((0,0,.341),(.139,.139,.121),CITRUS,LIGHT,12,7)


def gearbox():
    # Bearings at the pitch centres of the two exposed meshing gears.
    lug((-.804,0,-.033),(.804,0,-.033),.144,.081,COAL)
    for a in (-.124,.509):
        disc((a,0,.281),.072,BRONZE,ALLOY,.407,12)
        roundel((a,0,.289),.093,BONE)
    for i in range(4):
        with place(B=roll((i+.5)*pi/2)):
            panel((0,.899,-.016),(.327,.188,.285),SCARLET,ENAMEL,.054,.016)
            for x in (-.096,.096):
                rivet((x,.909,.148),.041)
            for j in range(3):
                box((0,.848+j*.044,.142),(.073,.022,.037),PEACH,LIT,0)
    tube(arc((0,0,-.129),.982,pi*.056,pi*.947,24),.057,COPPER,ALLOY,8)
    for s in SIDES:
        lug((s*.808,.111,-.126),(s*.981,.192,-.126),.092,.129)
        pipe([(s*.62,-.412,-.093),(s*.889,-.523,-.092),(s*.889,-.714,-.147),
              (s*.406,-.74,-.207)],.048)


def cog(stage,p,r,n,drive,tone):
    # A tooth starts on +Y. At the contact line the 20-tooth wheel
    # has a tooth on +X and the 10-tooth wheel a gap on -X.
    with stage.section(drive,p), place(p):
        race(O,r-.059,.071,.139,tone,ALLOY,n*2)
        race((0,0,.079),r-.064,.024,.024,PEACH,LIT,n*2)
        for j in range(n):
            with place(B=roll(j*tau/n)):
                box((0,r-.010,0),(.053,.054,.137),COPPER,ALLOY,.006)
        for i in range(5):
            with place(B=roll(i*tau/5)):
                box((0,.43*r,0),(.059,.769*r,.107),tone,ENAMEL,.011)
                rivet((0,r-.067,.089),.019)
        disc((0,0,.089),.107,tone,ENAMEL,.184,16)
        if drive==1:
            roundel((0,r-.064,.113),.049,CITRUS)


def sounding():
    # Open upper dial and a silver fan of sounding vanes under the float.
    for s in SIDES:
        lug((s*.786,.194,-.057),(0,.194,-.057),.074,.09,BRONZE)
        for j in range(4):
            t=j*.177
            u=s*(.421+t*.457)
            h=-.312+t*.83
            tube([(u,h,-.027),(s*.843,h+.091,-.04),(s*(1.007+.164*t),h+.269,-.068)],
                 .046,SEA,ENAMEL,7)
            ell((s*(1.007+.164*t),h+.269,-.068),(.061,.053,.067),AQUA,LIT,8,5)
    for j in range(13):
        a=-.941+1.882*j/12
        with place(B=roll(a)):
            d=.402+.095*cos(j*.841)
            lug((0,-.797,.017),(0,-d,.017),.103,.079,SEA,ENAMEL)
            box((0,-d,.069),(.076,.043,.036),MIST,LIT,.007)
    tube(arc((0,0,.085),.687,pi*1.17,pi*1.83,24),.019,GOLD,ALLOY,6)
    disc((0,.194,.403),.062,BRONZE,ALLOY,.565,16)
    roundel((0,.194,.423),.106,IVORY)


def float_arm(stage):
    # From rear to front on the same axle, the fixed vanes, tide
    # wheel and swinging weight occupy three different planes.
    with stage.section(3,add(AXLE,(0,.194,0))),place(add(AXLE,(0,0,.173))):
        lug((0,.194,.168),(0,-.659,.168),.058,.059,GOLD)
        ell((0,-.377,.184),(.147,.152,.104),AQUA,LIT,12,7)
        race((0,-.377,.181),.174,.034,.107,BRONZE,ALLOY,24)
        with place((0,-.643,.18),roll(pi*.25)):
            box(O,(.086,.086,.062),CITRUS,LIGHT,.011)
    # The small tide wheel and the weighted arm share their axle.
    p=add(AXLE,(0,.194,.112))
    with stage.section(2,p),place(p):
        for i in range(7):
            with place(B=roll(i*tau/7)):
                pts=[(.028+v*.094,.068+v*.364,0) for v in (0.,.37,.69,1.)]
                tube(pts,.028,GOLD,ALLOY,5)
                jewel((.106,.369,0),.083,.186,AQUA,5)
        race(O,.293,.026,.036,OPAL,LIT,24)


def drive(stage,edition):
    if edition=='prism':
        planets(stage)
    elif edition=='cinder':
        cog(stage,add(AXLE,(-.124,0,.152)),.422,20,1,SCARLET)
        cog(stage,add(AXLE,(.509,0,.152)),.211,10,2,GOLD)
    else:
        float_arm(stage)
