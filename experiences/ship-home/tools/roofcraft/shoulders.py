# SPDX-License-Identifier: GPL-3.0-or-later
"""The coast determines the knees at the four posts of the retained side walls."""
from framing import *

KNEES = ("estuary","terrace","basin")


def estuary(s):
    # Carvel-built curved heart with a ventilated crescent and bail.
    path = [(s*(2.43+1.167*cos(a)),2.754+.595*sin(a),0.)
            for a in (i*pi/24 for i in range(13))]
    bow(path,.133,.164,WHITE,LOCAL)
    for t in SIDES:
        pipework([madd(p,Z,t*.084) for p in path],.014,GOLD,ALLOY,4)
    for j in (2,5,8):
        x,y,_ = path[j]
        strip((s*3.63,y+.034,0),(x,y,0),.058,.071,TEAK)
    for t in SIDES:
        with place((s*3.34,3.118,t*.085),pitch(pi/2)):
            hoop(O,.114,.026,GOLD,ALLOY,12,5)
        peg((s*3.34,3.118,t*.088),.096,FOAM,LIT)


def terrace(s):
    # Mirrored timber corbels and a half lap with shipwright's pins.
    strip((3.593*s,2.747,0),(2.857*s,3.216,0),.148,.167,DARK)
    for i in range(3):
        y = 2.856+i*.149
        w = .678+i*.207
        board((s*(3.755-w*.5),y,0),(w,.168,.238),[OAK,WHITE,TEAK][i],
              LOCAL if i==1 else WOOD,.023)
        for t in SIDES:
            peg((s*(3.848-w),y,t*.121),.036,GOLD,ALLOY)
    for t in SIDES:
        beam((3.64*s,2.732,t*.14),(2.54*s,3.294,t*.14),.072,.075,BRASS,ALLOY,0)


def basin(s):
    # Ashlar stepped arch with little mineral windows.
    for i in range(4):
        a = i*.314
        x,y = s*(2.554+1.051*cos(a)),2.786+.512*sin(a)
        with place((x,y,0),roll(a*s)):
            board(O,(.203,.319,.212),STEEL if i%2 else SLATE,POT,.026)
            for t in SIDES:
                with place((0,0,t*.111),roll(pi*.25)):
                    board(O,(.134,.134,.032),GOLD,ALLOY,.008)
                    board((0,0,t*.018),(.091,.091,.02),AQUA,LIT,0)


def build(style):
    for z in (-1.106,2.197):
        with place((0,0,z)):
            for s in SIDES:
                {"estuary":estuary,"terrace":terrace,"basin":basin}[style](s)
