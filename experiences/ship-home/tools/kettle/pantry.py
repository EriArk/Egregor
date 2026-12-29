# SPDX-License-Identifier: GPL-3.0-or-later
"""Twenty-one kitchen-garden cuttings. Positive local X follows the shelf."""
from math import pi, tau, cos, sin
from pathlib import Path
import sys

from pottery import (f, band, ellipse, pin, tint, leaf, flower, PALETTES, SIGNS,
                     BRASS, LACQUER, LEAF, RUSH, CLAY, LINEN, FRUIT, BREAD, SIGNATURE,
                     FRUIT_TRAY, HONEY, CREAM, BRONZE, MILK, BARK, MOSS, GREEN, PALE, OAK,
                     DARK, ROPE)

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import harvest

# The seven rows follow plaza/recipe.gd. Use fruit profiles, cuts,
# folds and veins to distinguish them even in shadow.
MIX = {
    "orchard": ("Pear and honey", "Blossom leaves", "Redcurrant"),
    "autumn": ("Baked apple", "Maple shoots", "Rose hips"),
    "reed": ("Melon slices", "Reed mint", "Water cherries"),
    "prism": ("Glassfruit", "Silver basil", "Blue starberries"),
    "fen": ("Marsh plum", "Sweet flag", "Cloudberries"),
    "steppe": ("Wild apricot", "Feather grass", "Sea buckthorn"),
    "ember": ("Roasted fig", "Copper thyme", "Cinderberries")
}


def stem(top, blades=True, lean=1.):
    joint = f.add(top,(-.097*lean,.23,-.045))
    harvest.twig(f.madd(top,f.Y,-.095),joint,f.add(top,(.082*lean,.535,-.14)),
                 .071,BARK,LEAF)
    if blades:
        harvest.blade(joint,f.add(top,(.84*lean,.37,.16)),.246,GREEN,LEAF)


def crescent():
    # One continuous slice from the striped outer skin over the pale rind
    # to the scooped centre. The two short end faces close the cut.
    mesh = f.meshes[FRUIT]
    phase, ripeness = f.rr(-.5,.5), f.rr(.12,.32)
    flesh = tint("ff8c42","f44c36",ripeness)
    last = []
    for j in range(15):
        t = j/7.-1.
        a = t*1.35
        x,y = 1.27*sin(a), .42-1.27*cos(a)
        rim = .255+.29*t*t
        normal = (sin(a),-cos(a),0.)
        rind = tint("24834f","71b648",.5+.5*cos(17.*a+phase))
        row = []
        for sign in (-1,1):
            face = (0.,0.,sign)
            edge = [(0.,.146,rind,normal),(.067,.179,"8cd255",face),
                    (.147,.18,"ffefac",face),(.21,.18,"ffbc67",face),
                    (rim-y-.055,.18,flesh,face),(rim-y,.141,"ffe182",f.Y)]
            for height,depth,ink,n in (edge if sign<0 else reversed(edge)):
                row.append(mesh.vertex((x,y+height,sign*depth),n,ink,t,depth))
            if j in (4,6,8,10):
                with f.place((x,rim-.228-.063*(j%3),sign*.177),f.roll(-.44*a)):
                    f.ell(f.O,(.045,.089,.023),BARK,BREAD,5,3)
        row.append(row[0])
        if last:
            mesh.connect(last,row)
        if j in (0,14):
            end = mesh.vertex((x,.5*(rim+y),0.),(t,0.,0.),"ffb263",t,0.)
            for k in range(len(row)-1):
                mesh.tri(end,row[k],row[k+1])
        last = row


# Shared by the full fruit and the preserves in the condiment cups.
FRUITS = {
    "orchard": (harvest.PEAR,(.96,1.04,.89),"f38b39"),
    "autumn": (harvest.APPLE,(.99,.855,.955),"a51d34"),
    "reed": (harvest.CITRUS,(1.,.92,.95),"fe7443"),
    "prism": (harvest.GLASS,(1.,1.07,1.),"9681ff"),
    "fen": (harvest.PLUM,(.87,1.08,.914),"62287a"),
    "steppe": (harvest.APRICOT,(.955,.91,.89),"e85432"),
    "ember": (harvest.FIG,(.946,1.06,.94),"b55775")
}


