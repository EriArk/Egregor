# SPDX-License-Identifier: GPL-3.0-or-later
"""Cockleshell pump tug and fly-by lighter. The bow points along +X."""
from joinery import *


def strake(rows, dye, tag, n=10):
    # Keel stations along X. Elliptic sections shift the chine and roofline.
    m = k.meshes[tag]
    last = []
    for j, (x,y,h,w) in enumerate(rows):
        a=rows[max(j-1,0)]
        b=rows[min(j+1,len(rows)-1)]
        ring=[]
        for i in range(n+1):
            s,c=sin(i*tau/n),cos(i*tau/n)
            point=(x,y+h*c,w*s)
            v=(b[0]-a[0], b[1]-a[1]+(b[2]-a[2])*c,(b[3]-a[3])*s)
            normal=k.norm(k.cross((0,-h*s,w*c),v)) if h and w else (-1. if not j else 1.,0.,0.)
            color = k.shade(dye, .86+.14*c)
            ring.append(m.vertex(point,normal,color,x*.36,i/n))
        if last:
            m.connect(last,ring)
        last=ring


def motor(p, r, length, light=stream):
    with move(p,roll(-pi/2)):
        turn(O,[(-length*.58,r*1.15),(-length*.43,r*.94),(.12*length,r*1.06),
                (length*.43,r*.841),(.56*length,r*.123)],IVORY,enamel,10)
        for t in (-.52,-.33,.21):
            turn(O,[(length*t,r*1.16),(length*(t+.06),r*1.16)],BUCKLE,metal,10,False)
        turn((0,-length*.61,0),[(0,r*.96),(.046,r*1.06)],NAVY,enamel,12)
        turn((0,-length*.631,0),[(0,r*.65),(.06,r*.841)],WAVE,light,12)
        hoop((0,-length*.651,0),r*.421,r*.083,IVORY,glow,12,4)


def cabin(p, w, tint=WHITE):
    with move(p, tuple(k.scale(axis,w) for axis in (X,Y,Z))):
        strake([(-1.35,.0,.0,.0),(-.87,.11,.95,1.11),(.62,.0,.93,1.05),
                (1.272,-.09,.661,.866),(1.56,-.224,.0,.0)],tint,hull)
        # Wrapped blue glazing, pilot visor, three ribs and a roof lamp.
        strake([(-1.02,.456,.0,.0),(-.722,.491,.631,1.137),
                (.641,.413,.581,1.064),(1.477,.233,.341,.651),(1.532,.19,.01,.02)],"3896ac",window,12)
        paint((-.07,1.016,0),(1.9,.155,1.416),IVORY,enamel,.054)
        bar((.0,1.12,0),(1.33,.075,1.14),NAVY)
        for side in SIDES:
            beam((.77,1.045,side*.603),(1.433,.161,side*.686),.084,GILT,metal)
            beam((-.59,1.03,side*.704),(-.666,.043,side*1.115),.074,COPPER,metal)
            beam((.096,1.057,side*.771),(.134,.0,side*1.125),.057,IVORY)
            bar((-.02,-.221,side*1.072),(1.629,.104,.096),OIL,glow)
        bar((-.464,1.434,0),(.073,.666,.071),GILT,metal)
        torch((-.464,1.812,0),.563,WHITE,status)


