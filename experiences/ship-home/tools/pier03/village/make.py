# SPDX-License-Identifier: GPL-3.0-or-later
"""Orchard conservatories, seed exchange, cottages and two flight circles.
Run python3 -B make.py <empty baking project>. No external Python modules.
The slipway and garden share the bevels, grain UVs and turned profiles.
"""
import json
import pathlib
import sys
from math import cos, sin, pi, tau, ceil, sqrt

ROOT = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT.parent / "wharf"))
import forge as f
from forge import (WOOD, ALLOY, ENAMEL, CANVAS, LIGHT, LEAF, CORD, PLAIN, POT,
                   box, beam, turn, ell, tube, cyl, place, yaw, roll, pitch, shade, rr, choose)

TEAK, DARK, RED, BRASS = "aa6038", "53362a", "94462f", "d79550"
INK, WHITE, CREAM, TRIM = "193c3b", "fff1cf", "ead2a1", "268478"
GLASS, SHADE, TILE = "60989a", "273c3c", "d0663d"


def arc(p, r, h, a=0, b=pi, n=16):
    return [(p[0] + r*cos(a+(b-a)*j/n), p[1]+h*sin(a+(b-a)*j/n), p[2]) for j in range(n+1)]


def plank(p, d, c, m=WOOD, r=.004):
    box(p, d, c, m, r=r)


def shaft(p, h=.48, r=.05):
    turn(p, [(0,r*1.45),(.11*h,r*1.46),(.15*h,r),(.79*h,r),(.87*h,1.35*r),
             (.92*h,r*.67),(h,r*.69)], DARK, WOOD, 8)


def lantern(p):
    with place(p):
        turn(f.O, [(-.18,.044),(-.13,.075),(-.125,.083),(-.10,.085),(.105,.088),
                  (.128,.116),(.135,.121),(.21,.038),(.26,.019)], BRASS, ALLOY, 8)
        turn(f.O, [(-.096,.095),(.086,.103),(.111,.098)], "ffd380", LIGHT, 8)
        for j in range(4):
            with place(B=yaw(pi*.25+j*pi*.5)):
                cyl((.091,-.108,0),(.10,.107,0),.006,INK,ALLOY,5)
        tube([(0,.24,0),(0,.33,0),(0,.391,-.06),(0,.397,-.257)],.018,DARK,ALLOY,7)


def frond(k, col, m=LEAF):
    # A folded leaf, drawn from the root to its point.
    mesh=f.meshes[m]
    vx=mesh.vertex
    t=k*.24
    spine=vx((0,0,0),(0,0,1),shade(col,.46),0,0)
    mid=vx((0,k*.55,t*.42),(0,0,1),col,.5,.48)
    tip=vx((0,k,t*.39),(0,0,1),shade(col,1.12),0,1.)
    for i in [-1,1]:
        wing=vx((i*t,k*.5,0),(i*.6,0,.8),shade(col,.94),i,.5)
        mesh.tri(spine,mid,wing)
        mesh.tri(mid,tip,wing)


def crest(p, h=.17):
    with place(p):
        cyl((0,0,0),(0,h*1.7,0),h*.059,BRASS,ALLOY,6)
        for k in range(2):
            for s in [-1,1]:
                with place((0,h*(.15+k*.55),0),roll(s*1.03)):
                    frond(h*(1-.157*k), "ffcd70", ALLOY)
        with place((0,h*1.21,0)):
            frond(h*.91, "ffda7d", ALLOY)


