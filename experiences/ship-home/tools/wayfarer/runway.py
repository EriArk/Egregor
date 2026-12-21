# SPDX-License-Identifier: GPL-3.0-or-later
"""Wayfarer. Cassette lift, rolling shutters, drawbar and ski locks."""
from joinery import *

BLACK, BLUE, WASH = '101b20', '21474b', '879b9d'
OCHRE, RUBBER, STRIPE = 'c47330', '202629', 'ffd99d'


def well():
    # The moving slide occupies x ±1.321 and z -1.475 … +1.468.
    # Keep the side frames outside even with the brass wear strip.
    box((0,-2.258,0),(2.87,.052,3.19),BLACK,ALLOY,.004)
    for s in [-1,1]:
        box((s*1.366,-1.189,0),(.043,2.133,3.14),BLUE,ENAMEL,.005)
        box((0,-1.195,s*1.549),(2.73,2.133,.038),BLACK,ALLOY,.004)
        for j in range(6):
            k=(j-2.5)*.441
            for x in [1.34,-1.34]:
                box((x,-1.185,k),(.019,2.11,.267),INK,ENAMEL,.003)
            box((k,-1.184,s*1.515),(.336,2.119,.052),INK,ENAMEL,.011)
            for v in [-.472,-1.33,-1.86]:
                box((k,v,s*1.483),(.29,.047,.009),SEAL,ALLOY,.002)
        for t in [-.97,.97]:
            for y in [-.257,-1.535]:
                box((t,y,s*1.48),(.238,.049,.005),WARM,LIGHT,.002)
            cyl((s*1.373,-2.191,t),(s*1.373,-.121,t),.046,EDGE,ALLOY,12)
            for i in range(8):
                y=-.24-.255*i
                box((s*1.332,y,t+.091),(.017,.044,.132),NICKEL,ALLOY,.004)
        # Along the bottom, two flanged rails lead into the loading channel.
        box((s*.84,-2.136,0),(.18,.18,3.),BLUE,ENAMEL,.01)
        box((s*.84,-2.045,0),(.202,.018,3.),NICKEL,ALLOY,.004)
        for j in range(-5,6):
            z=j*.235
            x=s*.84
            cyl((x-.094,-2.006,z),(x+.094,-2.006,z),.055,EDGE,ALLOY,10)
            cyl((x-.101,-2.006,z),(x+.101,-2.006,z),.031,SEAL,ALLOY,9)
        for j in range(-12,13):
            z=j*.107
            box((s*.32,-2.211,z),(.61,.038,.082),INK,ALLOY,.009)


def gate():
    # Drops entirely into the threshold. The visual thickness of a light
    # rail, with three sockets, leaves the station reader clear.
    for s in (-1,1):
        x=s*1.391
        for z in (-1.42,.095,1.496):
            cyl((x,-.055,z),(x,.81,z),.029,NICKEL,ALLOY,10)
            cyl((x,.028,z),(x,.372,z),.042,BLUE,ENAMEL,10)
            cyl((x,.335,z),(x,.386,z),.046,OCHRE,ALLOY,10)
            cyl((x,.737,z),(x,.779,z),.034,STRIPE,LIGHT,10)
        for y in (.542,.814):
            cyl((x,y,-1.46),(x,y,1.498),.024,EDGE if y>.8 else BLUE,ALLOY,10)
            for i in range(6):
                z=-1.37+.46*i
                cyl((x,y,z),(x,y,z+.279),.027,BLACK,ENAMEL,9)
    for y in (.542,.814):
        cyl((-1.391,y,1.496),(1.391,y,1.496),.022,EDGE,ALLOY,10)
        for s in [-1,1]:
            ell((s*1.391,y,1.496),(.036,.036,.036),NICKEL,ALLOY,10,5)
            for i in range(7):
                x=s*(.237+.16*i)
                cyl((x,y,1.496),(x+s*.079,y,1.496),.023,BLACK,ENAMEL,10)
    face((0,.811,1.5),(.488,.094,.066),BLACK,ENAMEL,.033,.008)
    for i in range(-4,5):
        with place((.048*i,.811,1.535),roll(-.41)):
            box(O,(.029,.054,.006),STRIPE,LIGHT,.002)


