# SPDX-License-Identifier: GPL-3.0-or-later
"""Living specimens and the iron framework of the winter garden.

Each piece is a complete horticultural installation. The long face (+Z)
points in toward the promenade. None of the rooms needs a texture card.
"""
from frame import *

MOSS, BLUE, SPRING, SAGE = "234c38","318881","78b944","a9d476"
VIOLET, LILAC, BLUSH = "76529b","cb8dee","ffbdc8"
OCHRE, BERRY, WINE = "f09f30","cc4325","7d2d37"


def bough(points, radii, c, m=WOOD, n=7):
    """Turn the elliptical rings with the stem. Tangent branches taper."""
    last=[]
    for j,(p,r) in enumerate(zip(points,radii)):
        d=norm(sub(points[min(j+1,len(points)-1)],points[max(j-1,0)]))
        u=norm(cross(d,Z if abs(d[2])<.87 else X))
        if j and dot(u,previous)<0:
            u=scale(u,-1)
        v=cross(d,u)
        previous=u
        row=[]
        for i in range(n+1):
            a=i*tau/n
            normal=add(scale(u,cos(a)),scale(v,sin(a)))
            tone=shade(c,.78+.29*(j/len(points))+.154*cos(3*a))
            row.append(meshes[m].vertex(madd(p,normal,r),normal,tone,i/n,j))
        if last:
            meshes[m].connect(last,row)
        last=row


def sprays(p,r,n,dy,ink,tip):
    with place(p):
        for j in range(n):
            with place(B=yaw(tau*j/n+rr(-.16,.16))):
                size=r*rr(.68,1.11)
                end=(size*.35*rr(-1,1),size*(dy+rr(-.16,.23)),size)
                blade(O,end,scale(X,-1),(0,size*.286,0),size*.204,ink,tip)


def bud(p,r,h,middle,petals,amount=6):
    with place(p):
        for i in range(amount):
            with place(B=yaw(i*tau/amount)):
                blade(O,(0,h,r),scale(X,-1),(0,-r*.206,.039),r*.362,
                      petals,shade(petals,1.16))
        ell((0,h*.533,0),(r*.419,r*.342,r*.419),middle,LIT,7,4)


def border(b,wall=.63,ink=GLAZE,finish=COAT):
    # Roots, folded foot and brass splashguard. Air returns beneath the lip.
    b.barrier((0,wall*.5,0),(4.14,wall,2.29))
    table((0,.084,0),(3.976,.168,2.09),SLATE,ALLOY,.69,.016)
    table((0,.318,0),(4.034,wall-.146,2.177),ink,finish,.656,.039)
    for h,c,m in ((.132,GOLD,ALLOY),(wall-.137,IVORY,LIT),(wall-.059,BRASS,ALLOY)):
        table((0,h,0),(4.107,.037 if m==LIT else .068,2.231),c,m,.716,.012)
    table((0,wall-.035,0),(4.165,.079,2.289),PEARL,ENAMEL,.729,.023)
    table((0,wall+.007,0),(3.937,.035,2.036),"4c3735",PLAIN,.612,.014)
    for s in SIDES:
        for j in range(6):
            u=(j-2.5)*.447
            box((u,.286,s*1.105),(.243,.143,.032),NAVY,ENAMEL,.014)
            for k in (-1,0,1):
                box((u+k*.067,.286,s*1.127),(.027,.098,.023),GOLD,ALLOY,0)


def ground_cover(n,scheme):
    for j in range(n):
        a=j*tau/n
        x=1.512*cos(a)
        z=.768*sin(a)
        tone,tip=choose(scheme)
        sprays((x,.65,z),rr(.261,.495),7,.961,tone,tip)


def scroll(a, r, turns, axis=1):
    with place(a):
        points=[]
        for j in range(21):
            t=j/20
            b=t*turns*tau
            d=r*(1-t*.83)
            points.append((axis*(r-d*cos(b)),d*sin(b),0))
        strip(points,.027,GOLD,ALLOY,5)
        ell(points[-1],(.063,.063,.059),HOT,LIGHT,7,4)


