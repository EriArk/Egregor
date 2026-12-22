# SPDX-License-Identifier: GPL-3.0-or-later
"""Two shallow maintenance lockers in the unused outer shutter jambs."""
from math import cos, pi, sin, tau
from foundry import (
    ALLOY, CANVAS, CORD, ENAMEL, LEAF, LIGHT, LIT, O, Y, box, cyl, hoop,
    meshes, norm, pitch, place, roll, rounded, tube, turn, WOOD,
)
from stock import (
    BAND, BRONZE, DARK, INK, IRON, IVORY, LIP, PAPER, RUBBER, SEAL, STEEL,
    TEAL, bezel, button, face, ferrule, grille, line, rim, screw,
)
from shell import sector

HIDE = "733e2a"
CABLE_COLOR = "a34831"


def cabinet():
    # Positive depth faces the walkway. The concave hull is the back
    # of each cabinet; drawer faces stay within 12 cm of the old wall.
    face((0,1.075,.032),(1.409,2.153,.079),INK,ENAMEL,.144,.021)
    face((0,1.418,.062),(1.322,1.263,.036),SEAL,ENAMEL,.101,.016)
    bezel((0,1.067,.095),1.368,2.084,.116,.018,STEEL,ALLOY,5,6)
    for s in (-1,1):
        face((s*.681,1.044,.101),(.067,2.043,.162),DARK,ENAMEL,.029,.017,2)
        for y in (.224,.698,1.189,1.694):
            screw((s*.683,y,.186),.011,LIP)
    for y in (.043,.901,1.476,2.042):
        rounded((0,y,.125),(1.399,.053,.179),IRON,ALLOY,.045,.012,3)
        rounded((0,y+.019,.125),(1.359,.03,.166),DARK,ENAMEL,.04,.012,3)
    for y in (1.431,1.994):
        for x in (-.397,0,.397):
            rounded((x,y,.143),(.286,.021,.064),IVORY,LIGHT,.017,.007,2)
    rounded((0,.945,.121),(1.415,.047,.238),"a56632",WOOD,.049,.014,3)
    box((0,.938,.241),(1.309,.014,.008),BAND,ALLOY,.003)
    for d in (-1,1):
        for i in range(4):
            x=d*.328
            y=.18+.195*i
            face((x,y,.132),(.634,.186,.105),DARK if i==0 else TEAL,
                 ENAMEL,.033,.017,3)
            if i==0:
                grille((x,y,.188),.427,.128,4)
            else:
                for s in (-1,1):
                    button((x+s*.192,y+.021,.186),.022,.013,BRONZE,ALLOY,8)
                    screw((x+s*.248,y-.053,.184),.01,IRON)
                line([(x-.187,y+.022,.183),(x-.187,y+.022,.224),
                      (x+.187,y+.022,.224),(x+.187,y+.022,.183)],
                     .014,STEEL,ALLOY,.019)


def tool_roll():
    with place((.075,1.146,.148),pitch(-.215)):
        face(O,(.729,.306,.037),HIDE,CANVAS,.037,.014,4)
        bezel((0,0,.021),.69,.273,.027,.004,"d69b60",CANVAS,4,5)
        for i in range(7):
            x=(i-3)*.085
            h=.213-.012*i
            r=.032-.0019*i
            with place((x,-.112+h*.5,.036),roll((i-3)*.038)):
                face(O,(.022,h,.018),STEEL,ALLOY,.011,.006,2)
                rim((0,-h*.5,.006),r*.68,r*.26,STEEL,ALLOY,10,5)
                points=[(r*cos(t),r*sin(t)+h*.5,.006)
                        for t in [pi*(.765+j*.149) for j in range(11)]]
                tube(points,r*.28,LIP,ALLOY,5)
                face((0,-.008,.011),(.006,.091,.004),IRON,ALLOY,.002,.001,1)
        face((0,-.031,.059),(.653,.061,.013),"934924",CANVAS,.014,.005,2)
        for i in range(8):
            x=(i-3.5)*.085
            box((x,-.028,.067),(.011,.059,.004),BRONZE,ALLOY,.002)
            screw((x,-.029,.069),.006,LIP)