def tug():
    # Heavy pearl bow and a broad leather belt below the rail.
    strake([(-4.45,0,.01,.01),(-3.77,-.07,.793,1.23),(-2.92,-.12,1.211,1.672),
            (1.772,-.155,1.091,1.817),(3.85,.089,.673,1.31),(4.739,.29,.012,.062)],WHITE,hull,12)
    strake([(-3.98,.01,.178,1.277),(-2.97,-.041,.282,1.746),
            (2.011,.0,.277,1.812),(4.,.112,.202,1.281),(4.702,.297,.019,.084)],IVORY,enamel,12)
    paint((.282,.662,0),(7.513,.261,2.91),NAVY,enamel,.105)
    bar((.284,.804,0),(7.31,.031,2.678),TEAK,wood)
    for side in SIDES:
        motor((-3.063,-.04,side*1.573),.71,3.59)
        # Fin and collar. Lanterns are at the extremities, never loose in midair.
        poly=[(-4.3,.491,side*1.64),(-4.714,2.082,side*1.992),
              (-3.71,1.618,side*1.85),(-2.46,.36,side*1.692)]
        k.panel(*poly,WHITE,trim,Z)
        beam(poly[0],poly[1],.106,GILT,metal)
        beam(poly[1],poly[2],.083,IVORY)
        torch(poly[1],.59)
        tube([(x,.075,z*side) for x,z in [(-2.68,1.756),(1.818,1.846),(3.74,1.428),(4.758,.071)]],
             .094,COPPER,metal,7)
        for j in range(4):
            x=-1.16+.737*j
            bar((x,-.397,side*1.67),(.437,.088,.076),WAVE,glow)
        for x in (1.211,2.341,3.578):
            beam((x,.731,1.351*side),(x,1.133,1.411*side),.043,IVORY)
        pipe((1.17,1.121,1.405*side),(3.682,1.121,1.405*side),.045)
        k.ell((3.699,.434,side*1.22),(.229,.14,.153),OIL,glow,8,4)
    cabin((-1.702,1.128,0),1.081)
    # Pump on board. Exposed intake through the starboard service hatch.
    paint((1.401,.952,0),(2.762,.267,2.22),COPPER,metal,.054)
    cap((1.442,1.793,-.865),.852,1.726,FOAM,enamel,16)
    for s in SIDES:
        cap((1.442,1.793,s*.854),.685,s*.103,TEAL,enamel,16)
        rim((1.442,1.793,s*.937),.736,.105,GILT,metal,16,5)
        wave((1.442,1.793,s*.993),.476)
    for x in (.129,2.679):
        pipe((x,1.06,.0),(x,2.552,.0),.209)
        tube([(x,2.534,.0),(x,2.76,.0),(x+.173,2.924,.0),
              (x+.436,2.924,.0)],.212,COPPER,metal,8)
        pipe((x-.192,.914,-1.06),(x-.192,.914,1.06),.071)
    pipe((.575,2.924,0),(2.684,2.924,0),.131)
    for s in SIDES:
        x=.945 if s<0 else 1.915
        tube([(x,1.122,-1.074),(x,2.211,-.864),(x,2.755,-.47),(x,2.796,.47),
              (x,2.211,.864),(x,1.122,1.074)],.047,RED,rope,5)


def cradle():
    # A fork dock actually carries the tug. Feet bolt to the corner
    # bumper under the west rail. The opposite end is in ship coordinates.
    origin=(-14.22,2.67,-12.82)
    angle=.241
    for i in SIDES:
        a=(-10.32,-.49,-9.2+.71*i)
        b=k.add(origin,k.xv(yaw(angle),(.45+.92*i,-1.546,0)))
        beam(a,b,.392,TEAL)
        beam((a[0],-2.32,a[2]),b,.26,COPPER,metal)
        beam((a[0],-2.36,a[2]),a,.284,IRON)
        beam((a[0],-.184,a[2]),k.add(b,(0,.29,.0)),.083,OIL,glow)
        with move(b,yaw(angle)):
            bar(O,(1.178,.44,2.86),NAVY)
            bar((0,.208,0),(1.073,.16,2.148),GILT,metal)
            for z in SIDES:
                beam((0,.0,z),(0,.59,z*1.636),.25,IVORY)
    # A fixed service spine to the release jack. Above this point the
    # saddle and its plunger move as one. No part enters the transit deck.
    with move((-4.08,.0,-23.49)):
        for i in SIDES:
            beam((i*.91,-.52,12.76),(i*.91,-1.29,.0),.395,TEAL)
            beam((i*.91,-1.831,12.76),(i*.91,-1.38,.0),.153,IVORY)
            for j in range(4):
                z=.36+j*3.17
                beam((i*.91,-1.582,z),(i*.91,-.99+.142*j,z+2.92),.14,COPPER,metal)
            beam((i*.91,-2.05,12.76),(i*.91,-.438,12.76),.295,IRON)
        paint((0,-1.421,.0),(2.84,.63,2.077),NAVY,enamel,.151)
        turn(O,[(-1.305,.912),(-.35,.884),(-.19,1.071),(-.05,1.071)],WHITE,hull,12)
        turn(O,[(-.258,1.118),(-.112,1.118)],GILT,metal,12,False)


