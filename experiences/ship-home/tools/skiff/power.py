# SPDX-License-Identifier: GPL-3.0-or-later
"""Pressure glass, watch stations, attitude pods and axial bells."""
from rib import *


def plume(p,axis,r,length,hue,kind):
    # UV.y is travel down the plume. The shader decays to transparent at
    # the end. Endpoints are actual maximum reach, including full braking.
    with f.place(p,f.basis(axis)):
        m = f.meshes[kind]
        prev = []
        for t,w in ((0,.81),(.22,.74),(.56,.51),(1.,.05)):
            row = []
            for j in range(13):
                a = tau*j/12
                v = (r*w*cos(a),t*length,r*w*sin(a))
                row.append(m.vertex(v,(cos(a),.13,sin(a)),hue,j/12,t))
            if prev:
                m.connect(prev,row)
            prev = row


def bell(p,r,lining,plasma):
    # p is the rear lip of the ceramic nozzle. The face is inset. Five
    # annular seams alternate enamel, copper and the clear heat shield.
    with f.place(p,tuple(f.scale(v,r) for v in f.pitch(pi/2))):
        f.turn(f.O,[(-1.73,.63),(-1.55,1.029),(-1.34,1.06),(-.94,1.03),
                    (-.72,.901),(-.44,.704)],lining,ENAMEL,20)
        f.turn(f.O,[(-.643,.762),(-.41,.747),(-.24,.831),(-.047,.929),
                    (.0,.901),(-.034,.788),(-.44,.49)],SEAM,IRON,22)
        for y,d,w,c,m in ((-1.357,1.065,.042,SILVER,IRON),(-1.102,1.046,.056,plasma,DRIVE),
                          (-.832,.971,.039,COPPER,BRASS),(-.408,.736,.047,BELL,BRASS),
                          (-.076,.917,.052,COPPER,BRASS)):
            f.hoop((0,y,0),d,w,c,m,20,5)
        for i in range(12):
            with f.place(f.O,f.yaw(i*tau/12)):
                rail([(.672,-.426,0),(.762,-.228,0),(.828,-.071,0)],
                     .043,BRONZE,BRASS,5)
                f.box((.99,-1.365,0),(.155,.482,.128),SALT,CERAMIC,.036)
        f.turn((0,-.38,0),[(0,.56),(.128,.657),(.181,.52)],plasma,DRIVE,20)
        f.hoop((0,-.163,0),.651,.039,WHITE,DRIVE,18,6)
    plume(f.madd(p,f.Z,-.16*r),f.Z,r*.897,min(.86,6.403-p[2]+.16*r),plasma,EXHAUST)


def jet(p,axis,r,brake=False):
    with f.place(p,f.basis(axis)):
        f.turn(f.O,[(-.29,r*.841),(-.17,r*.889),(-.129,r),(-.038,r),
                   (0.,r*.952),(.0,r*.75),(-.068,r*.61)],SEAM,IRON,12)
        f.hoop((0,-.084,0),r,.018,COPPER,BRASS,12,4)
        f.hoop((0,-.023,0),r*.899,.017,SILVER,IRON,12,4)
        disc((0,-.057,0),f.Y,r*.629,.026,AMBER if brake else AQUA,BRAKE,12)
    plume(f.madd(p,axis,-.045),axis,.824*r,r*(2.87 if brake else 1.913),
          AMBER if brake else AQUA,BRAKE_JET if brake else TRIM_JET)


def signal(p,s,group=0):
    # True port and starboard lenses, eyebrow and rubber bezel.
    axis = (s,0,0)
    disc(f.madd(p,axis,-.078),axis,.125,.098,SEAM,group+IRON,10)
    f.ell(f.madd(p,axis,.017),(.072,.098,.098),SCARLET if s<0 else AQUA,
          group+LIGHT if group else RUNNING+LIGHT,10,4,.26)
    ring(p,axis,.113,.018,SALT,group+CERAMIC,10,4)