def cloth():
    # A ribbed dish towel folds naturally over the counter edge.
    path=[(.975,.101),(.979,.151),(.977,.195),(.975,.218),(.971,.235),
          (.956,.246),(.927,.25),(.821,.251),(.795,.249),(.778,.251),
          (.766,.249),(.741,.252)]
    stations=[]
    for i,(y,z) in enumerate(path):
        points=[]
        for j in range(15):
            u=j/14.
            k = sin(u*13.)+.392*sin(u*23.+.3*i)
            x=(u-.5)*.219-.038*i/11
            pos=(x,y+.008*k*(1.-i/11),z+.009*k*(i/11))
            points.append(pos)
        stations.append(points)
    f=meshes[CANVAS]
    for i in range(len(path)-1):
        c="ae3b2e" if i in (7,9) else "e6dabe"
        for j in range(14):
            ids=[]
            for row,col in ((i,j),(i,j+1),(i+1,j+1),(i+1,j)):
                y0,z0=path[max(0,row-1)]
                y1,z1=path[min(len(path)-1,row+1)]
                n=norm((.079*sin(col),z1-z0,y0-y1))
                ids.append(f.vertex(stations[row][col],n,c,col*.012,row*.014))
            f.quad(*ids)
    for ix in (0,-1):
        tube([row[ix] for row in stations],.003,"ac9881",CANVAS,5)


def manuals(start):
    colors=("a46b42","335c59","af4936","975c38","c7955f","335a65","bd9049")
    x=start
    for i,tone in enumerate(colors):
        h=.28+.051*cos(2.14*i)
        w=.043+.014*sin(.73*i+.31)
        with place((x,1.508,.134),roll(-.046 if i<4 else -.067)):
            rounded((0,h*.5,0),(w,h,.128),tone,CANVAS,.013,.005,2)
            box((0,h*.785,.064),(w*.72,.029,.008),PAPER,ENAMEL,.003)
            for y in (.026,.054,h-.021):
                box((0,y,.062),(w*.87,.005,.007),BAND,ALLOY,.002)
        x+=w+.009


def creeper():
    # A propagation cutting kept beside the manuals. Folded two-tone leaves.
    turn(O,[(0,.049),(.024,.059),(.119,.061),(.124,.069),
            (.14,.071),(.151,.068)],"9b4c2f",ENAMEL,14)
    cyl((0,.151,0),(0,.154,0),.058,"34201a",ENAMEL,12)
    for j in range(3):
        points=[]
        for i in range(15):
            u=i/14.
            x=.151*sin(u*2.9+j*1.6)+u*.049
            y=.13+.111*sin(4.321*u)-u*u*(.334+.071*j)
            z=.013+min(.136,u*.391)
            points.append((x,y,z))
        tube([(0,.137,0)]+points,.004,"526830",CORD,5)
        for i,p in enumerate(points):
            width=.032+.006*cos(j+i)
            length=.073+.026*sin(j+i*2.71)
            tint=("6d9a3d","495e23","788631","62943c","a0a857")[(i+2*j)%5]
            with place(p,roll((.63+.376*sin(i))*(1 if i%2 else -1))):
                root=(0,.01,0)
                tip=(.008,-length,.021)
                middle=(0,-length*.42,.01)
                for s in (-1,1):
                    perimeter=[root,(s*width*.61,.013,.003),
                               (s*width,-length*.22,.012),(s*width*.8,-length*.6,.021),tip]
                    m=meshes[LEAF]
                    centre=m.vertex(middle,norm((s*.11,-.1,1)),tint,0,0)
                    verts=[m.vertex(v,norm((s*.37,.36,1)),tint,v[0],v[1]) for v in perimeter]
                    for k in range(4):m.tri(centre,verts[k],verts[k+1])
                if i%3==1:tube([root,middle,tip],.002,"b5b765",LEAF,4)