def wreath(p, w, flowers=True):
    with place(p):
        box((0,-.062,0),(w,.18,.244),RED,POT,.012)
        for x in [-1,1]:
            box((x*(w*.5-.08),-.058,.001),(.026,.163,.263),BRASS,ALLOY,.005)
        plank((0,.02,0),(w+.055,.052,.28),TILE,POT)
        plank((0,.046,0),(w-.022,.014,.21),"3d2d23",PLAIN)
        colour=choose(["ffbd32","ef8879","f1ddab","f27456","c4a3f5"])
        for j in range(ceil(w*21)):
            with place((rr(-.45,.45)*w,.05,rr(-.082,.08)),yaw(rr(-1.,1.))):
                for s in [-1,1]:
                    with place(B=roll(rr(.15,1.46)*s)):
                        frond(rr(.094,.25),choose(["75a94b","549044","3e703c","a3b838"]))
                if flowers and j%2==0:
                    q=rr(.107,.197)
                    cyl(f.O,(0,q,0),.005,"709443",LEAF,4)
                    for i in range(5):
                        a=tau*i/5
                        ell((cos(a)*.021,q+sin(a)*.021,.013),(.019,.022,.018),
                            shade(colour,rr(.91,1.08)),LEAF,5,3)
                    ell((0,q,.03),(.014,.014,.009),"ffcc46",LEAF,6,3)


def window(p, size, paint=TRIM, shutters=True, planter=True):
    w,h=size
    with place(p):
        box(f.O,(w+.089,h+.071,.067),DARK,WOOD,.015)
        box((0,0,.042),(w,h,.025),choose([GLASS,"417c80","5c8588"]),CORD,.006)
        for s in (-1,1):
            plank((s*.5*w,0,.076),(.062,h+.1,.062),paint,ENAMEL)
            plank((0,s*h*.5,.076),(w+.081,.071,.09),paint,ENAMEL)
            if shutters:
                with place((s*(w*.65+.043),0,.083),yaw(-s*.095)):
                    plank(f.O,(w*.267,h+.08,.039),INK,ENAMEL)
                    for k in range(6):
                        with place((0,h*((k+.5)/6-.5),.025),pitch(-.2)):
                            plank(f.O,(w*.24,h*.154,.031),paint,ENAMEL)
                    for k in [-1,1]:
                        plank((0,h*.36*k,.051),(w*.25,.021,.019),BRASS,ALLOY)
        plank((0,0,.083),(.032,h,.031),CREAM)
        plank((0,h*.11,.083),(w,.034,.038),WHITE)
        plank((0,-.5*h-.057,.092),(w+.197,.07,.195),TEAK)
        if planter:
            wreath((0,-.5*h-.146,.155),w+.17)


def portal(x, z, paint, gate=False):
    with place((x,.156,z)):
        box((0,.624,.012),(.728,1.248,.054),DARK,WOOD,.014)
        for j in range(7):
            plank(((j-3)*.091,.612,.056),(.088,1.213,.058),shade(paint,rr(.87,1.06)),ENAMEL)
        for s in (-1,1):
            plank((s*.361,.601,.091),(.082,1.267,.091),TEAK)
            plank((s*.362,.107,.1),(.109,.19,.104),DARK,ENAMEL)
            plank((s*.36,1.18,.099),(.104,.045,.11),BRASS,ALLOY)
        for y in [.084,.563,1.179]:
            plank((0,y,.092),(.644,.063,.045),paint,ENAMEL)
        if not gate:
            with place((0,1.217,.024)):
                for j in range(-9,10):
                    h=sqrt(max(.001,1-(j*.103)**2))*.222
                    plank((j*.0345,h*.5,.036),(.037,h,.051),paint,ENAMEL,0)
                tube(arc((0,0,.077),.359,.249),.041,TEAK,WOOD,8)
                tube(arc((0,0,.118),.348,.252),.007,BRASS,ALLOY,6)
        plank((0,.889,.092),(.445,.348,.038),INK,ENAMEL)
        for s in [-1,1]:
            plank((.104*s,.89,.115),(.188,.287,.013),GLASS,CORD,0)
            plank((0,.893+s*.176,.116),(.48,.023,.042),BRASS,ALLOY)
        plank((0,.891,.141),(.42,.012,.014),CREAM)
        plank((.217,.485,.096),(.072,.171,.022),BRASS,ALLOY)
        ell((.216,.526,.136),(.034,.033,.037),"fcc575",ALLOY,9,4)
        crest((0,.126,.106),.159)