def fruit(kind, show=True, phase=0.):
    if kind=="reed":
        crescent()
        return
    form,radii,blush = FRUITS[kind]
    col = PALETTES[kind].fruit
    if kind in ("orchard","prism","ember"):
        # Use the two former lathe UV draws for ripening, keeping the
        # downstream woven baskets and painted ceramics on the same seed.
        phase += f.rr(-.42,.42)
        col = tint(col,blush,f.rr(.0,.14))
    cut = ()
    center = f.O
    if show and kind in ("steppe","ember"):
        center = (0.,0.,.334)
        if kind=="steppe":
            cut = ((1.,col),(.92,"ffd878"),(.52,"ffac34"),(.39,"c9571c"))
        else:
            cut = ((1.,col),(.92,"ffcc99"),(.75,"ffbf80"),(.68,"ee4358"),(.3,"ae2547"))
    sides = 6 if kind=="prism" else 9 if cut else 16 if show else 12
    skin = harvest.body(form,center,radii,col,FRUIT,sides,phase=phase,blush=blush,cut=cut)
    if kind=="orchard":
        stem(skin.stalk,show)
        harvest.calyx(skin.stalk,.239,.078,MOSS,LEAF)
        if show:
            # A few lenticels across the sunny cheek.
            for i,j in ((2,3),(3,4),(3,6),(4,5)):
                f.ell(skin.rings[i][j],(.038,.044,.029),"ffde7e",BREAD,5,3)
    elif kind=="autumn":
        stem(skin.stalk,False)
        if show:
            # Maple glaze follows the shoulders, then runs down the ribs.
            for j in range(0,sides,4):
                trail = [row[j] for row in reversed(skin.rings[4:])]
                f.tube(trail,[.049,.076,.052,.043,.012],HONEY,BREAD,5)
            harvest.calyx(f.madd(skin.stalk,f.Y,.093),.462,.206,BRONZE,BREAD,7)
    elif kind=="prism":
        for j in range(6):
            f.tube([row[j] for row in skin.rings],[.009,.043,.062,.034,.013],
                   "c2fff9" if j%2 else "ad92ff",FRUIT,4)
        stem(skin.stalk,show,-1.)
    elif kind=="fen":
        stem(skin.stalk,show,-1.)
        harvest.calyx(skin.stalk,.283,.154,"789047",LEAF)
    elif kind=="steppe":
        if show:
            # Exposed stone and its raised central ridge.
            pit = (.013,-.034,.468)
            harvest.body(harvest.DROP,pit,(.348,.479,.137),"a45632",BREAD,9,
                         blush="e29343")
            f.tube([(-.012,-.415,.5),(.0,-.22,.598),(.02,.065,.593),(.04,.28,.531)],
                   [.017,.036,.03,.01],"de8842",BREAD,4)
        else:
            stem(skin.stalk,False)
    elif show:
        for j in range(10):
            a = tau*j/10.
            with f.place((.371*cos(a),.454*sin(a)-.126,.413),f.roll(a)):
                f.ell(f.O,(.081,.041,.044),MILK,BREAD,5,3)
    else:
        harvest.calyx(skin.stalk,.29,-.157,MOSS,LEAF)


