# SPDX-License-Identifier: GPL-3.0-or-later
"""What the six specialists actually bring. In pallet coordinates, +Z is front."""
from mill import *


def leaf(a, b, w, c):
    m = meshes[LEAF]
    centre = add(mix(a,b,.47),(0,.048,0))
    span = scale(norm(cross(sub(b,a),Y)),w)
    for s in SIDES:
        edge = add(madd(centre,span,s),(0,-.043,0))
        for p,q in ((a,centre),(centre,b)):
            n = norm(cross(sub(edge,p),sub(q,p)))
            if n[1] < 0:
                n = scale(n,-1)
            m.tri(m.vertex(p,n,shade(c,.84),0,0),m.vertex(q,n,shade(c,1.2),0,1),
                  m.vertex(edge,n,c,1,1))
    tube([a,centre,b],[.006,.004,.001],"d6e86c",LEAF,3)


def cuttings():
    for i in range(4):
        x, z = ((-.216,.229),(.218,.21),(.226,-.256),(-.224,-.228))[i]
        with place((x,.19,z)):
            turn(O,[(0,.131),(.025,.142),(.313,.18),(.32,.202),
                    (.369,.202),(.382,.184),(.382,.164)],"cf653c",ENAMEL,14)
            cyl((0,.33,0),(0,.344,0),.203,IVORY,ENAMEL,14)
            cyl((0,.37,0),(0,.378,0),.168,OILED,PLAIN,14)
            base = (0,.367,0)
            for j in range(6):
                a = i*.6+j*tau/6
                leaf(base,(.228*cos(a),.51+.082*sin(i+j*3.77),.217*sin(a)),
                     .074,("398952","6ebe42","23865f")[(i+j)%3])
            tip = (-.04 if x>0 else .03, (.667,.619,.835,.741)[i],-.034)
            stem = add(mix(base,tip,.55),(.043,0,.012))
            tube([base,stem,tip],.013,"3c7e40",LEAF,6)
            leaf(stem,(-.131,tip[1]-.044,.054),.046,"5cb742")
            with place(tip,pitch(.946)):
                for j in range(6):
                    with place(O,yaw(tau*j/6)):
                        ell((.061,.02,0),(.062,.028,.047),
                            ("ff5753","fff7da","ffae24","f9578a")[i],LEAF,7,4,.32)
                ell((0,.048,0),(.052,.039,.052),"ffc439",LEAF,8,4)


def impeller():
    table((0,.269,-.039),(.822,.147,.844),GUN,ALLOY,.056,.01,2)
    with place((-.078,.659,.034)):
        # Ring of cast vanes, spare seal around the brass pump face.
        disc(O,.324,PAINT,TRIM,.309,24)
        disc((0,0,.067),.311,GUN,ENAMEL,.082,24)
        race((0,0,.079),.294,.06,.07,BRASS,ALLOY,28)
        for i in range(10):
            with place(O,roll(i*tau/10)):
                fin([(-.022,.069),(.075,.075),(.115,.221),(.094,.245)],
                    .105,.065,NICKEL,ALLOY)
                stud((0,.295,.129),.016)
        disc((0,0,.146),.113,SAFETY,ENAMEL,.095,16)
        stud((0,0,.192),.072,NICKEL)
        for z in (.249,.303):
            with place((0,.01,z),PIN):
                hoop(O,.287,.026,TAR,PLAIN,24,6)
        for s in SIDES:
            bar((s*.241,-.273,.138),(s*.179,-.192,.34),.052,.048,OXIDE)
    # Outlet rising to a hand valve and two fixing flanges.
    tube([(.19,.544,-.126),(.323,.544,-.126),(.378,.592,-.126),
          (.378,.788,-.126)],.071,BRASS,ALLOY,12)
    for y in (.631,.686):
        cyl((.378,y,-.126),(.378,y+.041,-.126),.119,NICKEL,ALLOY,12)
    with place((.378,.805,-.126)):
        hoop(O,.088,.017,VERMILION,ENAMEL,14,6)
        for j in range(3):
            with place(O,yaw(j*tau/3)):
                bar(O,(.09,0,0),.018,.021,VERMILION,ENAMEL)


def survey():
    table((0,.37,0),(.869,.347,.85),OILED,WOOD,.056,.02,2)
    for i in range(5):
        x = -.319+i*.16
        h = (.858,.943,1.097,.994,.82)[i]
        with place((x,0,-.259)):
            turn(O,[(.524,.069),(h-.08,.069),(h-.077,.077),(h,.077)],
                 CREAM if i%2 else "a46336",CANVAS,12)
            cyl((0,h-.123,0),(0,h-.092,0),.072,BRASS,ALLOY,12)
            cyl((0,h,0),(0,h+.009,0),.063,GUN,PLAIN,12)
            cyl((0,h+.008,0),(0,h+.019,0),.047,PAINT,TRIM,10)
    # A raised contour chart pinned between two survey battens.
    with place((0,.684,.151),pitch(-.915)):
        plate_xy(O,(.791,.441,.048),OAK,WOOD,.038)
        box((0,0,.026),(.742,.396,.008),BONE,CANVAS,0)
        for s in SIDES:
            for k in SIDES:
                stud((s*.339,k*.166,.044),.014)
        for n in range(3):
            r = .056+n*.039
            pts = []
            for j in range(23):
                a = j*tau/22
                d = r*(1+.12*sin(5*a))
                pts.append((-.102+1.61*d*cos(a),.86*d*sin(a)+.028*cos(2*a),.036))
            tube(pts,.008,BLUE,ENAMEL,5,closed=True)
        disc((.23,0,.079),.131,BRASS,ALLOY,.054,20)
        disc((.23,0,.085),.11,GUN,PLAIN,.012,20)
        with place((.23,0,.09),roll(-.34)):
            spoke(O,.102,IVORY,SAFETY)
        for y in (-.202,.202):
            cyl((-.419,y,.04),(.419,y,.04),.024,BRASS,ALLOY,8)