def trolley():
    # External, rail-mounted sled running on the pair of tracks at ±.39.
    # The hollow centre keeps the strip lights between the runners visible.
    for s in (-1,1):
        x=s*.39
        rounded((x,.081,0),(.21,.109,2.551),BLUE,ENAMEL,.066,.017,3)
        rounded((x,.136,0),(.176,.026,2.506),COPPER,ALLOY,.061,.009,3)
        for j in range(5):
            z=(j-2)*.422
            box((x,.074,z),(.295,.058,.206),BLACK,ALLOY,.012)
            cyl((x-.161,.059,z),(x+.161,.059,z),.044,NICKEL,ALLOY,12)
            for d in (-1,1):
                cyl((x+d*.147,.059,z),(x+d*.166,.059,z),.026,EDGE,ALLOY,10)
        for j in [-1,0,1]:
            z=j*.736
            rounded((s*.469,.173,z),(.967,.079,.264),INK,ALLOY,.061,.012,3)
            face((s*.843,.177,z+.129),(.155,.039,.027),WARM,LIGHT,.016,.005,2)
            cyl((s*.912,.218,z),(s*.912,.12,z),.021,NICKEL,ALLOY,10)
        for z in (-1.128,1.128):
            rounded((s*.315,.174,z),(.662,.086,.22),BLUE,ENAMEL,.057,.012,3)
            face((s*.325,.174,z+.113),(.52,.048,.017),EDGE,ALLOY,.014,.005,2)
            for k in range(-2,3):
                face((s*.325+k*.074,.174,z+.126),(.046,.021,.014),CYAN,LIGHT,.006,.003,2)
        rounded((s*.619,.212,0),(.106,.06,2.173),EDGE,ALLOY,.045,.009,3)
        rounded((s*.619,.235,0),(.067,.032,2.082),SEAL,ENAMEL,.032,.006,3)
        for j in (-1,1):
            z=.857*j
            rounded((s*.624,.243,z),(.083,.077,.208),IVORY,ALLOY,.024,.006,2)
            rounded((s*.624,.285,z),(.049,.009,.125),WARM,LIGHT,.009,.003,2)
        for z in (-.527,.21):
            x=s*.20
            rounded((x,.189,z),(.33,.117,.358),BLACK,ALLOY,.078,.017,3)
            for k in (-1,1):
                cyl((x+k*.074,.22,z),(x+k*.074,.421,z),.046,NICKEL,ALLOY,14)
                cyl((x+k*.074,.22,z),(x+k*.074,.318,z),.062,EDGE,ALLOY,14)
            with place((x,.419-.027*(z+.16),z),pitch(.027)):
                rounded(O,(.217,.07,.281),INK,ALLOY,.047,.012,3)
                rounded((0,.027,0),(.188,.028,.229),RUBBER,CORD,.037,.009,3)


def talon():
    # Rooted on the frame, folds outwards around the long axis.
    for z in (-.527,.21):
        cyl((0,0,z-.132),(0,0,z+.132),.059,INK,ALLOY,10)
        cyl((0,0,z-.147),(0,0,z+.147),.039,EDGE,ALLOY,10)
        for k in (-1,1):
            box((0,.121,z+k*.063),(.061,.26,.048),OCHRE,ALLOY,.011)
        with place((-.019,.261,z),roll(.239)):
            box(O,(.082,.117,.228),EDGE,ALLOY,.016)
            box((-.039,.013,0),(.025,.077,.181),RUBBER,CORD,.007)
            box((.046,.013,0),(.012,.036,.131),CYAN,LIGHT,.005)
    cyl((0,0,-.527),(0,0,.21),.033,NICKEL,ALLOY,10)


def plug():
    # Telescoping charge pickup, base at the fixed charging socket.
    for z,r,d,c in ((0,.076,.114,BLACK),(.062,.055,.251,NICKEL),(.271,.074,.115,TEAL),
                    (.376,.077,.024,EDGE),(.408,.054,.053,SEAL),(.391,.069,.015,CYAN)):
        cyl((0,0,z),(0,0,z+d),r,c,LIGHT if c==CYAN else ALLOY,16)
    for i in range(8):
        cyl((0,0,.113+i*.017),(0,0,.119+i*.017),.058,BLACK,CORD,14)
    for i in [-1,1]:
        cyl((.077*i,0,.284),(.077*i,0,.367),.016,EDGE,ALLOY,9)