def utility_case(x,y,w,h,color):
    with place((x,y,.14)):
        face((0,h*.5,0),(w,h,.116),color,ENAMEL,.034,.019,3)
        face((0,h*.81,.006),(w+.006,.012,.118),IRON,ALLOY,.006,.004,1)
        for s in (-1,1):
            x0=s*w*.342
            box((x0,h*.493,.061),(.016,h-.008,.015),IRON,ALLOY,.004)
            face((x0,h*.797,.066),(.041,.056,.019),BRONZE,ALLOY,.009,.007,2)
        line([(-.051,h*.642,.048),(-.051,h*.642,.089),
              (.051,h*.642,.089),(.051,h*.642,.048)],.009,STEEL,ALLOY,.016,6)
        if w>.365:
            for s in (-1,1):screw((s*w*.39,.025,.062),.008,BAND)


def meter():
    with place((.161,1.144,.149),pitch(-.129)):
        face(O,(.491,.33,.097),"71543f",ENAMEL,.032,.016,3)
        face((-.077,.004,.046),(.289,.243,.037),STEEL,ALLOY,.029,.013,3)
        face((-.077,.004,.064),(.248,.196,.015),DARK,ENAMEL,.031,.006,3)
        for i in range(6):
            box((-.18+.041*i,0,.071),(.002,.159,.003),TEAL,ENAMEL,0)
        for i in range(5):
            box((-.077,.039*(i-2),.071),(.209,.002,.003),TEAL,ENAMEL,0)
        points=[]
        for j in range(32):
            x=j/31.
            y=.024*sin(x*tau*3.)+.013*sin(x*tau*7.)+.017*cos(x*tau*4)
            points.append((-.179+.204*x,y,.076))
        tube(points,.004,"75ef9c",LIT,5)
        for i in range(2):
            for j in range(3):
                with place((.114+.076*i,.091-j*.091,.051)):
                    button(O,.032,.017,IRON,ALLOY,12)
                    button((0,0,.014),.024,.022,DARK,ENAMEL,10)
                    with place((0,0,.036),roll(.68*i-.54*j)):
                        box((0,.012,0),(.006,.018,.003),PAPER,ENAMEL,0)
        for s in (-1,1):
            for t in (-1,1):screw((.221*s,.143*t,.049),.007,STEEL)
    with place((-.288,.972,.151)):
        turn(O,[(0,.047),(.012,.056),(.145,.057),(.15,.053)],PAPER,ENAMEL,16)
        cyl((0,.149,0),(0,.152,0),.049,"35271d",ENAMEL,16)
        hoop((0,.152,0),.054,.007,TEAL,ENAMEL,16,5)
        rim((-.057,.083,0),.038,.009,PAPER,ENAMEL,12)
        for x in (-.018,.018):box((x,.064,.056),(.013,.052,.003),TEAL,ENAMEL,.001)
    # Coiled lead just behind the scope.
    for i in range(6):
        rim((.493,1.141,.118+i*.014),.112,.008,RUBBER,CORD,18,5)


def workshop():
    for s in (-1,1):
        with sector(s*124.43*pi/180,6.288):
            cabinet()
            if s<0:
                tool_roll()
                with place((-.364,0,0)):cloth()
                with place((-.419,1.507,.133)):creeper()
                manuals(-.173)
                utility_case(.421,1.507,.345,.224,"754c34")
                for j in range(3):
                    x=.467+.068*j
                    h=.175+.028*sin(j)
                    cyl((x,.972,.133),(x,.972+h,.133),.031,STEEL,ALLOY,10)
                    ferrule((x,.973+h,.133),Y,.033,.037,TEAL,10)
            else:
                meter()
                utility_case(-.419,1.507,.389,.282,"a18767")
                utility_case(-.031,1.507,.333,.286,TEAL)
                utility_case(.384,1.507,.442,.216,"873627")
                for x in (-.531,-.466):
                    cyl((x,.972,.142),(x,1.145,.142),.031,STEEL,ALLOY,10)
                    ferrule((x,1.162,.142),Y,.032,.04,CABLE_COLOR,10)
