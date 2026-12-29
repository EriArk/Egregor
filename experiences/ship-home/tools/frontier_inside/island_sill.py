# SPDX-License-Identifier: GPL-3.0-or-later
"""Each island keeps a small living or mineral study beside the round window."""
from joinery_mill import *
from hall.waiting import leaf, flower

BIOMES = ('fen','reed','steppe','prism','ember','orchard','autumn')


def grove(climate):
    # The same crooked trunk carries a willow, an orchard spray or autumn fans.
    wood = '723d33' if climate != 'fen' else '5c3745'
    tube([(0,-.031,0),(-.076,.129,.007),(.033,.318,-.016),
          (.013,.478,-.023),(-.137,.632,-.018)],[.063,.052,.033,.029,.011],wood,WOOD,8)
    for j, (x,y,z) in enumerate(((.298,.264,.028),(-.216,.328,.016),(.241,.481,-.012),
                                 (.07,.58,.061),(-.265,.537,.024),(-.137,.659,-.018))):
        stem = (.016,.453,-.023) if j>=3 else ((.027,.31,-.012) if j>=1 else (-.06,.118,0))
        tip = (x,y,z)
        tube([stem,((stem[0]+x)*.5,y-.103,z-.024),tip],[.023,.016,.008],wood,WOOD,5)
        if climate=='fen':
            for i in range(4):
                direction = 2.399*i
                pos = add(tip,(.134*sin(direction),.039,.069*cos(direction)))
                leaf(tip,direction,.28,.18,choose(['299d80','267873','64cf95']))
                reach = rr(.137,.289)
                tube([tip,pos,add(pos,(.019,-.068,.01)),add(pos,(0,-reach,.019))],
                     [.009,.014,.022,.003],choose(['247a74','4cafa4','2b9f86']),LEAF,4)
                ell(add(pos,(0,-reach+.023,.021)),(.018,.031,.016),'68ffdd',LIT,5,3)
        else:
            for i in range(10):
                a = 2.399*i+.91*j
                if climate=='autumn':
                    # Fan-shaped leaf with notches carved into the rim.
                    with place(tip,yaw(a)),place(O,pitch(.75-i*.14)):
                        m = meshes[LEAF]
                        stem_vertex = m.vertex(O,Y,'71252a',0,0)
                        c = choose(['ec632c','ffaf30','cb3334','fea74f'])
                        last = None
                        for k in range(7):
                            r = .167 if k%2==1 else .123
                            t = (k-3)*.17
                            pt = (r*sin(t),r*.457-.015*abs(k-3),r*cos(t))
                            edge = m.vertex(pt,norm((.36*t,1.,-.3)),c,t,1)
                            if last is not None:
                                m.tri(stem_vertex,last,edge)
                            last = edge
                else:
                    leaf(tip,a,rr(-.62,1.197),rr(.087,.164),choose(['4c933c','96c649','2a7f4d']))
            if j%2==0:
                ell(add(tip,(.038,-.034,.046)),(.053,.062,.052),
                    'ef7539' if climate=='orchard' else 'ffbd52',POT,8,5,.38)
            elif climate=='orchard':
                flower(add(tip,(-.027,.044,.076)),.15*j-.52,.074)


def wetland():
    for j in range(7):
        root = ((j-3)*.067,.0,rr(-.093,-.03))
        with place(root,roll(.159*(3-j))):
            h = .584+.163*cos(3.417*j)
            tube([O,(.009,.184,.0),(-.026,h,0)],.009,'7a993a',LEAF,5)
            turn((-.026,h-.18,0),[(0,.014),(.039,.037),(.172,.036),(.201,.017)],
                 'c2572c' if j%2 else 'f79936',POT,7)
        for i in range(3):
            with place(root,yaw(.951+2.317*i)),place(B=roll(.383+.19*i)):
                village.orchard.frond(rr(.263,.443),choose(['65a343','387340','c5d85e']))
    for s in SIDES:
        flower((s*.109,.118,.112),s*.27,.096)


