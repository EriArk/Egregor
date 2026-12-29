# SPDX-License-Identifier: GPL-3.0-or-later
"""Raised beds, split-timber roof and the copper canopy of the village oven."""
from framing import *


def frond(p,angle,size,c,drop=.16):
    """Folded leaf with a raised nerve and a relaxed tip."""
    with place(p,yaw(angle)):
        m=meshes[LEAF]
        prev=None
        for i,(t,w) in enumerate(((0,.04),(.29,.34),(.64,.31),(1,.008))):
            row=[]
            for s in (-1,0,1):
                q=(s*w*size,(sin(t*pi)*.238-t*drop+.098*(1-abs(s)))*size,t*size)
                row.append(m.vertex(q,norm((s*.37,1.-.62*t,.18-.36*cos(t*pi))),
                                    shade(c,.64+.51*t+.083*(s==0)),s,t))
            if prev:
                m.connect(prev,row)
            prev=row


def vine(path,count,tone,flowers=True):
    pipework(path,.018,NEEDLE,LEAF,5)
    for j in range(count):
        t=j*(len(path)-1)/count
        p=mix(path[int(t)],path[int(t)+1],t-int(t))
        frond(p,j*2.4,rr(.18,.338),tone[j%len(tone)],.337+rr(-.19,.424))
        if j%5==2 and flowers:
            q=add(p,(0,-.091,.073))
            for k in range(5):
                a=k*tau/5
                ell(add(q,(cos(a)*.061,sin(a)*.061,.021)),(.049,.043,.036),
                    CORAL if j%2 else MILK,PLAIN,5,3)
            ell(add(q,(0,0,.057)),(.044,.044,.039),HONEY,LIT,6,3)


def planter(room,x,z,y,s):
    with place((x,y,z)):
        turn(O,[(0,.129),(.049,.251),(.337,.346),(.393,.341)],'c76833',POT,12)
        cuff((0,.352,0),.369,.073,GOLD,ALLOY,12)
        cuff((0,.392,0),.312,.041,DARK,WOOD,12)
        for j in range(11):
            a=j*2.4
            frond((.042*cos(a),.411,.052*sin(a)),a,.257+.337*j/11,
                  [SAGE,LIME,NEEDLE][j%3],.591-.091*j)
        h=room.height(x)-y-.079
        for j in range(3):
            a=j*tau/3
            strip((.343*cos(a),.299,.343*sin(a)),(0,h,0),.021,.027,HONEY,CANVAS)
        cuff((0,h,0),.082,.087,BRASS,ALLOY,8)
        path=[(.268*s,.416,0),(.371*s,.35,.114),(.421*s,.121,.196),
              (.307*s,-.069,.178),(.279*s,-.342,.174)]
        vine(path,10,[SAGE,NEEDLE,"91cd4b"])


def glasshouse(room):
    # Roof lantern and translucent flanks surround the original nursery
    # lamp. Supplement the greenhouse machinery with a real watering main.
    for sign in SIDES:
        for j in range(1,4):
            x=sign*j*.849
            y=room.height(x)-.044
            strip((x,y,-4.214),(x,y,4.19),.061,.066,BONE,ENAMEL)
        for x,z in [(1.546,-2.738),(2.619,-1.106),(2.331,2.197)]:
            planter(room,x*sign,z,3.221 if x<2. else 3.472,sign)
        path=garland((sign*3.447,3.157,-1.158),(sign*.318,4.887,-1.158),.421,13,.093)
        vine(path,25,[SAGE,NEEDLE,'83c64b'])
        for p in (path[0],path[-1]):
            strip(p,(p[0],room.height(p[0]),-1.106),.038,.046,BRASS,ALLOY)
        for t in [-1.106,.513,2.197]:
            x=sign*1.871
            strip((x,3.816,t),(x,room.height(x),t),.027,.038,GOLD,ALLOY)
        z=-2.736
        x=sign*2.419
        pipework([(x,2.792,z-.681),(x,3.713,z-.681),
                  (x,3.833,z-.581),(x,3.833,3.741)],.038,BRASS,ALLOY)
        for i in range(6):
            u=-3.128+i*1.194
            turn((x,3.836,u),[(-.094,.096),(-.036,.046),(.012,.044)],GOLD,ALLOY,7)
            cuff((x,3.743,u),.079,.021,MINT,LIT,7)
        # A tied pair of espalier fans lives behind the citrus and tray.
        for i in range(6):
            a=sign*(1.59+.319*i)
            b=sign*(1.95+.271*i)
            strip((a,1.831,room.rear(a)+.042),(b,room.height(b),room.rear(b)+.032),
                  .044,.043,SAGE,ENAMEL)
    for z in (-2.738,2.197):
        path=(garland((-2.381,3.836,z),(2.381,3.836,z),.356,22) if z<0 else
              garland((-1.871,4.272,z),(1.871,4.272,z),.217,22))
        vine(path,33,[NEEDLE,SAGE,LIME],z<0)


