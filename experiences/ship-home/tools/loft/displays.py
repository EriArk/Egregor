# SPDX-License-Identifier: GPL-3.0-or-later
"""Press tools, consignments and optical models fitted into the aft niches."""
from casting import *

EXPORTS = ("orchard","gardens","freight","parcels","timetable","watch")
WORKS = {"prism":("transit","heliograph","harmonic","duplex"),
         "cinder":("slip","blower","derricks","return_line"),
         "sounding":("dewar","nautilus","manifold","collector")}


def frond(a, b, w, col):
    m = meshes[LEAF]
    last = []
    side = norm(cross(sub(b,a),Z))
    for u,f in ((0,.01),(.38,.84),(.65,.91),(1,.04)):
        center = add(mix(a,b,u),(0,.121*sin(u*pi),.053*sin(u*pi)))
        row = []
        for j in (-1,0,1):
            p = add(madd(center,side,j*w*f),(0,0,-abs(j)*f*w*.35))
            row.append(m.vertex(p,norm(madd(Z,side,j*.53)),
                                shade(col,.79+.26*u+.23*(j==0)),u,j*.5+.5))
        if last:
            m.connect(last,row)
        last = row


def nursery(shrub):
    for s in (-1,0,1):
        h = .333 if s or not shrub else .551
        with place((s*.72,0,.178)):
            turn(O,[(0,.162),(.043,.191),(.076,.144),(h-.04,.216),
                    (h,.23)],PEARL if s else COPPER,PAINT,10,sc=(1.,.74))
            spun((0,h-.065,0),.219,.059,BRASS,n=10)
            if shrub:
                branch = [(.0,h,0),(-.11,h+.291,.01),(.046,h+.755,0)]
                tube(branch,.041,HONEY,WOOD,6)
                for k in range(11):
                    a = k*tau/11+.241*s
                    b = (.309*cos(a),h+.756+.291*sin(a),.08*sin(a*3))
                    frond(branch[-1],b,.094,WHITE)
                    if k%2:
                        globe(add(b,(0,-.043,.063)),.052,RED,PAINT)
            else:
                for k in range(11):
                    a = tau*k/11+.36*s
                    b = (.294*cos(a),h+.527+.46*sin(a),.11*sin(a*3))
                    frond((0,h,0),b,.086,WHITE if k%2 else PEARL)
                for j in range(4):
                    x = (j-1.5)*.109
                    p = (x,h+1.13-.175*(j%2),.062)
                    rod((0,h,.038),p,.011,JADE,LEAF,5)
                    globe(p,.077,SUN if j%2 else RED,OPAL)


def shipment(small):
    for i in range(3 if small else 2):
        for j in range(4 if small else 3):
            w = .508 if small else .712
            x = (j-(1.5 if small else 1.))*w*1.033
            h = .407 if small else .569
            with place((x,h*(i+.5),.17)):
                box(O,(w,h-.009,.315),[HONEY,SILVER,CEDAR][(i+j)%3],
                    CLOTH if small else WOOD,.029)
                for s in SIDES:
                    slab((s*w*.293,0,0),(.051,h,.347),ROPE if small else GUN,CLOTH)
                if small:
                    slab((0,0,.169),(w,.037,.022),PEARL,CLOTH)
                    disk((.149,.021,.187),.071,.028,RED,PAINT,8)
                    ray((.149,.021,.216),.046,GOLD)
                else:
                    box((0,.09,.156),(.296,.12,.049),INK,METAL)
                    rod((-.086,.09,.188),(.086,.09,.188),.021)
                    rivets([-.314,.314],-.218,.154)
    rod((-1.121,1.414,.308),(1.121,1.414,.308),.027)
    for i in range(5):
        with place(((i-2)*.329,1.479,.308),roll((i-2)*.086)):
            slab(O,(.096,.183,.024),WHITE,FLAG)
            ray((0,0,.013),.041,BRASS)


def regulator(small):
    for j in ((-1,0,1) if small else (0,)):
        r = .345 if small else .716
        with place((j*.754,1.174 if small else .963,.172)):
            disk((0,0,-.124),r,.167,INK,METAL,24)
            rim((0,0,.067),r*.937,.041,BRASS,n=24)
            disk((0,0,.081),r*.84,.012,PEARL,OPAL,32)
            repeat_arc((0,0,.097),24,r*.711,(.021,r*.132,.015),TAR,WOOD)
            with place((0,0,.115),roll(j*2.+.29)):
                slab((0,r*.321,0),(.038,.94*r,.018),RED)
                slab((-.218*r,0,.029),(.639*r,.038,.021),GUN)
            disk((0,0,.148),r*.103,.033,BRASS,n=8)
            if small:
                rod((0,-1.166,.021),(0,-.232,.021),.031)
                disk((0,-.72,.057),.17,.039,GOLD)
                ray((0,-.72,.099),.126,RED)
    if not small:
        for k in SIDES:
            rod((k*.962,0,.109),(k*.962,1.691,.109),.058)
            spun((k*.962,.628,.109),.111,.57,WHITE,HOUSE,n=12)


def export(kind):
    with place((2.933,.883,6.722),yaw(pi)):
        if kind in EXPORTS[:2]:
            nursery(kind=="orchard")
        elif kind in EXPORTS[2:4]:
            shipment(kind=="parcels")
        else:
            regulator(kind=="timetable")