def shoot(kind, width, height, show=True):
    col = PALETTES[kind].shoot
    w,h = width,height
    axis = (0,.28,1.)
    tip = (w*.18,h,0)
    elbow = (-w*.13,h*.48,0)
    f.tube([f.O,elbow,tip],[w*.048,w*.033,w*.015],MOSS,LEAF,5)

    def node(t):
        return f.mix(f.O,elbow,t/.48) if t<=.48 else f.mix(elbow,tip,(t-.48)/.52)

    if kind == "autumn":
        for s in (-1.,-.5,0.,.5,1.):
            leaf(node(.32),(w*s*1.09,h*(1.-.40*abs(s)),.05*w),
                 w*.295,tint(col,HONEY,abs(s)*.63),axis=f.X,arch=.07,vein=show)
        return
    if kind == "fen":
        for i in (-1,0,1):
            leaf(f.O,(i*w*.85,h*(.89-.19*i),.24*w*i),w*.17,
                 tint(col,MOSS,abs(i)*.4),arch=.12,axis=f.X,vein=show)
        f.ell((.09*w,h*.823,.11*w),(.13*w,.19*h,.13*w),MILK,LEAF,6,4,.32)
        return
    if kind == "steppe":
        for i in range(8):
            s = 1 if i%2 else -1
            low = node(.51+i*.05)
            leaf(low,(w*(.58*s+.1),low[1]+h*.205,.09*w),.12*w,
                 tint(col,MILK,i/10.),axis=f.X,arch=.04)
        leaf(f.O,(-.68*w,.73*h,0),.095*w,"bdaf4f",axis=f.X)
        return
    count = 5 if kind == "ember" else 3
    for i in range(count):
        t = .15+.65*i/count
        for side in (-1,1):
            root = node(t)
            end = (w*side*(1.02-.4*t),h*(t+.263),w*(.21*side+.15))
            tone = tint(col, PALE if kind!="ember" else "ffba6a", t*.56)
            if kind in ("ember","prism"):
                delta = f.sub(end,root)
                with f.place(f.mix(root,end,.49),f.basis(delta)):
                    f.ell(f.O,(w*(.18 if kind=="ember" else .326),.51*f.length(delta),
                               w*.11),tone,LEAF,7,3,.38)
            else:
                leaf(root,end,w*(.24 if kind=="reed" else .355),tone,
                     axis=axis,arch=.16,vein=show)
    if kind=="orchard":
        with f.place(tip, f.pitch(1.003)):
            flower(f.O,.54*w,"ffb4be",HONEY,5)
    elif kind=="prism":
        leaf(node(.68),(0,1.1*h,0),.31*w,"bce8de",axis=f.X,vein=show)
    elif kind=="reed":
        leaf(node(.61),(.21*w,1.14*h,.14*w),.258*w,PALE,axis=f.X,vein=show)


BERRIES = {
    "orchard": (harvest.CURRANT,(1.,.97,1.),"fb7968"),
    "autumn": (harvest.HIP,(.82,1.16,.82),"ff9c48"),
    "reed": (harvest.CHERRY,(1.,.96,.95),"ad1c47"),
    "prism": (harvest.CITRUS,(1.,.88,1.),"9cbdfc"),
    "fen": (harvest.CURRANT,(.78,.84,.78),"ffc44a"),
    "steppe": (harvest.PLUM,(.866,1.062,.817),"ffcb4d"),
    "ember": (harvest.DROP,(.982,1.163,.927),"f57235")
}


def preserve(kind, berry_jar, p, phase):
    # A small, partly submerged piece. Keep its family's shoulder and dye.
    form,_,blush = (BERRIES if berry_jar else FRUITS)[kind]
    ware = PALETTES[kind]
    harvest.body(form,p,(.017,.012,.018),ware.berry if berry_jar else ware.fruit,
                 FRUIT,6,compact=True,phase=phase,blush=blush)