def lodge(room):
    # The ridge pole sits in two pairs of carved queen posts. The inner
    # curved hammer braces clear the sight line to the lantern and shelter.
    for z in (-2.738,-1.106,2.197):
        for s in SIDES:
            a=(s*3.59,2.792,z)
            b=(s*1.643,3.537,z)
            path=[]
            for j in range(10):
                u=j/9
                path.append(add(mix(a,b,u),(s*.191*sin(u*pi),.166*sin(u*pi),0)))
            bow(path,.196,.222,OAK)
            strip((s*1.693,3.391,z),(s*1.693,room.height(1.693),z),.161,.219,TEAK)
            board((s*2.589,3.558,z),(2.169,.174,.292),LACQUER,WOOD,.024)
            board((s*1.682,3.421,z),(.34,.318,.342),PINE,WOOD,.047)
            peg((s*1.682,3.408,z+.193),.095,GOLD)
            strip((s*1.643,3.797,z),(0,5.872,z),.121,.148,OAK)
        strip((-1.674,4.698,z),(1.674,4.698,z),.151,.225,DARK)
    # Split-log end grain and an eave of carved peaks above the hut.
    for s in SIDES:
        for j in range(6):
            y=2.757+j*.167
            cyl((s*1.259,y,-4.066),(s*3.51,y,-4.066),.093,
                TEAK if j%2 else PINE,WOOD,9)
        for i in range(6):
            x=s*(1.391+.378*i)
            y=2.946+.145*cos(2.37*i)
            with place((x,y,-3.931),roll(pi*.25)):
                board(O,(.28,.28,.039),WHITE,LOCAL,.014)
                board((0,0,.03),(.147,.147,.034),GOLD,ALLOY,.006)
    for z in (-1.106,2.197):
        with place((0,4.207,z)):
            pipework([(0,.672,0),(0,.243,0)],.017,GOLD)
            disc(O,.293,WHITE,LOCAL,.157,12)
            crescent((0,0,.009),.274,.022,CREAM)
            leaf_face([(-.211,-.095,.014),(0,.153,.014),(.201,-.095,.014)],Z,GOLD,ALLOY)
            leaf_face([(-.106,.031,.016),(0,.153,.016),(.092,.031,.016)],Z,MILK,LIT)


def pot(x,y,z,tone):
    with place((x,y,z)):
        turn(O,[(0,.082),(.057,.148),(.206,.159),(.268,.101),(.299,.114)],tone,POT,11)
        cuff((0,.286,0),.128,.046,BONE,CANVAS,11)
        cuff((0,.136,0),.168,.046,CREAM,POT,11)
        cuff((0,.317,0),.087,.044,DARK,WOOD,9)


def bakery(room):
    # Continue the actual copper throat emerging from the brick oven.
    x=-2.388
    z=-3.156
    y=room.height(x)
    turn((x,3.201,z),[(0,.178),(.157,.221),(.248,.364),(y-3.126,.364)],
         COPPER,ALLOY,16)
    cuff((x,3.319,z),.273,.119,GOLD,ALLOY,14)
    for s in SIDES:
        for j in range(12):
            x0=s*(1.372+(j%6)*.368)
            y0=2.55+(j//6)*.137
            board((x0,y0,-4.082),(.364,.134,.213),choose(["bf6643","b74e31","d77e4e"]),POT,.009)
        board((2.392*s,2.806,-3.896),(2.408,.107,.602),DARK,WOOD,.022)
        for j in range(6):
            pot(s*(1.445+.372*j),2.867,-3.902,[LAGOON,HONEY,RED,CREAM][(j+s)%4])
    for z in (-1.106,2.197):
        path=[(x,y-.122,z) for x,y in room.profile]
        bow(path,.267,.291,"dba36c",POT)
        for j,(a,b) in enumerate(zip(path,path[1:])):
            strip((a[0],a[1],z+.153),(b[0],b[1],z+.153),.235,.047,
                  "b85537" if j%2 else "d77948",POT)
        for s in SIDES:
            board((s*3.551,2.814,z),(.391,.27,.426),GOLD,ALLOY,.04)
    # Hanging pans on a brass bar over the pastry shelf.
    a=(1.438,3.524,-2.549)
    b=(3.38,3.524,-2.549)
    cyl(a,b,.039,GOLD,ALLOY,8)
    for p in (a,b):
        strip(p,(p[0],room.height(p[0]),p[2]),.036,.044,DARK)
    for i in range(4):
        x=1.663+i*.488
        y=3.095-.123*(i%2)
        with place((x,y,-2.547)):
            board((0,(3.531-y)*.5,0),(.066,3.531-y,.039),BRASS,ALLOY,.009)
            disc(O,.213,COPPER,ALLOY,.084,14)
            disc((0,0,.019),.149,OCHRE,ALLOY,.027,14)
            crescent((0,0,.026),.18,.014,GOLD,ALLOY,n=16)