def optic(i):
    # Splitter, heliograph, tuned pipes and twin yokes.
    if i==2:
        for j in range(11):
            h = 1.25+.316*sin(j*1.07)
            x = (j-5)*.181
            rod((x,0,.13),(x,h,.13),.071,SILVER,n=8)
            spun((x,h-.13,.13),.086,.073,BRASS,n=8)
            globe((x,h,.13),.062,SUN,OPAL)
        return
    for j in ((-1,0,1) if i==0 else ((0,) if i==1 else (-1,1))):
        r = (.33,.728,0,.492)[i]
        x = j*(.727 if not i else .584)
        y = 1.14-j*j*.179
        rod((x,0,.155),(x,y,.155),.046)
        with place((x,y,.18)):
            rim(O,r,.035,n=24)
            if i==1:
                repeat_arc(O,16,.842,(.072,.159,.042),PEARL,METAL)
            for j in range(8):
                with place(O,roll(j*pi/4)):
                    slab((0,r*.506,0),(.046,r,.061),SILVER,METAL)
            ray((0,0,.045),r*.912,"f0f1f4",HOUSE,8)
            globe((0,0,.119),.118,MINT,OPAL)


def foundry(i):
    if i in (0,2):
        for s in SIDES:
            x = s*.837
            y = 1.37 if i==2 else .89
            box((x,y*.5,.14),(.186,y,.212),RED,METAL)
            bar((x,y,.135),(s*.20,y+.293,.16),.119,.11,COPPER)
            bar((x,.465,.131),(s*.248,y+.283,.16),.069,.061,BRASS)
            rod((s*.20,y+.293,.147),(s*.20,y-.195,.147),.021,SOOT)
            disk((s*.20,y-.195,.127),.074,.06,BRASS)
            disk((x,y,.201),.114,.06,GUN)
            rim((x,y,.262),.088,.019,GOLD,n=12)
        turn((0,.085,.15),[(0,.241),(.108,.317),(.298,.485),
                             (.452,.511)],PEARL,HOUSE,8,sc=(1.35,.303))
        if i==0:
            slab((0,.617,.14),(.681,.092,.213),INK)
    else:
        for j in (-1,0,1):
            x = j*.721
            y = .897 + .382*abs(j)
            rod((x,0,.14),(x,y,.14),.079,COPPER)
            with place((x,y,.147)):
                disk(O,.389,.041,GUN,METAL,16)
                rim((0,0,.078),.348,.034,n=20)
                repeat_arc((0,0,.057),12,.383,(.087,.109,.073),BRASS,METAL)
                if i==1:
                    for k in range(6):
                        with place((0,0,.099),roll(k*pi/3)):
                            with place((.021,.176,0),roll(.366)):
                                slab(O,(.082,.246,.046),GOLD,METAL)
                else:
                    disk((0,0,.089),.275,.036,RED,PAINT)
                    rim((0,0,.135),.234,.026,INK,n=16)
                    ray((0,0,.155),.189,GOLD)
                disk((0,0,.126),.074,.065,INK,METAL,6)


def water(i):
    if i==1:
        pts = []
        for j in range(53):
            a = j*tau/24
            r = .126+j*.0145
            pts.append((r*cos(a),.91+r*sin(a),.166))
        tube(pts,.106,JADE,PAINT,8)
        for p in pts[::4]:
            globe(p,.124,BRASS,METAL)
        globe((0,.912,.147),.161,MINT,OPAL)
        return
    for j in range(-2,3):
        x,h = j*.427,1.18+.272*cos(2.*j)
        if i==0:
            turn((x,0,.155),[(0,.102),(.16,.163),(h,.163),(h+.082,.07)],
                 "afdcd9",OPAL,12)
        elif i==2:
            tube([(x,0,.155),(x,.34,.155),(x+.188,.72,.155),
                  (x+.188,1.64,.155)],.069,JADE,METAL,8)
        else:
            rod((x,0,.161),(x,h,.161),.028)
            turn((x,h-.048,.164),[(-.166,.009),(.006,.19),(.189,.20)],
                 SILVER,METAL,10,sc=(1.,.84))
            globe((x,h+.108,.164),.083,"aafffd",OPAL)
        for y in (.048,.225):
            spun((x,y,.155),.163,.11,BRASS,n=10)
    if i==2:
        for y in (.466,1.32):
            rod((-1.062,y,.221),(1.162,y,.221),.071)


def trade(family, i):
    with place((-2.933,.883,6.72),yaw(pi)):
        (optic if family=="prism" else foundry if family=="cinder" else water)(i)


def bunting():
    # A string of launch pennants on the lifting beam, once regular service
    # is established. Never drape them across the window.
    path = [(x*.395,3.72+.006*x*x,6.185) for x in range(-10,11)]
    tube(path,.018,BRASS,METAL,5)
    for i,p in enumerate(path):
        with place(p,roll(pi/4)):
            slab((-.092,-.092,0),(.16,.16,.026),WHITE,LEAF if i%2 else FLAG)
        if i%2:
            rod(p,add(p,(0,-.328,0)),.015,n=5)
            globe(add(p,(0,-.305,0)),.054,SUN)
