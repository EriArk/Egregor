# SPDX-License-Identifier: GPL-3.0-or-later
"""Three glazed sections on one level pressure ring. No backdrop geometry."""
from frame import *


def half_profile(house, width, height):
    if house.name=="prism":
        # Broken lancet rising to an almost vertical central ridge.
        return [(0.,height),(.194*width,height*.904),(.432*width,height*.806),
                (.673*width,height*.704),(.887*width,height*.579),
                (width,4.89),(width,3.764),(width,.672)]
    if house.name=="cinder":
        # A row of hot rooms beneath a lofty glazed clerestory.
        return [(0.,height),(.218*width,height-.49),(.413*width,height-1.43),
                (.413*width,6.652),(.51*width,6.607),(.827*width,5.432),
                (width,4.649),(width,3.472),(width,.672)]
    # The nacreous canopy is a set of nested, slightly scalloped shells.
    return [(0.,height),(.225*width,height*.954),(.417*width,height*.851),
            (.535*width,height*.801),(.637*width,height*.816),
            (.812*width,height*.714),(.94*width,height*.546),
            (width,3.56),(width,2.941),(width,.672)]


def section(house,index):
    x = BAYS[index]
    half = half_profile(house,*house.stations[index])
    left = [(x,y,-z) for z,y in reversed(half)]
    return left+[(x,y,z) for z,y in half[1:]]


def inner(p,k):
    x,y,z=p
    return x,y-k*min(1.,max(0.,y-3.)*.73), z-k*max(-1.,min(1.,z*.146))


def rib(house,row,index):
    width=.188 if index in [0,3,6] else .142
    # Concentric, open-work ribs. A thin inner band lights the ironwork
    # without washing out the view through the panes between bays.
    strip(row,width,GLAZE,COAT,8)
    strip([inner(p,.237) for p in row],.071,PEARL,ENAMEL,6)
    strip([inner(p,.301) for p in row],.033,house.tint,LIGHT,5)
    for direction in SIDES:
        strip([add(p,(direction*(width-.019),0,0)) for p in row],.041,BRASS)
    for j,p in enumerate(row):
        if j%2==0 or index==3:
            tie(p,inner(p,.295),.17,.136)
    for p in [row[0],row[-1]]:
        x,_,z=p
        # Wall sockets and an inset tube rising out of the pressure sill.
        with place((x,0,z)):
            turn(O,[(.115,.216),(.62,.234),(.739,.215),(.88,.156),(1.48,.13)],GOLD,ALLOY,8)
            turn(O,[(1.43,.143),(1.52,.166),(2.61,.166),(2.662,.136)],GLAZE,COAT,8)
            for h in (1.473,2.577):
                ribbon((0,h,0),.169,.044,.061,house.tint,LIT,10)