def curved_band(p,h,r,span,z,depth,tint,material,n,rev=0):
    m=f.meshes[material]
    line=[]
    for i in range(n+1):
        a=pi*i/n
        x=r*cos(a)
        y=h+span*sin(a)
        normal=f.norm((span*cos(a),r*sin(a),0))
        row=[]
        for j in (0,1):
            row.append(m.vertex((x,y,z+depth*j),normal,
                       shade(tint,.67+.33*sin(a)**.24),x*.51+.7,(z+depth*j)*.48))
        if line:m.connect(line,row)
        line=row
    if rev:
        wall=f.meshes[rev]
        for side in [-1,1]:
            plane=z+depth*(side+1)/2
            origin=wall.vertex((0,h-.03,plane),(0,0,side),tint,.5,0)
            ring=[wall.vertex(pt,(0,0,side),tint,pt[0],pt[1]*.42)
                  for pt in arc((0,h,plane),r,span,n=n)]
            for a,b in zip(ring,ring[1:]):wall.tri(origin,a,b)
def hothouse(w,d,h,paint,display,style):
    # Leaded panes, removable potting trays, arched frames with a roof vent.
    a,z=w*.5,d*.5
    span=.66+.09*style
    box((0,1.14,0),(w,1.49,d),"608990",CORD,.018)
    box((0,.221,0),(w+.039,.444,d+.039),INK,ENAMEL,.016)
    for y in [.126,.414,1.761,h-.029]:
        box((0,y,0),(w+.108,.067,d+.1),paint if y<1.74 else TEAK,ENAMEL,.008)
    curved_band(f.O,h,a,span,-z,d,"8ec1bb",CORD,24,rev=CORD)
    count=5 if w>3.2 else 4
    for i in range(count+1):
        b=-z+d*i/count
        tube(arc((0,h,b),a+.02,span+.018,n=18),.045 if i in (0,count) else .028,
             paint,ENAMEL,6)
        for s in (-1,1):
            plank(((a+.011)*s,1.096,b),(.091,1.29,.056),paint,ENAMEL)
            if i<count:
                plank((s*(a+.012),1.129,b+d/(2*count)),(.017,1.294,.011),CREAM)
    for i in range(1,10):
        x,y=(a+.018)*cos(pi*i/10),(span+.016)*sin(pi*i/10)+h
        cyl((x,y,-z-.051),(x,y,z+.051),.027 if i==5 else .018,
            BRASS if i%2 else paint,ALLOY if i%2 else ENAMEL,6)
        for s in (-1,1):
            if i==5 or i%2==1 and s>0:continue
            cyl((0,h,(z+.01)*s),(x,y,(z+.01)*s),.013,paint,ENAMEL,6)
    for s in (-1,1):
        plank((0,.956,(z+.009)*s),(w,.032,.046),CREAM)
        plank(((a+.01)*s,1.15,0),(.047,.035,d),CREAM)
        for i in range(1,6):
            plank(((i-3)*w/6,1.136,(z+.013)*s),(.039,1.293,.036),paint,ENAMEL)
        with place((s*a,0,0),yaw(pi*.5*s)):
            plank((0,.485,.072),(d*.87,.12,.256),TEAK)
            for j in range(4):
                t=(j-1.5)*d*.201
                colour=choose(["e3724d","a0482b","e99552","f2dcba"])
                turn((t,.55,.111),[(0,.076),(.166,.094),(.17,.105),(.2,.103)],colour,POT,10)
                for q in range(8):
                    with place((t,.734,.104),roll(rr(-1.25,1.21))):
                        frond(rr(.092,.283),choose(["448253","6c9829","90aa32"]))
    plank((0,h+span+.029,0),(.124,.102,d+.198),DARK,WOOD)
    for s in (-1,1):
        for k in (0,1):
            plank(((a+.039)*s,h-.025+k*.056,0),(.087,.031,d+.154),[INK,BRASS][k],ENAMEL)
        turn((0,h+span+.065,z*s),[(0,.055),(.057,.066),(.089,.043),(.169,.003)],BRASS,ALLOY,10)
    # Air circulation, painted intake flashing and a finial over the front door.
    for s in [-1,1]:
        with place((s*.45,h+span-.041,0),roll(-s*.15)):
            box(f.O,(.36,.101,d*.54),INK,ENAMEL,.018)
            for k in range(7):
                with place((0,.085,d*(k-3)*.072),pitch(-.32)):
                    plank(f.O,(.333,.036,d*.071),shade(paint,1.16),ENAMEL)
    if display:
        sign(0,1.71,z+.21,2.10,.13)
        for s in [-1,1]:
            turn((s*(a-.304),0.,z+.17),[(.025,.144),(.22,.14),(.237,.126),(.57,.126),
                 (.64,.083),(.69,.044),(.75,.045)],"944828",POT,12)
            for y in [.13,.47,.66]:
                cyl((s*(a-.304),y,z+.17),(s*(a-.304),y+.027,z+.17),.144 if y<.64 else .081,BRASS,ALLOY)
    else:
        with place((0,h+.023,z+.058)):
            crest((0,0,.036),.192)
    wreath((w*.205,.58,z+.181),w*.326)
    portal(-.22*w,z,paint,display)
    lantern((w*.041,1.189 if display else 1.348,z+.288))


