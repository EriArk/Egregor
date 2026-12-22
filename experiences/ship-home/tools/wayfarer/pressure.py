# SPDX-License-Identifier: GPL-3.0-or-later
"""Curved panels and real apertures. No opaque panel behind either window."""
import forge
from joinery import *


def roof(a, r, depth=0.):
    return (5.71*sin(a)*r, 3.03-.68*r*r-depth, .60-5.86*cos(a)*r)


def shell(a, y, depth=0.):
    inset=y*.34/2.35+depth
    return ((6.05-inset)*sin(a),y,.60-(6.2-inset)*cos(a))


def vault():
    # A backing skin and twelve curved cassettes. Both shoulders use
    # the same radial sections as the pressure boundary in interior.gd.
    for sector in range(12):
        a=tau*sector/12
        step=tau/12
        for lo,hi,tone,gap in [(.125,.995,SEAL,.0),(.159,.786,CHALK,.005),
                               (.788,.925,DEEP,.004),(.926,1.,PETROL,.002)]:
            v=meshes[ENAMEL]
            last=[]
            lengthwise=max(5,round((hi-lo)*27)) if gap else 9
            for j in range(lengthwise+1):
                r=lo+(hi-lo)*j/lengthwise
                line=[]
                for k in range(17):
                    angle=a+gap+(step-2*gap)*k/16
                    edge= j in [0,lengthwise] or k in [0,16]
                    depth=.003 if not gap else .039 if edge else .057
                    dark=.54 if edge else 1.-.24*abs(r-.53)
                    if lo==.159:
                        dark*=1.-.12*abs(k-8)/8
                    n=norm((-.238*r*sin(angle),-1,.23*r*cos(angle)))
                    x,y,z=roof(angle,r,depth)
                    line.append(v.vertex((x,y,z),n,shade(tone,dark),x*.34,z))
                if last:v.connect(last,line)
                last=line


def dome(quarter):
    for sector in range(3*quarter,3*quarter+3):
        a=tau*sector/12
        step=tau/12
        # Rib flanges are narrower at the hub. A slim nickel return
        # catches the sky light without a luminous stripe around the ship.
        rradii=[.114+j*.884/28 for j in range(29)]
        for d,offset,c,r,mat in [(.072,0,DEEP,.064,ENAMEL),(.099,0,PETROL,.038,ENAMEL),
                                   (.105,-.051,NICKEL,.006,ALLOY),(.105,.051,NICKEL,.006,ALLOY)]:
            tube([roof(a+offset/5.71/q,q,d) for q in rradii], r,c,mat,8)
        for r,d,t,c,m in [(.79,.082,.036,PETROL,ENAMEL),(.93,.084,.03,INK,ENAMEL),
                            (.935,.102,.009,NICKEL,ALLOY),(.982,.061,.05,DEEP,ENAMEL)]:
            tube([roof(a+step*j/16,r,d) for j in range(17)],t,c,m,8)
        mid=a+step*.5
        u=norm(sub(roof(mid+.01,.86),roof(mid-.01,.86)))
        v=norm(sub(roof(mid,.85),roof(mid,.87)))
        with place(roof(mid,.856,.066), (u,v,norm(cross(u,v)))):
            if sector%3==1:
                grille(O,1.17,.208,6)
                for x in (-.69,.69):
                    face((x,0,.01),(.062,.182,.02),INK,ENAMEL,.02)
                    for y in (-.042,0,.042):stud(0+x,y,.021,.01,EDGE,False)
            else:
                bezel(O,.855,.193,.084,DEEP)
                for x in (-.248,0,.248):
                    with place((x,0,.038),pitch(pi/2)):
                        turn(O,[(0,.085),(.014,.08),(.026,.071),(.03,.065)],NICKEL,ALLOY,24)
                        turn((0,.026,0),[(0,.058),(.009,.054),(.012,.042)],MILK,LIGHT,24)
            for x in (-.95,.95):
                face((x,0,0),(.076,.577,.04),PETROL,ENAMEL,.02)
                for y in (-.22,.22):stud(x,y,.021)