def berry(kind, show, phase):
    form,radii,blush = BERRIES[kind]
    col = PALETTES[kind].berry
    if kind=="ember":
        phase += f.rr(-.65,.65)
        col = tint(col,blush,f.rr(.0,.16))
    sides = 10 if kind=="reed" else 8 if show else 7
    skin = harvest.body(form,f.O,radii,col,FRUIT,sides,compact=kind!="reed",
                        phase=phase,blush=blush)
    top = skin.stalk
    if kind=="autumn":
        harvest.calyx(top,.537,.57,BARK,LEAF,5)
        f.ell(top,(.328,.149,.327),DARK,LEAF,6,3)
    elif kind=="prism":
        with f.place((0,.62,.56),f.pitch(.82)):
            harvest.calyx(f.O,.72,-.103,"96f7e3",LEAF)
            f.ell((0,.024,0),(.138,.1,.138),CREAM,FRUIT,5,3)
    elif kind=="fen":
        # The golden berry is a cluster of individually ripened drupelets.
        for i in range(9 if show else 6):
            t = (i+.5)/(9 if show else 6)
            a = 2.4*i+.21*phase
            q = (.71*sin(a)*sin(t*pi),.71*cos(t*pi),.71*cos(a)*sin(t*pi))
            f.ell(q,(.462,.474,.462),tint(col,"ffce59",.67*(1.-t)),FRUIT,6,3,.34)
    elif kind=="ember":
        harvest.calyx(f.madd(top,f.Y,-.129),.248,.191,HONEY,FRUIT,4)
    elif show:
        if kind=="reed":
            harvest.calyx(top,.412,.234,MOSS,LEAF)
        else:
            harvest.calyx(f.madd(top,f.Y,-.056),.251,.151,DARK,LEAF,4)
    return f.mix(top,f.O,.17)


def bunch(kind, r, show=True):
    if kind=="reed":
        joint = (0,2.66*r,-.48*r)
        for s in (-1,1):
            center = (s*r*.92,0,0)
            with f.place(center,tuple(f.scale(a,r) for a in (f.X,f.Y,f.Z))):
                socket = berry(kind,show,s*.46)
            harvest.twig(f.madd(center,socket,r),(.49*r*s,2.*r,-.27*r),joint,
                         .078*r,MOSS,LEAF)
    else:
        count = 6 if kind in ("orchard","steppe") else 3
        joint = (0,2.08*r,0)
        harvest.twig(f.O,joint,(.716*r,2.95*r,-.5*r),r*.093,MOSS,LEAF)
        for i in range(count):
            a = 2.38*i
            center = (r*.984*cos(a),r*(i*.496-.476),r*.84*sin(a))
            size = r*(1.-.039*i)
            with f.place(center,tuple(f.scale(v,size) for v in (f.X,f.Y,f.Z))):
                socket = berry(kind,show and i<4,a)
            tip = f.madd(center,socket,size)
            start = f.scale(joint,min(1.,.32+i*.231))
            harvest.twig(start,f.madd(f.mix(start,tip,.52),f.Y,.138*r),tip,
                         .083*r,MOSS,LEAF,compact=True)
    if show:
        harvest.blade(joint,(2.04*r,2.62*r,.25*r),.58*r,GREEN,LEAF)


def sample(kind, choice, p, size, angle=0., show=True):
    """The identical ingredient turns up on its tasting plate and supper."""
    with f.place(p, f.yaw(angle)):
        if choice==0:
            with f.place(f.O,tuple(f.scale(v,size) for v in (f.X,f.Y,f.Z))):
                fruit(kind,show,angle*2.37)
        elif choice==1:
            shoot(kind,size,size*2.255,show)
        else:
            bunch(kind,size*.68,show)