def raceme(p,s):
    # A double chain of downward, overlapping wisteria petals.
    with place(p):
        strip([O,(.039*s,-.469*s,0),(0,-.994*s,.08*s)],.012,PINE,LEAF,4)
        for i in range(10):
            k=i/10
            angle=i*2.4
            d=s*(1.06-.57*k)
            with place((.042*sin(k*pi)*s,-k*s,.071*k*s),yaw(angle)):
                color=VIOLET if i<3 else (LILAC if i<7 else BLUSH)
                blade(O,(0,-.265*d,.106*d),X,(0,.021*d,.057*d),.115*d,color,shade(color,1.15))
        jewel((0,-s*.994,s*.08),.044*s,.111*s,BLUSH,5)


def wisteria(b):
    border(b)
    b.drum((0,2.031,0),.416,3.214)
    b.barrier((0,4.549,0),(3.882,2.446,2.299))
    # Twin metal espalier poles are built into the long bed. A wisteria
    # leader twines through the hoops before spreading across the beam.
    for s in SIDES:
        x=1.562*s
        b.drum((x,2.328,-.642),.094,3.628)
        strip([(x,.552,-.642),(x,3.22,-.642),(1.43*s,3.819,-.642),
               (.831*s,4.245,-.642),(0,4.328,-.642)],.07,BRASS)
        for h in (.868,2.97):
            with place((x,h,-.642)):
                ribbon(O,.083,.067,.126,GLAZE,COAT,8)
        scroll((x,3.006,-.651),.472,1.25,-s)
    for j in range(2):
        stems=[(.177*sin(h+j*pi),.582+h*.449,.145*cos(h+j*pi)) for h in range(10)]
        bough(stems,[.169-i*.012 for i in range(10)],"815142")
    for i in range(7):
        x=(-1 if i%2 else 1)*rr(.656,1.651)
        y=rr(4.092,5.126)
        z=rr(-.688,.711)
        tip=(x,y,z)
        bough([(0,y-1.67,.0),(x*.42,y-.63,z*.739),(x*.775,y-.213,z),tip],
              [.123,.101,.067,.033],"814d39")
        sprays(tip,.692,8,.386,PINE,SPRING)
        for j in range(3):
            u=add(tip,(rr(-.35,.35),rr(.042,.158),rr(-.279,.248)))
            tie(tip,u,.027,.025,PINE,LEAF)
            raceme(u,rr(.73,1.57))
    ground_cover(12,[(MOSS,PINE),(BLUE,MINT)])


def citrus(b):
    border(b)
    b.drum((0,1.771,0),.421,2.957)
    b.barrier((0,3.735,0),(3.733,2.236,2.17))
    bough([(0,.581,0),(.164,1.281,0),(-.194,2.356,.131),(.091,3.331,-.178),
           (0,4.338,.049)],[.273,.191,.141,.096,.024],"88543a")
    for s in SIDES:
        strip([(s*1.103,.649,-.254),(s*.598,1.301,-.148),(s*.11,1.421,.0)],.044,COPPER)
        scroll((s*.887,1.004,-.264),.174,1.18,-s)
    ribbon((.111,1.369,0),.259,.073,.156,GOLD,ALLOY,10)
    for j in range(10):
        a=tau*j/10
        x=cos(a)*(1.521 if j%2 else 1.002)
        z=sin(a)*.759
        y=3.327+.236*cos(a*4)+(.561 if j%2 else .0)
        tip=(x,y,z)
        bough([(-.11,2.212,.084),(x*.64,y-.612,z*.481),(x*.755,y-.241,z),tip],
              [.141,.106,.069,.039],"724031")
        for k in range(2):
            at=add(tip,(rr(-.231,.286),k*.30,rr(-.25,.25)))
            tie(tip,at,.042,.039,TEA,WOOD)
            sprays(at,.63 if not k else .541,8,.406,PINE,SAGE if k else SPRING)
        for k in range(3):
            u=rr(-.258,.334)
            end=add(tip,(u,-.279+rr(-.284,.04),rr(-.319,.317)))
            tie(tip,end,.018,.023,PINE,LEAF)
            r=rr(.106,.169)
            ell(end,(r,r*1.041,r),choose(["ff9823","ffca36","fc6817"]),ENAMEL,8,4)
    sprays((0,4.264,0),.8,12,.29,PINE,SPRING)
    ground_cover(12,[(PINE,SAGE),("99402c","ed6a33")])