def lantern(b, house, x, side, profile):
    # The light hangs from a pivot on the actual crossing rib.
    z=side*3.13
    half=profile[len(profile)//2:]
    for a,p in zip(half,half[1:]):
        if a[2]<=abs(z)<p[2]:
            top=mix(a,p,(abs(z)-a[2])/(p[2]-a[2]))[1]
            break
    y=4.472+(.38 if abs(x)<1 else .0)
    with place((x,y,z)):
        cyl((0,.28,0),(0,top-y,0),.031,BRONZE,ALLOY,6)
        for offset in [top-y-.501,.553]:
            cyl((0,offset,0),(0,offset+.296,0),.074,GOLD,ALLOY,8)
        turn(O,[(.264,.411),(.39,.382),(.501,.137),(.646,.079)],GLAZE,COAT,12)
        ribbon((0,.279,0),.402,.057,.061,BRASS,ALLOY,12)
        if house.name=="prism":
            jewel((0,-.061,0),.286,.92,"ffe0ad",7,LIGHT)
            for s in SIDES:
                strip([(s*.341,.29,0),(s*.374,-.106,0),(0,-.54,0)],.026)
        elif house.name=="cinder":
            turn(O,[(-.211,.244),(-.088,.354),(.272,.354)],HOT,LIGHT,12)
            for i in range(6):
                with place(B=yaw(i*tau/6)):
                    tie((0,.266,.364),(0,-.215,.267),.026)
            ribbon((0,-.213,0),.25,.114,.088,BRONZE,ALLOY,12)
        else:
            ell((0,.014,0),(.297,.437,.297),"a9fdfb",LIGHT,12,6)
            for j in range(3):
                ribbon((0,-.339+.165*j,0),.216+.057*j,.037,.035,GOLD,ALLOY,16)
        ell((0,-.498,0),(.088,.102,.088),GOLD,ALLOY,7,4)
    b.glow((x,y,z),1.46,.211,house.name!="sounding")
    b.drum((x,(y+top-.52)*.5,z),.347,top-y+.61)


def truss(house,p,q,j):
    # Distinct tracery under the glazed loft. Open bays at shoulder height.
    a,b=inner(p,.182),inner(q,.182)
    if house.name=="prism":
        if j not in (3,5):
            return
        s=1 if a[2]>0 else -1
        low=add(mix(a,b,.5),(0,-1.38,-s*.74))
        points=[add(mix(a,b,t),(0,-1.38*sin(t*pi),-s*.74*sin(t*pi))) for t in (k/10 for k in range(11))]
        strip(points,.041,GOLD)
        for t in (.2,.5,.8):
            tie(mix(a,b,t),points[round(10*t)],.043,.051,BRASS)
        jewel(add(low,(0,-.314,0)),.151,.618,house.tint)
    elif house.name=="cinder":
        if j not in (0,3,5):
            return
        bar=(0,-.55 if j else -.31,0)
        tie(add(a,bar),add(b,bar),.111,.102,COPPER)
        for k in range(7):
            tie(add(mix(a,b,k/7),bar if k%2 else O),
                add(mix(a,b,(k+1)/7),O if k%2 else bar),.047,.062,BRASS)
    elif j in (2,5):
        s=1 if a[2]>0 else -1
        for shift in (0.,.285):
            points=[add(mix(a,b,t),(0,-(.312+shift)*sin(t*pi),-s*shift*sin(t*pi)))
                    for t in (k/10 for k in range(11))]
            strip(points,.044,PEARL,ENAMEL)
        if j==5:
            for k in range(7):
                t=.115+k*.129
                length=.289+.947*sin(t*pi)**2
                at=add(mix(a,b,t),(0,-.6*sin(t*pi),-s*.284*sin(t*pi)))
                end=add(at,(0,-length,0))
                cyl(at,end,.027,GOLD,ALLOY,6)
                ell(end,(.094,.142,.094),house.tint,LIT,7,4)


def panels(b,house,left,right):
    n=len(left)//2
    for j,(a,d,e,f) in enumerate(zip(left,left[1:],right[1:],right)):
        offset=abs(j+.5-n)
        v=norm(cross(sub(d,a),sub(f,a)))
        # S and T follow this individual pane for the ground edge and seal.
        c="86b2cd" if offset>n-1 else ("6680b5" if j%2 else "8aabc7")
        if offset<1. or (house.name=="cinder" and offset==2.5):
            c=house.tint
        face(a,d,e,f,v,c,GLASS)
        b.glass_stop(*[inner(p,.367) for p in (a,d,e,f)])
        if j:
            tie(a,f,.094,.099,GOLD if j%2 else SLATE)
            truss(house,a,f,abs(j-n))
        # Overhead muntins. The extra glazing bar stops at the spring
        # above the uninterrupted views from the observation galleries.
        if offset<n-1:
            tie(mix(a,f,.5),mix(d,e,.5),.059,.061,COPPER)
    for side in (0,-1):
        a,d=left[side],right[side]
        mid=mix(a,d,.5)
        axis=norm(sub(d,a))
        inside=norm((axis[2],0,-axis[0]))
        if side==0: inside=scale(inside,-1.)
        angle=-atan2(axis[2],axis[0])
        span=length(sub(a,d))+.035
        with place((mid[0],0,mid[2]),yaw(angle)):
            box((0,.298,0),(span,.741,.255),GLAZE,COAT,.028)
            box((0,.664,0),(span,.11,.367),GOLD,ALLOY,.027)
            box((0,.096,0),(span,.135,.405),BRONZE,ALLOY,0)
            box((0,.565,0),(span,.029,.293),house.tint,LIT,0)
            # A continuous tubular handrail has no kick supports on the floor.
            for s in SIDES:
                tie((span*s*.276,.64,0),(span*s*.276,1.079,0),.056)
            cyl((-span*.5,1.071,0),(span*.5,1.071,0),.044,BRASS,ALLOY,8)
        centre=add((mid[0],1.94,mid[2]),scale(inside,.094))
        b.barrier(centre,(span+.21,4.43,.421),angle)


def fanlight(b, house, row, front):
    x,y,extent=row[-1]
    sign=-1 if front else 1
    normal=(sign,0,0)
    # One unbroken window through the entire centre. Separate narrow
    # tracery outside the sight cone, and an iron sill at the toe.
    base=(x,.665,0.)
    for a,d in zip(row,row[1:]):
        slice_face(a,d,base,normal,"659cca" if front else "62739c",GLASS)
    b.barrier((x+sign*.146,8.,0.),(.352,16.44,extent*2+.42))
    with place((x,0,0),yaw(sign*pi*.5)):
        box((0,.307,0),(2*extent,.734,.319),GLAZE,COAT,.036)
        box((0,.662,0),(2*extent,.082,.386),GOLD,ALLOY,.021)
        box((0,.489,.166),(2*extent,.041,.062),house.tint,LIT,0)
        r={"prism":4.66,"cinder":3.61,"sounding":3.42}[house.name]
        cy=r+.258
        # The radiant head and the horizon form one rose, clear at eye level.
        dial_ring((0,cy,.062),r,.235,.172,GLAZE,COAT,56)
        dial_ring((0,cy,.168),r-.094,.051,.074,house.tint,LIGHT,56)
        dial_ring((0,cy,.136),r+.162,.067,.076,GOLD,ALLOY,56)
        for j in range(13):
            a=pi*(j/12-.5)
            with place((0,cy,.19),roll(a)):
                if house.name=="prism":
                    jewel((0,r+.256,0),.136,.596,house.tint)
                elif house.name=="cinder":
                    box((0,r+.141,0),(.194,.329,.152),BRASS,ALLOY,.027)
                    box((0,r+.141,.098),(.078,.181,.053),HOT,LIGHT,0)
                else:
                    ell((0,r+.199,.04),(.094,.194,.094),house.tint,LIT,7,4)
        for s in SIDES:
            u=extent*s
            for k in range(3):
                dz=s*(r+.299+.718*k)
                tie((dz,.64,0),(dz,cy-.646+k*.213,0),.077,.115,BRASS)
                tie((dz,cy-.646+k*.213,0),(s*r,cy,0),.069)
            # The low and high sections meet the sides of the ring.
            tie((u,.665,0),(s*r,cy,0),.093,.092,GOLD)
            tie((u,3.61,0),(s*r*.729,cy+r*.69,0),.084,.079,GOLD)
        tie((0,cy+r,0),(0,row[len(row)//2][1],0),.135,.126,GLAZE,COAT)
        for s in SIDES:
            for k in range(3):
                a=.54+k*.307
                anchor=row[len(row)//2+k+2]
                end=(s*anchor[2],anchor[1],.03)
                tie((s*r*sin(a),cy+r*cos(a),.03),end,.066,.079,BRASS)


def build(b,house):
    frames=[section(house,i) for i in range(len(BAYS))]
    for i,row in enumerate(frames):
        rib(house,row,i)
        if i in (1,2,3,4,5):
            for side in SIDES:
                lantern(b,house,row[0][0],side,row)
    for left,right in zip(frames,frames[1:]):
        panels(b,house,left,right)
    fanlight(b,house,frames[0],False)
    fanlight(b,house,frames[-1],True)
    suspension(b,house)


def suspension(b,house):
    y=house.mobile
    high=house.stations[3][1]
    turn(O,[(y-.39,.129),(y+.429,.154),(y+.56,.432),(y+.84,.333),(y+1.36,.137),(high,.143)],GLAZE,COAT,16)
    for i in range(3):
        ribbon((0,y+.562+i*.108,0),.429-.038*i,.046,.055,GOLD if i!=1 else house.tint,
               ALLOY if i!=1 else LIGHT,24)
    for s in SIDES:
        a=(s*5.275,house.stations[3+s][1]-.239,0)
        tie((0,y+1.,0),a,.074)
        for k in SIDES:
            # Four diagonal stays to the second joint of adjacent stations.
            row=section(house,3+s)
            anchor=row[len(row)//2+2*k]
            tie((0,y+.662,0),anchor,.058,.059,COPPER)
    # Prism's full meridians spin below the diagonal stays. The axle
    # enters the centre jewel from above. Use the same datum for the
    # swept stop and the moving assembly in the game.
    b.pivot=y-(1.13 if house.name=="prism" else 0.)
    b.drum((0,b.pivot-.1,0),2.14,3.92)
    b.drum((0,(y+high)*.5,0),.436,high-y)