def orrery():
    # Eccentric bronze orrery flush to the overhead.
    with place((0,2.98,.6),pitch(pi)):
        turn(O,[(-.06,1.),(.03,1.05),(.104,.983),(.13,.954),(.148,.92)],DEEP,ENAMEL,88)
        hoop((0,.116,0),.994,.013,EDGE,N=92)
        turn(O,[(.14,.896),(.162,.882)],INK,ENAMEL,80)
        for r,c,t,g in [(.864,WARM,.015,LIGHT),(.725,EDGE,.009,ALLOY),(.48,NICKEL,.007,ALLOY),
                         (.298,EDGE,.018,ALLOY),(.252,SEAL,.027,ENAMEL)]:
            hoop((0,.164,0),r,t,c,g,88,8)
        for j in range(48):
            with place(O,yaw(tau*j/48)):
                box((0,.165,.792),(.009,.006,.065 if j%4==0 else .024),EDGE,ALLOY,0)
        for a,r,radius,c in [(.23,.48,.057,TEAL),(3.8,.725,.046,COPPER),(5.22,.725,.028,IVORY)]:
            with place((r*sin(a),.171,r*cos(a))):
                ell(O,(radius,.77*radius,radius),c,ALLOY,16,8)
                hoop((0,.016,0),radius*1.18,.005,EDGE,N=19)
        turn(O,[(.158,.229),(.20,.205),(.219,.15),(.227,.05)],MILK,LIGHT,56)


def curve(a,b,low,high,d,c,material=ENAMEL):
    v=meshes[material]
    last=[]
    steps=max(3,round((b-a)*36))
    rows=max(1,round((high-low)*8))
    for j in range(rows+1):
        y=low+(high-low)*j/rows
        strip=[]
        for k in range(steps+1):
            t=a+(b-a)*k/steps
            n=norm((-sin(t),-.145,cos(t)))
            strip.append(v.vertex(shell(t,y,d),n,c,t*4,y*1.36))
        if last:v.connect(last,strip)
        last=strip


def window(p,half,cy,ry,low,high):
    # The rounded rectangle is punched in the panel all the way through.
    # Outer corners coincide with inner corners on four radial seams.
    w=1.014
    r=.208
    with place(p):
        v=meshes[ENAMEL]
        last=[]
        for t,col,z in [(0,.3,.004),(.095,.82,.01),(.43,1.,.011),(1.,.89,0)]:
            line=[]
            for j,(x,y,_) in enumerate(outline(w,ry*2,r,0,8)):
                corner=j//9
                x=x*(1-t)+(half if corner in [0,3] else -half)*t
                y=(y+cy)*(1-t)+(high if corner in [0,1] else low)*t
                line.append(v.vertex((x,y,z),Z,shade(IVORY,col),x,y))
            line.append(line[0])
            if last:v.connect(last,line)
            last=line
        for z,wire,c,m,offset in [(.016,.05,WOODGRAIN,WOOD,.04),(.041,.029,INK,ENAMEL,.007),
                                   (.057,.008,NICKEL,ALLOY,.012),(.034,.009,EDGE,ALLOY,.127)]:
            bead((0,cy,z),w+offset,ry*2+offset,r+offset/2,wire,c,m,9)
        for x in (-.417,.417):
            for y in (-.293,.293):stud(x,cy+y,.061,.012,EDGE)
        face((0,cy,-.017),(w+.003,ry*2+.003,.009),'7eaca8',GLASS,r,.003,9)