def shingled(w,d,h,bend,cap,colour):
    # Paired roof slopes rise towards a ridge, curving outwards at the eaves.
    # Courses overlap in height to catch the light. Each tile has its own hue.
    width=w*.5+.257
    length=d+.447
    def pt(t,side,rise=0.):
        return (side*width*t,h+cap*(1-t)-bend*sin(pi*t)+rise)
    for s in (-1,1):
        wall=f.meshes[PLAIN]
        normal=(0,0,s)
        fan=wall.vertex((0,h-.085,s*d*.5),normal,CREAM,0,0)
        last=None
        for i in range(27):
            t=(i-13.)/13*w/(width*2.)
            x,y=pt(abs(t), -1 if t<0 else 1,.023)
            b=wall.vertex((x,y,s*d*.5),normal,CREAM,x*.5,y)
            if last is not None:wall.tri(fan,last,b)
            last=b
        for x in [-1,1]:
            path=[(*pt(i/12,x,.012),s*(length*.5+.018)) for i in range(13)]
            tube(path,.081,DARK,WOOD,7)
            tube([(u,v+.04,z+s*.066) for u,v,z in path],.021,BRASS,ALLOY,6)
            beam((0,h+cap-.132,s*(d*.5+.026)),(x*(w*.39),h-.08,s*(d*.5+.026)),.057,.055,"835035",WOOD,.005)
        plank((0,h+cap*.369,s*(d*.5+.038)),(.093,cap*.841,.065),DARK)
    for s in (-1,1):
        m=f.meshes[ENAMEL]
        for i in range(9):
            left=i/9.
            right=min(1.,(i+1.11)/9.)
            x0,y0=pt(left,s,.081)
            x1,y1=pt(right,s,.131)
            dist=sqrt((x1-x0)**2+(y1-y0)**2)
            norm=f.norm((s*(y0-y1),abs(x1-x0),0))
            start=-length*.5
            repeat=ceil(length/.273)
            pitch_z=length/repeat
            for j in range(repeat+1):
                z0=max(start,start+(j-.5*(i%2))*pitch_z)
                z1=min(-start,start+(j+1-.5*(i%2))*pitch_z)
                if z1-z0<.03:continue
                c=shade(colour,rr(.87,1.067))
                front,back=[],[]
                for k in range(5):
                    z=z0+(z1-z0)*k/4
                    curve=.021*sin(pi*k/4)
                    n=f.norm(f.add(norm,(0,0,-.21*cos(k*pi/4))))
                    front.append(m.vertex((x0,y0+curve,z),n,shade(c,.65),z*.43,0.))
                    back.append(m.vertex((x1,y1+curve,z),n,c,z*.43,dist))
                m.connect(front,back)
                hem=[m.vertex((x1,y1-.052,z),(s,0,0),shade(c,.45),z,dist) for z in
                     [z0+(z1-z0)*k/4 for k in range(5)]]
                m.connect(back,hem)
            path=[(*pt(t,s,.051),z) for t,z in [(left,start),(right,start),(right,-start),(left,-start)]]
            plank(((x1+x0)*.5,.5*(y0+y1)-.121,0),(abs(x1-x0)+.07,abs(y0-y1)+.092,length-.046),DARK,WOOD,0.)
        plank((s*width,h+.025,0),(.103,.139,length+.043),DARK)
        plank((s*(width+.027),h-.052,0),(.104,.039,length+.046),BRASS,ALLOY)
        for j in range(4):
            beam((s*w*.5,h-.218,d*(j/3-.5)),(s*(width-.012),h-.048,d*(j/3-.5)),.057,.056,TEAK,WOOD,.004)
    cyl((0,h+cap+.091,-length*.51),(0,h+cap+.091,length*.51),.11,shade(colour,.79),ENAMEL,12)
    for s in [-1,1]:
        a=(0,h+cap+.09,s*length*.50)
        cyl(a,(0,a[1],a[2]+.066*s),.122,BRASS,ALLOY)
        crest((0,h+.028,s*(d*.5+.077)),.246)