def feather(root,size,lean,palette):
    # Paired, tapering leaflets laid along a curved cycad rachis.
    base=add(root,(0,0,.011))
    path=[add(base,(0,size*(lean*t-.772*t*t),t*size)) for t in (k/10 for k in range(11))]
    strip(path,.024,BRASS,ALLOY,5)
    for i,p in enumerate(path[1:-1]):
        t=(i+1)/10
        width=size*.247*(.561+.496*sin(t*pi))
        for side in SIDES:
            direction=(side*width,-t*.162*size,.245*size)
            blade(p,direction,scale(Z,side),(.0,width*.26,.0),size*.043,*palette)


def palm(b):
    border(b)
    b.drum((.11,1.874,0),.303,3.197)
    b.barrier((0,3.393,0),(3.668,1.833,2.083))
    for s in SIDES:
        x=.773*s
        y=3.45+s*.396
        p=(x,y,0)
        bough([(0,.561,0),(x*.627,1.84,.032),(.385*s,2.131,.103),p],
              [.215,.136,.114,.099],"834330")
        for i in range(9):
            t=.614+i*.043
            with place(mix((.385*s,2.131,.103),p,t)):
                ribbon(O,.102,.049,.044,COPPER,ALLOY,8)
        for j in range(8):
            with place(p,yaw(j*pi/4+.153)):
                feather(O,1.05 if j%2 else 1.41,rr(.641,1.298),
                        choose([(BERRY,"ff8554"),(WINE,"f47732"),("d17725","ffb62e")]))
        sprays(p,.515,9,1.3,WINE,"ff9732")
    ground_cover(12,[(PINE,SPRING),(BLUE,MINT)])


def pool(b):
    """Beaten copper edge and raised, illuminated waterline."""
    border(b)
    table((0,.674,.0),(3.892,.021,1.973),"16849d",WATER,.637,.006)
    table((0,.687,.0),(3.762,.018,1.838),"227c91",WATER,.631,.007)
    for j in range(6):
        p=((j-2.5)*.584,.707,rr(-.474,.618))
        with place(p,yaw(j)):
            r=.234 if j%2 else .321
            for k in range(12):
                a=tau*k/13
                d=a+tau/13
                slice_face(O,(r*cos(a),.028,r*sin(a)),(r*cos(d),.028,r*sin(d)),
                           Y,shade("5aaa6a",rr(.81,1.18)),LEAF)
            bud((0,.02,0),r*.716,.171,CREAM,choose([BLUSH,"ffa366",OPAL]),7)


def lotus(b):
    pool(b)
    b.drum((.063,1.215,-.216),.688,1.963)
    b.drum((.063,2.741,-.216),1.281,1.313)
    with place((.063,.681,-.216)):
        turn(O,[(0,.206),(.632,.126),(1.698,.151),(1.838,.398)],BRONZE,ALLOY,12)
        for i in range(3):
            ribbon((0,.219+i*.508,0),.343,.064,.071,GOLD,ALLOY,16)
        for j in range(12):
            with place(B=yaw(j*tau/12)):
                blade((0,1.711,0),(0,.602,1.15),scale(X,-1),(0,-.29,-.027),
                      .312,SILVER,"a2fee7",ENAMEL)
                blade((0,1.767,0),(0,1.084,.772),scale(X,-1),(0,-.206,.156),
                      .217,BLUE,"82cfee",LEAF)
        ell((0,2.119,0),(.542,.673,.54),MINT,LIGHT,16,9)
    b.glow((.063,2.826,-.216),1.262,.465,False)