def cockpit(p,scale=1.):
    """Twin seatbacks and two low instrument binnacles behind real glazing."""
    with f.place(p,tuple(f.scale(v,scale) for v in (f.X,f.Y,f.Z))):
        f.rounded((0,0,.06),(1.928,.107,1.317),GUN,IRON,.205,.053,3)
        for s in SIDES:
            cx = s*.438
            disc((cx,.042,.252),f.Y,.114,.285,STEEL,IRON,9)
            f.rounded((cx,.312,.21),(.574,.135,.556),INK,RUBBER,.116,.046,2)
            with f.place((cx,.593,.499),f.pitch(.162)):
                f.box(f.O,(.54,.663,.178),TEAL,ENAMEL,.064)
                f.box((0,.292,-.022),(.459,.226,.185),OCHRE,RUBBER,.079)
                f.box((0,.016,-.094),(.434,.39,.092),GUN,RUBBER,.036)
            f.box((cx,.268,-.438),(.65,.493,.26),SEAM,IRON,.088)
            with f.place((cx,.536,-.438),f.pitch(-.26)):
                f.box(f.O,(.68,.143,.327),GUN,IRON,.035)
                f.box((0,.08,0),(.404,.021,.201),AQUA,LIGHT,.006)
                for j in range(3):
                    disc((s*.265,.067,(j-1)*.083),f.Y,.031,.018,AMBER if j==2 else RED,LIGHT,6)
            rail([(cx,.5,-.387),(cx,.571,-.261),(cx,.711,-.245)],.025,STEEL,IRON)
            f.box((cx,.708,-.242),(.271,.041,.086),BELL,BRASS,.013)


def windshield(base,roof,height,metal,cap,struts):
    """Convex stepped cabin. The pane surfaces occupy a single glass pass."""
    rings = []
    for coords,y,r,color in ((base,0.,.072,metal),(roof,height,.064,cap)):
        row=[(x,y,z) for x,z in coords]
        rings.append(row)
        rail(row,r,color,CERAMIC,8,True)
        if y:
            shield(row,cap,ENAMEL,(0,.099,0),BRONZE,BRASS)
        else:
            shield(row,metal,ENAMEL,(0,-.154,0),GUN,IRON)
    m = f.meshes[CANOPY]
    for j in range(len(base)):
        a,b = rings[0][j-1],rings[0][j]
        d,c = rings[1][j-1],rings[1][j]
        n = f.norm(f.cross(f.sub(c,b),f.sub(b,a)))
        if f.dot(n,(a[0]+b[0],.0,a[2]+b[2]))<0:
            n = f.scale(n,-1)
        ii = [m.vertex(p,n,"3696a7",u,v) for u,v,p in ((0,0,a),(1,0,b),(1,1,c),(0,1,d))]
        m.quad(*ii)
        f.cyl(b,c,.042 if j in struts else .026,metal,CERAMIC,7)
        if j in struts:
            f.cyl(f.mix(b,c,.815),c,.068,COPPER,BRASS,8)
        if j in (0,1,2):
            rail([f.mix(b,c,.868),f.mix(a,d,.868)],.017,BELL,BRASS,5)


def glass_bell(p,r,depth):
    # Inward deck with a spun oval dome, sonar hoop and stiffener ribs.
    with f.place(p,f.pitch(-pi/2)):
        f.turn(f.O,[(.0,r),(.20,r*.984),(.49*depth,r*.892),(.81*depth,r*.631),
                    (.974*depth,r*.321),(depth,.031)],"489ea4",CANOPY,28,sc=(1.,.904))
        for t,rad,w in ((0,1.,.103),(.204/depth,.977,.036),(.812,.633,.033)):
            rim=[(r*rad*cos(i*tau/28),t*depth,.904*r*rad*sin(i*tau/28)) for i in range(28)]
            rail(rim,w,BELL if t else SALT,BRASS if t else CERAMIC,7,True)
        for j in range(8):
            a = tau*j/8.+pi/8
            curve=[(r*radius*cos(a),d*depth,.904*r*radius*sin(a))
                   for d,radius in ((0,1.),(.2/depth,.984),(.49,.892),(.812,.631))]
            rail(curve,.035,SILVER,IRON)