def flour(p, h):
    with place(p):
        turn(O,[(0,.137),(.073,.189),(.22,.201),(h-.189,.181),(h-.084,.054),
                (h-.031,.093),(h,.084),(h-.01,.016)],"efdeae",CANVAS,11)
        for y in (.184,.212,h-.101):
            r = .202 if y<.34 else .081
            cyl((0,y,0),(0,y+.023,0),r,PAINT,TRIM,12)
        stamp((0,.348,.192),.074)


def bakery():
    for s in SIDES:
        flour((s*.213,.198,-.253),.75 if s<0 else .656)
    table((0,.357,.239),(.915,.318,.442),"b26530",WOOD,.08,.019,2)
    for i in range(6):
        box((0,.325+i*.036,.463),(.846,.018,.026),BONE if i%2 else OAK,WOOD,0)
    for s in SIDES:
        for j in range(4):
            box(((.071+j*.096)*s,.396,.479),(.019,.199,.015),OILED,WOOD,0)
    # Blue cloth pokes out between the wicker and crust.
    table((0,.517,.245),(.925,.047,.461),PAINT,TRIM,.041,.013,2)
    for j in range(4):
        with place((-.309+.206*j,.594,.251),roll(.055*sin(j*5))):
            ell(O,(.106,.117,.201),"e29437",CANVAS,12,7,.41)
            for z in (-.086,0,.086):
                with place((0,.105-.1*abs(z),z),yaw(-.31)):
                    ell(O,(.071,.021,.018),BONE,CANVAS,8,4)
    with place((0,.765,.116),roll(-.12)):
        ell(O,(.368,.111,.099),"d8832f",CANVAS,14,8,.34)
        for i in range(-2,3):
            with place((i*.1,.072-.008*abs(i),.061),roll(-.39)):
                ell(O,(.022,.038,.036),"ffcf6c",CANVAS,9,4)


def parcel(p, size, dye, ribbon):
    w,h,d = size
    with place(p):
        box(O,size,dye,CANVAS,.019)
        box(O,(.041,h+.006,d+.006),ribbon,CANVAS,.005)
        box(O,(w+.012,h+.012,.048),ribbon,CANVAS,.005)
        for s in SIDES:
            with place((s*.047,h*.5+.026,.006),roll(.31*s)):
                race(O,.039,.009,.012,ribbon,CANVAS,10)
        disc((0,0,d*.5+.011),.041,"c43e32",ENAMEL,.011,10)
        stud((0,0,d*.5+.017),.018)


def post():
    parcel((0,.351,-.049),(.877,.308,.781),"c17a44",BONE)
    parcel((-.212,.653,-.131),(.417,.271,.593),"307d81",SAFETY)
    parcel((.207,.63,-.121),(.382,.248,.61),"d6a36b",VERMILION)
    parcel((.081,.878,-.202),(.502,.207,.344),"ba5a45",IVORY)
    # Fan of sealed letters in a tilted dispatch pouch.
    with place((0,.624,.349),pitch(-.31)):
        for j in range(3):
            with place((-.225+j*.211,.027*sin(2*j),j*.048),roll(.349-j*.339)):
                box(O,(.408,.277,.041),("fff0bd","ffcb88","fffae3")[j],CANVAS,.011)
                for s in SIDES:
                    bar((.19*s,.121,.028),(0,-.022,.028),.012,.008,OXIDE)
                disc((0,-.018,.042),.046,"ce3533",ENAMEL,.019,12)
                stud((0,-.018,.053),.019)


def optics():
    table((0,.326,.008),(.891,.253,.93),"613637",WOOD,.076,.016,2)
    for i in range(4):
        box((-.33+i*.22,.45,0),(.193,.028,.911),OAK,WOOD,.006)
    with place((0,.762,-.025),yaw(.801)):
        # Two forked rests with felt-lined jaws.
        for s in SIDES:
            with place((0,.103*s,.319*s)):
                for v in SIDES:
                    bar((.162*v,-.413-.101*s,0),(.194*v,0,0),.054,.064,BRASS)
                race(O,.184,.041,.064,GUN,ENAMEL,16,pi*.44,pi*1.56)
        with place(O,pitch(-.294)):
            with place(O,PIN):
                turn(O,[(-.519,.064),(-.414,.102),(-.394,.127),(.312,.19),
                        (.347,.214),(.459,.214)],"254c78",ENAMEL,22)
                for at, r, w in ((-.528,.079,.065),(-.405,.141,.061),
                                  (-.205,.158,.031),(.016,.183,.039),
                                  (.258,.207,.057),(.381,.233,.088)):
                    cyl((0,at,0),(0,at+w,0),r,BRASS,ALLOY,20)
            disc((0,0,.47),.201,GUN,ALLOY,.013,22)
            ell((0,0,.467),(.179,.179,.044),"19669c",LENS,18,7,.33)
            race((0,0,.476),.198,.015,.02,IVORY,LIGHT,24)
            for i in range(8):
                with place(O,roll(tau*i/8)):
                    stud((0,.217,.478),.012)
    for i in range(2):
        with place((-.351,.471+.052*i,.302)):
            cyl(O,(0,.058,0),.117,BRASS,ALLOY,14)
            cyl((0,.056,0),(0,.063,0),.099,"2b7dbb",LENS,14)


LOADS = (cuttings, impeller, survey, bakery, post, optics)