def reeds(b):
    pool(b)
    b.barrier((0,2.028,-.473),(3.161,3.071,.591))
    for i in range(17):
        x=(i-8)*.177
        p=(x,.69,rr(-.681,-.319))
        h=1.977+1.276*cos(i*.416)**2
        a=add(p,(.207*sin(i),h*.529,-.124))
        end=add(p,(.421*sin(i*.85),h,.171))
        bough([p,a,end],[.053,.037,.017],choose([COPPER,BLUE,PINE]),ALLOY,6)
        for j in range(4):
            s=(1 if j%2 else -1)
            at=mix(p,a,.269*j+.117)
            blade(at,(s*rr(.287,.491),h*rr(.283,.623),.326),scale(Z,s),
                  (.209*s,.212,-.038),.151,BLUE,MINT)
        if i%2:
            jewel(end,.152,.728,ICE)
        else:
            with place(end):
                bud(O,.249,.277,GOLD,OPAL)
    for i in range(4):
        sprays((-1.34+i*.921,.686,.058),.596,7,1.284,PINE,"57bd95")


def trellis(b):
    border(b)
    b.barrier((0,1.814,-.306),(3.515,2.614,.756))
    # Straight aisled rose tunnel with an iron diamond lattice.
    for s in SIDES:
        strip([(s*1.583,.594,-.405),(s*1.583,2.211,-.405),(s*1.393,2.776,-.405),
               (s*.857,3.091,-.405),(0,3.272,-.405)],.092,BRASS)
        scroll((s*1.583,1.828,-.405),.439,1.18,-s)
        for i in range(6):
            x=-1.496+i*.504
            tie((x+.222,.71,-.346),(x+.223*s,2.689,-.351),.037,.048,BRONZE)
    last=(.0,.636,-.219)
    for i in range(13):
        x=1.53*sin(i*.997)
        y=1.196+.168*i
        u=(x,y,-.23+rr(-.131,.162))
        tie(last,u,.029,.026,PINE,LEAF)
        last=u
        sprays(u,.438,6,.389,PINE,SPRING)
        with place(u,pitch(.83)):
            bud(O,rr(.184,.321),.214,CREAM,choose([BERRY,"f35887",BLUSH]))
    ground_cover(11,[(MOSS,SAGE),(BLUE,MINT)])


def tea(b):
    # A shaded waiting bench between a pair of brass urns.
    b.barrier((0,.204,.237),(2.558,.406,.796))
    b.barrier((0,.62,-.036),(2.514,.706,.192))
    table((0,.158,.22),(2.554,.317,.771),GLAZE,COAT,.174,.021)
    table((0,.296,.219),(2.622,.046,.827),GOLD,ALLOY,.164,.012)
    for s in SIDES:
        table((s*.631,.393,.226),(1.208,.153,.724),GLAZE,CORD,.145,.036)
        panel((s*.631,.666,-.051),(1.208,.604,.174),GLAZE,CORD,.142,.032)
        p=(s*1.681,0,0)
        b.drum(add(p,(0,.515,0)),.484,1.034)
        b.drum(add(p,(0,2.078,0)),.069,2.593)
        with place(p):
            turn(O,[(0,.284),(.138,.381),(.623,.492),(.697,.471)],GLAZE,COAT,14)
            ribbon((0,.697,0),.462,.083,.08,GOLD,ALLOY,16)
            sprays((0,.692,0),.692,11,1.33,PINE,SAGE)
            bud((0,1.54,0),.288,.291,CREAM,"e64e4b")
            cyl((0,.448,-.182),(0,2.744,-.182),.061,BRONZE,ALLOY,8)
            scroll((0,2.041,-.182),.318,1.172,-s)
    # Scalloped canvas cap in seven hand-shaped pieces.
    b.barrier((0,2.782,-.056),(3.721,.475,1.411))
    for i in range(7):
        x=-1.824+i*.519
        c=GLAZE if i%2 else PEARL
        m=CORD if i%2 else CANVAS
        face((x,2.571,.608),(x+.508,2.571,.608),(x+.508,2.958,-.041),(x,2.958,-.041),Y,c,m)
        face((x,2.52,-.78),(x+.508,2.52,-.78),(x+.508,2.958,-.041),(x,2.958,-.041),Y,c,m)
        panel((x+.254,2.523,.611),(.511,.224,.029),c,m,.09,.005)
    tie((-1.837,2.956,-.04),(1.837,2.956,-.04),.053,.057,GOLD)
    tie((-1.74,2.624,-.18),(1.74,2.624,-.18),.053,.057,GOLD)


STOCK = {f.__name__:f for f in [wisteria,citrus,palm,lotus,reeds,trellis,tea]}