def basket(kind, choice):
    ware = PALETTES[kind]
    accent = SIGNS[choice]
    role = FRUIT_TRAY+16*choice
    # Over-under willow, sewn braid round the rim. Back handle stays
    # behind the contents so the three ingredients read at shelf distance.
    f.turn(f.O,[(0,.187,.39),(.023,.208,.56),(.127,.266,.81),(.152,.261),
                (.157,.24),(.106,.226,.52)],OAK,RUSH,22,sc=(1.,.648))
    for i in range(4):
        y = .03+.032*i
        r = .213+i*.0165
        pts = [(r*cos(j*tau/40),y+.004*(-1)**(j+i),r*.65*sin(j*tau/40)) for j in range(41)]
        f.tube(pts,.009,ROPE if i%2==0 else "d59047",RUSH,5,closed=True)
    for j in range(20):
        a = j*tau/20
        f.tube([(.205*cos(a),.013,.133*sin(a)),(.267*cos(a),.141,.173*sin(a))],
               .0085,"ffcc75" if j%2 else "cd813f",RUSH,5)
    ellipse((0,.15,0),.263,.015,ROPE,RUSH,26,.65,6)
    ellipse((0,.119,0),.257,.009,ware.lip,LACQUER,22,.65,5)
    band((0,.1,0),.25,.041,ware.cloth,LINEN,16,.62)
    # The greens lie on cloth. A second, low fan tidies the cut stems
    # and makes the bed readable obliquely, under the upright shoots.
    if choice==1:
        for j in range(12):
            a = tau*j/12.
            root = (.045*cos(a),.134,.024*sin(a))
            end = (.223*cos(a),.19+.036*cos(3.2*j),.132*sin(a))
            leaf(root,end,.052,tint(ware.shoot,MOSS,.15+.36*(j%3)/2),
                 axis=(sin(a),0,-cos(a)),arch=.13,vein=j%2==0)
    else:
        for j in range(7):
            a = tau*j/7.
            leaf((.122*cos(a),.134,.063*sin(a)),
                 (.229*cos(a),.178+.035*(j%2),.138*sin(a)),
                 .039,tint(GREEN,MOSS,(j%3)*.39),axis=(sin(a),0,-cos(a)))
    rise = (.239,.315,.218)[choice]
    for s in (-1,1):
        arc = [(.258*cos(j*pi/20),.134+rise*sin(j*pi/20),
                -.094*sin(j*pi/20)+s*.006*cos(j*2.3)) for j in range(21)]
        f.tube(arc,.009,"efaa59" if s==1 else "f7d081",RUSH,5)
    # A punched seal hangs over the front braid.
    y = .108
    pin((0,y,.165),.06,BRONZE,BRASS,16,.016)
    pin((0,y,.181),.051,accent,role+SIGNATURE,16,.005)
    if choice==0:
        f.ell((0,y-.004,.189),(.024,.026,.006),CREAM,CLAY,9,4)
        leaf((0,y+.021,.192),(.028,y+.034,.193),.006,CREAM,axis=f.Y)
    elif choice==1:
        for s in (-1,1):
            leaf((0,y-.028,.192),(.032*s,y+.024,.196),.013,CREAM,axis=f.X)
    else:
        for dx,dy in ((-.015,.011),(.015,.011),(0,-.014)):
            pin((dx,y+dy,.188),.013,CREAM,CLAY,8)
    if choice==0:
        for j,(x,y,z) in enumerate(((-.155,.18,-.017),(-.037,.172,.075),
                                      (.114,.18,.045),(.084,.191,-.068),(-.055,.27,-.018))):
            sample(kind,0,(x,y,z),.073 if j!=4 else .08,.42*sin(j*4),j!=3)
        if kind=="orchard":
            f.turn((.18,.163,.036),[(0,.036),(.012,.044),(.073,.046),(.079,.035)],
                   HONEY,FRUIT,11)
            f.hoop((.18,.243,.036),.035,.006,CREAM,CLAY,11,4)
            f.cyl((.168,.231,.034),(.21,.35,.02),.007,BARK,BRASS,6)
            for j in range(4):
                f.ell((.21,.336+j*.008,.02),(.022,.005,.021),ROPE,RUSH,7,3)
    elif choice==1:
        for j in range(6):
            p = ((j-2.5)*.063,.132,.045*cos(4*j))
            with f.place(p,f.roll((2.5-j)*.105)):
                sample(kind,1,f.O,.09+.027*sin(j*1.19+1.)**2,.7*cos(j*2.),j%2==0)
    else:
        for i in range(6):
            x,z = (-.163+.113*(i%4),.045) if i<4 else ((i-4.5)*.163,-.049)
            sample(kind,2,(x,.177,.018+z),.051,.4*cos(i*1.52),i<4)
        sample(kind,2,(0,.239,0),.057,.7)