def saddle():
    """Sliding magnetic yoke, fully below the empty lighter's keel."""
    turn(O,[(-2.27,.568),(-.629,.568),(-.501,.91)],COPPER,metal,12)
    for h in (-.727,-1.093,-1.459):
        turn((0,h,0),[(0,.616),(.145,.616)],WAVE,glow,12,False)
    paint((0,-.453,0),(4.302,.417,1.968),WHITE,hull,.128)
    for s in SIDES:
        paint((s*1.48,-.166,.0),(.761,.32,1.663),IRON,enamel,.065)
        bar((s*1.48,-.047,.0),(.728,.094,1.58),IVORY,metal)
        beam((s*.422,-.522,.95),(s*1.952,-.514,.95),.118,WHITE,status)
        for j in range(3):
            x=s*(.821+.421*j)
            beam((x,-.466,1.002),(x-.193*s,-.284,1.002),.098,OIL,glow)
    cap((.0,-.459,.973),.442,.158,COPPER,metal,12)
    cap((.0,-.459,1.131),.362,.029,NAVY,enamel,12)
    rim((.0,-.459,1.162),.341,.039,WHITE,status,12)
    wave((.0,-.459,1.186),.23,WHITE,status)


def tender():
    # Pilot forward, two forked guides for the swappable bolster.
    strake([(-3.26,-.186,.013,.02),(-2.821,-.219,.43,.81),(-1.961,-.274,.596,1.043),
            (2.29,-.141,.592,1.092),(3.582,.104,.01,.021)],WHITE,trim)
    paint((-.218,.061,0),(5.743,.231,2.076),NAVY,enamel,.088)
    cabin((2.034,.446,.0),.838)
    for side in SIDES:
        motor((-2.126,-.29,side*.87),.443,2.)
        bar((-.66,.193,side*1.094),(4.67,.186,.153),IVORY)
        bar((-.636,.183,side*1.181),(4.29,.067,.032),WHITE,status)
        for x in (-2.743,-.523,1.29):
            bar((x,.437,side),(.157,.672,.217),COPPER,metal)
    beam((-2.5,-.26,0),(-3.283,.09,0),.187,EDGE,metal)


def ore():
    paint((-.684,.459,0),(4.09,.591,1.818),BUCKLE,metal,.046)
    for s in SIDES:
        for i in range(5):
            x=-2.294+i*.808
            bar((x,.463,s*.922),(.724,.464,.076),WHITE,hull)
            beam((x-.221,.351,s*.984),(x+.106,.626,s*.984),.091,OIL,glow)
        beam((-2.831,.721,s*.92),(1.352,.721,s*.92),.098,GILT,metal)
    # Rough malachite, quartz faces and a rich copper seam on each broken block.
    for j in range(3):
        for i in range(6):
            p=(-2.337+.658*i+k.rr(-.09,.09),.696,-.514+.512*j+k.rr(-.073,.079))
            h=k.rr(.454,.973)*(.96 if j!=1 else 1.5)
            with move(p,roll(k.rr(-.247,.247))), move(O,yaw(k.rr(0,pi))):
                tone=["2d9786","c96133","38566b","df8442"][int(k.rr(0,4))]
                turn(O,[(-.073,.273),(.12,.373),(.69*h,.331),(h,.082)],tone,metal,5)
                turn(O,[(.54*h,.362),(.603*h,.355)],GILT,metal,5,False)


def tanker():
    """The ice tender has an open intake, paired reservoirs and a lamp nose."""
    for x in (-1.757,.382):
        turn((x,.161,0),[(0,.78),(.263,.92),(1.5,.92),(1.751,.76),(1.883,.25)],WHITE,stream,12)
        for y in (.398,1.62):
            turn((x,y,0),[(0,.973),(.183,.973)],IVORY,enamel,12,False)
        for j in range(6):
            with move((x,0,0),yaw(j*tau/6)):
                bar((0,1.09,.934),(.061,1.14,.055),GILT,metal)
        wave((x,1.12,.963),.355,PEARL)
    tube([(-1.757,2.,0),(-1.757,2.254,0),(-1.537,2.411,0),
          (.162,2.411,0),(.382,2.254,0),(.382,2.,0)],.122,COPPER,metal,8)


def escort():
    """Short auxiliary carrying the flexible return spool."""
    paint(O,(2.634,.44,1.976),WHITE,hull,.142)
    for s in SIDES:
        motor((-.823,-.082,.745*s),.363,1.261)
    cap((0,.765,-.7),.571,1.4,COPPER,metal)
    for j in range(7):
        rim((0,.765,-.55+j*.171),.557,.066,WAVE,stream,12)
    for s in SIDES:
        cap((0,.765,s*.66),.71,.08*s,IVORY,enamel)
        cap((0,.765,s*.747),.406,.06*s,TEAL,enamel)
        wave((0,.765,s*.82),.246)
    beam((1.084,0,0),(2.276,.111,0),.139,IVORY,metal)
    torch((1.093,.41,0),.574,WAVE)