def sign(x,y,z,width,dep):
    with place((x,y,z)):
        f.rounded(f.O,(width,.30,dep),INK,ENAMEL,.063,.01)
        for s in (-1,1):
            plank((0,s*.153,.00),(width+.033,.028,dep+.032),BRASS,ALLOY)
            for j in [-1,1]:
                ell((s*(width*.5-.05),j*.084,dep*.511),(.012,.012,.009),"f6bd72",ALLOY,7,4)


def cottage(w,d,h,paint,exchange,variant):
    a,z=w*.5,d*.5
    plaster=["fae4b9","f2c18a","f7deae"][variant%3]
    box((0,h*.5,0),(w,h,d),plaster,PLAIN,.027)
    for y,b in [(.12,.118),(.31,.053),(h-.16,.098),(h-.041,.039)]:
        plank((0,y,0),(w+.098,b,d+.1),TEAK if y>.2 else DARK)
    for side in [-1,1]:
        for s in [-1,1]:
            plank((a*side,h*.5,z*s),(.131,h+.04,.129),DARK)
            for y in [.193,1.373,h-.114]:
                plank((a*side,y,z*s),(.146,.055,.149),BRASS if y==1.373 else paint,ENAMEL)
        with place((side*a,0,0),yaw(side*pi*.5)):
            window((0,.951,0),(d*.46,.633),paint,True)
            for k in [-1,1]:
                plank((k*d*.379,.239,.042),(d*.181,.251,.081),DARK)
        with place((0,0,-z),yaw(pi)):
            window((side*w*.224,1.,0),(w*.271,.681),paint,False,side<0)
    portal(-w*.22,z,paint,exchange)
    shingled(w,d,h+.024,.171,.99 if exchange else .897,TRIM if exchange else ["c95434","973d2d"][variant%2])
    turn((w*.31,h+.21,-d*.223),[(0,.18),(.033,.187),(.188,.158),(.914,.117),
         (.951,.17),(1.016,.167),(1.032,.116),(1.196,.12),(1.25,.033)],"904932",POT,10)
    for k in range(3):
        point=(w*.31,h+.52+k*.26,-d*.223)
        cyl(point,f.add(point,(0,.047,0)),.166-k*.009,BRASS,ALLOY,10)
    if not exchange:
        window((w*.206,.96,z),(.82,.648),paint,True)
        lantern((w*-.037,1.231,z+.31))
        return
    # The cashier's wood counter, seed sacks, glass jars and striped scalloped awning.
    x=w*.21
    window((x,1.055,z),(1.04,.669),paint,False,False)
    plank((x,.355,z+.19),(1.164,.649,.38),paint,ENAMEL,.031)
    box((x,.687,z+.246),(1.273,.115,.52),TEAK,WOOD,.023)
    for j in [-1,1]:
        plank((x+j*.523,.39,z+.39),(.055,.577,.041),BRASS,ALLOY)
    crest((x,.189,z+.394),.186)
    for j in range(5):
        with place((x-.408+j*.202,.746,z+.273)):
            turn(f.O,[(0,.055),(.05,.076),(.156,.069),(.18,.06)],choose(["e3b85b","db6449","94aa59"]),POT,10)
            cyl((0,.158,0),(0,.195,0),.068,BRASS,ALLOY,10)
            cyl((0,.044,0),(0,.12,0),.078,WHITE,POT,10)
    for j in range(11):
        u=w*.9/11.
        with place(((j-5)*u,h+.012,z+.434),pitch(.242)):
            plank(f.O,(u+.002,.047,.91),paint if j%2==0 else WHITE,CANVAS)
        ell(((j-5)*u,1.496,z+.763),(u*.497,.078,.043),WHITE if j%2 else paint,CANVAS,9,4)
    for j in [-1,1]:
        beam((w*.404*j,1.24,z+.039),(w*.404*j,1.65,z+.698),.058,.054,DARK,WOOD,.008)
        plank((w*.405*j,1.56,z+.412),(.063,.071,.784),DARK)
    sign(0,1.65,z+.82,w*.87,.10)
    lantern((-.053,1.277,z+.313))