def stone(climate):
    bright = climate=='prism'
    palette = (['7ebcfa','65e7fa','7e87f8','db8fee'] if bright else
               ['40374b','654452','603248','433c53'] if climate=='ember' else
               ['e79046','cd6e4e','f8ad4e','e36944'])
    for j in range(7):
        x,z = ((j-2)*.103,-.043) if j<5 else ((j-5.5)*.196,.074)
        h = [.363,.622,.786,.497,.277,.223,.293][j]
        c = palette[(j*3)%len(palette)]
        with place((x,-.013,z),roll(-x*(1.12 if bright else .28))),place(B=yaw(.761*j)):
            if bright:
                turn(O,[(0,.071,.53),(.51*h,.072,.86),(.78*h,.068,1.04),(h,.006,1.57)],
                     c,ENAMEL,5)
                turn((0,h*.645,0),[(0,.074),(.018,.073)],CREAM,LIT,5)
            elif climate=='ember':
                turn(O,[(0,.084),(.73*h,.069),(.967*h,.07),(h,.053)],c,PLAIN,6)
                for y in (.59,.897):
                    turn((0,h*y,0),[(0,.071),(.067*h,.071)],'f06627',LIGHT,6)
                turn((0,h,0),[(0,.046),(.043,.029),(.078,.008)],'ffc147',LIT,6)
            else:
                h *= .64
                turn(O,[(0,.091),(.347*h,.083),(.62*h,.048),(.84*h,.067),(.86*h,.113),(h,.084)],c,POT,7)
                turn((0,h*.793,0),[(0,.064),(.038*h,.068)],CREAM,PLAIN,7)
    if climate=='steppe':
        for s in SIDES:
            sprig((s*.183,0,.039),.247,.173)
            for i in range(3):
                with place((s*.236,.0,.06),roll(-s*(.06+i*.161))):
                    h = .486+i*.082
                    cyl(O,(0,h,0),.008,TEAK,WOOD,5)
                    for k in range(6):
                        with place((.019*(-1)**k,h-.164+k*.026,0),roll(.56*(-1)**k)):
                            ell(O,(.021,.054,.018),GOLD,LEAF,5,3)


def pennant():
    # A short wall textile. Its folds and hem are visible in raking light
    # when the pilot turns to inspect one of the bays.
    cyl((-.444,.023,.015),(.444,.023,.015),.026,OAK,WOOD,8)
    for s in SIDES:
        cyl((s*.354,.025,-.076),(s*.354,.025,.046),.039,BRASS,ALLOY,8)
        ell((s*.437,.023,.015),(.046,.041,.04),GOLD,ALLOY,8,4)
        tube([(s*.298,-.824,.034),(s*.298,-.885,.035)],.014,CREAM,CANVAS,5)
        turn((s*.298,-.969,.035),[(0,.033),(.066,.017),(.092,.026)],OCHRE,CANVAS,7)
    for j in range(18):
        a,b = (j-9)*.036,(j-8)*.036
        m = meshes[CANVAS if j in (1,16) else LOCAL]
        def hem(x,margin,colour):
            return m.vertex((x,margin-.806-.286*(1.-abs(x)/.324),.036),Z,colour,x,margin)
        c = CREAM if j in (1,16) else WHITE
        tone = shade(c,.934+.066*cos(2.39*j))
        m.quad(m.vertex((a,.03,.042),Z,tone,a,1),m.vertex((b,.03,.042),Z,tone,b,1),
               hem(b,.056,tone),hem(a,.056,tone))
        m = meshes[CANVAS]
        m.quad(hem(a,.056,GOLD),hem(b,.056,GOLD),hem(b,0,TEAK),hem(a,0,TEAK))
    for j in range(3):
        with place((0,-.173-.235*j,.049),roll(pi/4)):
            w = .115 if j!=1 else .262
            face(O,w,w,CREAM,CANVAS)
            face((0,0,.003),w*.73,w*.73,INK,ENAMEL)
            face((0,0,.006),w*.46,w*.46,GOLD,CANVAS)


def build(climate):
    with place((-.781,.867,-3.784)):
        turn(O,[(0,.243),(.031,.284),(.147,.378),(.17,.372)],WHITE,LOCAL,16,sc=(1.,.547))
        turn(O,[(.119,.36),(.16,.39),(.182,.388)],GOLD,ALLOY,16,sc=(1.,.547))
        turn(O,[(.163,.333),(.187,.34)],TEAL if climate in ('fen','reed') else DARK,POT,16,sc=(1.,.547))
        with place((0,.182,0)):
            if climate in ('prism','steppe','ember'):
                stone(climate)
            elif climate=='reed':
                wetland()
            else:
                grove(climate)
    for s in SIDES:
        with place((-3.663*s,2.378,-1.786),yaw(s*pi*.5)):
            pennant()