def wall(quarter):
    # Bow to valance. Keep a full three-facet forward sightline and
    # clear glass. The inboard curve meets the canopy at 2.22 metres.
    for sector in range(6*quarter-3,6*quarter+3):
        a=sector*tau/24
        b=a+tau/24
        bow=-3<=sector<3
        booth=sector in [3,4,5,18,19,20]
        curve(a,b,0,.54,.005,DEEP)
        curve(a,b,.083,.405,.028,WOODGRAIN,WOOD)
        curve(a,b,2.185,2.385,.008,DEEP)
        if not booth and not bow:
            curve(a,b,.521,2.187,.002,CHALK)
            curve(a,b,.563,.823,.039,PETROL)
            # The fitted after cabin covers these panels. The original
            # pressure skin remains behind it, without redundant rails.
        if bow:
            curve(a,b,.34,.58,.069,PETROL)
            curve(a,b,.59,2.218,-.045,'7092a5',GLASS)
        for y,d,t,c,k in [(.082,.048,.03,INK,ENAMEL),(.401,.037,.012,COPPER,ALLOY),
                           (.475,.035,.026,TEAL,ENAMEL),(2.207,.069,.022,EDGE,ALLOY),
                           (2.332,.062,.036,TEAL,ENAMEL)]:
            tube([shell(a+(b-a)*j/12,y,d) for j in range(13)],t,c,k)
        if bow:
            for y,d,t,c,k in [(.548,.084,.036,SEAL,ENAMEL),(.584,.094,.021,NICKEL,ALLOY),
                              (.53,.104,.014,WOODGRAIN,WOOD),(2.193,.071,.052,INK,ENAMEL)]:
                tube([shell(a+(b-a)*j/12,y,d) for j in range(13)],t,c,k)
        if sector in (-3,-2,2,3):
            side=copysign(1,sector)
            for d,t,c,m in [(.005,.065,INK,ENAMEL),(.053,.046,PETROL,ENAMEL),(.092,.012,NICKEL,ALLOY)]:
                tube([shell(a-.054*side*(j/16-.5),.56+1.62*j/16,d) for j in range(17)],t,c,m)
            for y in (.63,2.11):
                mid=a-.054*side*((y-.56)/1.62-.5)
                with place(shell(mid,y,.096),yaw(-mid)):
                    face(O,(.161,.118,.05),DEEP,ENAMEL,.036)
                    for x in (-.051,.051):stud(x,0,.026,.012)
        if sector in range(6,19):
            tube([shell(a,y,.061) for y in (.03,.42,.91,1.9,2.185,2.345)],.054,DEEP,ENAMEL)
    if quarter in (1,3):
        side=1 if quarter==1 else -1
        # Both booths are in the same frame as the working passenger seats.
        # Local +Z now points from the portholes to the central aisle.
        with place((side*4.08,0,-1.76), yaw(.38 if side>0 else pi-.38)):
            with place((1.043,0,0), yaw(-pi/2)):
                for x in [-.57,.57]:
                    window((x,0,0),.57,1.39,.312,.89,1.92)
                for y,h,c,mat in [(.548,.745,TEAL,ENAMEL),(.91,.064,WOODGRAIN,WOOD),
                                  (1.89,.18,BURL,WOOD),(2.171,.483,TEAL,ENAMEL)]:
                    box((0,y,-.059),(2.74,h,.122),c,mat)
                for s in (-1,1):
                    box((s*1.239,1.38,-.052),(.2,1.16,.103),CHALK,ENAMEL)
                    box((s*1.341,1.27,.007),(.082,2.155,.083),PETROL,ENAMEL)
                    box((s*1.30,1.36,.024),(.009,1.95,.011),EDGE,ALLOY,0)
                    lamp((s*1.225,1.71,.026),.127,.221)
                # Short returns from each end of the flat window bay to
                # the original bow shoulder and the galley bulkhead.
                for s in [-1,1]:
                    bow=s*side<0
                    a=side*(pi/4 if bow else pi/2)
                    points=[shell(a,y,-.014) for y in (.42,2.23)]
                    # Transform the seam vertices back into the window frame.
                    def local(v):
                        d=sub(v,forge.T)
                        return tuple(dot(d,axis) for axis in forge.M)
                    ends=[local(p) for p in points]
                    v=meshes[ENAMEL]
                    last=[]
                    for j in range(14):
                        t=j/13
                        edge=mix(ends[0],ends[1],t)
                        start=(s*1.333,.42+1.81*t,-.016)
                        n=norm(cross(sub(edge,start),Y))
                        if dot(n,Z)<0:n=scale(n,-1)
                        strip=[v.vertex(mix(start,edge,i/7),n,shade(TEAL,.62+.38*sin(pi*i/7)),i/7,t)
                               for i in range(8)]
                        if last:v.connect(last,strip)
                        last=strip
                # Opaque, recessed eyebrow between the valance and the curved roof.
                v=meshes[ENAMEL]
                last=[]
                for k in range(29):
                    a=side*(pi/4+pi*k/112)
                    end=local(shell(a,2.27,0.))
                    x=side*(-1.36+2.72*k/28)
                    row=[v.vertex((x,2.386,-.02),(0,-1,0),DEEP,x,0),
                         v.vertex(end,(0,-1,0),DEEP,x,1)]
                    if last:v.connect(last,row)
                    last=row