def ring_sector(r1,r2,a,b,y,c,m,steps=12,cy=-.005):
    mesh=f.meshes[m]
    line=[]
    for j in range(steps+1):
        q=a+(b-a)*j/steps
        row=[]
        for k,(r,h) in enumerate([(r1,cy),(r1,y),(r2,y),(r2,cy)]):
            n=(0.,1.,0.) if k in [1,2] else (cos(q),0.,sin(q))
            row.append(mesh.vertex((cos(q)*r,h,sin(q)*r),n,shade(c,.6 if k in [0,3] else 1.),
                                   r*.48,(q-a)*r*.49))
        if line:mesh.connect(line,row)
        line=row


def apron():
    # The centre lift and the outer scale are kept flush with the 9 m collider.
    ink="204347"
    turn(f.O,[(-.53,8.49),(-.393,8.94),(-.35,8.996),(-.006,8.996),(0.,8.957)],"332e29",ENAMEL,112)
    for r,x,paint in [(8.89,.08,BRASS),(8.71,.042,TEAK),(7.62,.033,BRASS),
                     (7.34,.049,WHITE),(6.78,.038,BRASS),(5.24,.057,BRASS),
                     (2.35,.08,BRASS),(2.05,.048,WHITE),(.73,.027,BRASS)]:
        ring_sector(r,r+x,0,tau,.016,paint,ALLOY if paint==BRASS else ENAMEL,128)
    for i in range(24):
        a=i*tau/24
        b=a+tau/24
        ring_sector(7.683,8.69,a+.002,b-.002,.014,shade(ink,rr(.88,1.16)),ENAMEL,8)
        ring_sector(7.405,7.597,a+.001,b-.025,.016,WHITE if i%3 else "f1a638",ENAMEL,6)
        for k in range(2):
            ring_sector(2.47,5.181,a+.002+(b-a)*k*.5,a-.002+(b-a)*(k+1)*.5,.012,
                        shade("63594b",rr(.85,1.08)),ENAMEL,4)
        ring_sector(1.231,1.987,a+.003,b-.003,.015,"385355",ENAMEL,6)
        ring_sector(5.333,5.612,a+.004,b-.004,.014,DARK,ENAMEL,6)
        for k in range(7):
            ring_sector(5.351,5.577,a+.011+k*.034,a+.021+k*.034,.018,"a17750",ALLOY,2)
        ring_sector(6.981,7.296,a+.001,b-.001,.013,shade("436363",rr(.9,1.08)),ENAMEL,6)
        for j in range(8):
            ring_sector(5.66,6.746,a+.002+(b-a)*j/8,a-.002+(b-a)*(j+1)/8,.012,
                        shade("976745",rr(.85,1.213)),WOOD,2)
        with place(B=yaw(-a-pi/24)):
            for r in (2.721,4.923,8.53):
                cyl((r,.012,0),(r,.023,0),.043,BRASS,ALLOY,8)
            if i%3==0:
                for s in (-1,1):
                    beam((7.81,.014,0),(8.24,.014,s*.357),.073,.024,"e8bb76",ENAMEL,.005)
            else:
                for k in [-1,0,1]:
                    plank((8.28,.019,.451*k),(.41,.022,.38),DARK,ENAMEL)
                    for q in [-1,0,1]:
                        plank((8.28,.034,.451*k+q*.102),(.303,.015,.047),
                              "ffc480" if k==0 and q==0 else "a67553",
                              LIGHT if k==0 and q==0 else ALLOY)
    turn((0,.008,0),[(0,1.116),(.013,1.07)],TRIM,ENAMEL,48)
    with place((0,.025,.671),pitch(-pi/2)):crest((0.,0.,0.),.67)


def meadow():
    for j in range(16):
        a=tau*j/16
        b=a+.22
        ring_sector(6.85,7.1,a,b,.056,"9b805e",PLAIN,7,-.32)
        ring_sector(6.91,7.04,a+.012,b-.012,.063,"e4be75",ALLOY,7)
        if j%2:
            with place(B=yaw(-a-.301)):
                plank((7.,-.042,0),(.229,.27,.365),INK,ENAMEL,.019)
                plank((7.,.106,0),(.161,.036,.28),"ffcf8c",LIGHT,.017)


def walkway():
    box(f.O,(1.579,.151,1.),"5a3731",WOOD,.011)
    for j in range(16):
        t=(j+.5)/16-.5
        plank((0,.086,t),(1.516,.036,.061),choose(["bc8053","b0764c","bd8054","c0895e","ae714a"]),WOOD,.0021)
        for s in [-1,1]:
            plank((.613*s,.104,t),(.026,.004,.0099),"70422e",ALLOY,.001)
    for s in (-1,1):
        plank((.781*s,.054,0),(.049,.099,.998),TEAK)
        plank((.785*s,.107,0),(.013,.007,.993),BRASS,ALLOY,.001)


def station(i, lot):
    w,d=lot["width"],lot["depth"]
    footing=lot["footing"]+.42
    box((0,-footing*.5,0),(w+.071,footing,d+.082),"5b4a34",PLAIN,.013)
    for j in range(max(2,ceil(footing/.172))):
        sign=-1 if j%2 else 1
        for k in (-1,1):
            with place((k*w*.511,-.125-.173*j,0),yaw(k*pi*.5)):
                for l in range(6):
                    plank((d*((l+.5+.059*sign)/6-.5),0,0),(d/6-.008,.166,.126),
                          choose(["a37050","976149","ac7453","82503b"]),POT,.011)
            for l in range(7):
                plank((w*((l+.5+.13*sign)/7-.5),-.125-.173*j,k*d*.51),(w/7-.008,.166,.107),
                      choose(["ab7452","8b573e","9a6041","a36846"]),POT,.012)
    plank((0,.019,0),(w+.247,.145,d+.228),TEAK,WOOD,.019)
    plank((0,.109,0),(w+.193,.043,d+.193),BRASS,ALLOY,.009)
    if lot["kind"]=="growhouse":
        hothouse(w,d,1.88,["24686c","489478","47888e"][i//2],i==1,i//2)
    else:
        depot=lot["kind"]=="depot"
        cottage(w,d,1.88 if depot else 1.68,TRIM if depot else ["557e73","946141"][i//3],depot,i//2)


if __name__=="__main__":
    target=pathlib.Path(sys.argv[1])
    target.mkdir(parents=True,exist_ok=True)
    lots=json.loads((ROOT.parents[2]/"data"/"island-settlements-v1.json").read_text())["orchard"]["plots"]
    for i,lot in enumerate(lots):
        with f.batch([f.Mesh() for _ in range(9)]):
            station(i,lot)
            f.save(target/("plot%d.bin"%i),[f.meshes])
    for key,fn in [("arrival",apron),("summit",meadow),("road",walkway)]:
        with f.batch([f.Mesh() for _ in range(9)]):
            fn()
            f.save(target/(key+".bin"),[f.meshes])
