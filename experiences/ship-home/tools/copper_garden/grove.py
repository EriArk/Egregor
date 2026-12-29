# SPDX-License-Identifier: GPL-3.0-or-later
"""The rootstock stays put. Dormant limbs, a flush of blossom and fruit
grow about the same attachment points on seven local grafts."""
from pathlib import Path
import sys

from atelier import *
from botanics import blade as orchard_blade

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import harvest

KINDS=("orchard","autumn","fen","reed","prism","ember","steppe")


def tuft(a,b,width,hue,mat=CANOPY,curl=.06):
    # Opposed faces of a leaf meet at a bright, raised midrib.
    bend=mix(a,b,.49)
    side=norm(cross(sub(b,a),Y))
    k=madd(bend,Y,curl)
    m=meshes[mat]
    for sign in SIDES:
        edge=madd(k,side,sign*width)
        edge=madd(edge,Y,-.39*width)
        n=norm(cross(sub(edge,a),sub(b,a)))
        if n[1]<0:
            n=scale(n,-1)
        m.quad(*[m.vertex(p,n,shade(hue,f),0.,0.)
                 for p,f in ((edge,.83),(b,1.09),(k,1.16),(a,.59))])


def flower(p,r,hue=WHITE,n=5,root=None):
    # Five concave petals and a pollen centre. The bracts outside are
    # attached to this same twig even when the flower is still a bud.
    m=meshes[PETALS]
    with sprout(p if root is None else root,PETALS):
        for j in range(n):
            a=tau*j/n
            v=(cos(a),0,sin(a))
            q=madd(p,v,r*.742)
            edge=madd(q,Y,r*.417)
            side=scale(cross(Y,v),r*.45)
            normal=norm(madd(Y,v,-.58))
            m.quad(*[m.vertex(at,normal,shade(hue,f),0.,0.) for at,f in (
                (p,.618),(add(edge,side),.91),(madd(madd(p,v,r*1.072),Y,r*.842),1.168),(sub(edge,side),.97))])
        sphere8(madd(p,Y,.17*r),.349*r,.496*r,SULPHUR,PETALS,n=4)


def bearing(p,q,radii,form,sides,phase,*,upright=False):
    # The shader tints the whole finish with the local fruit colour. Keep
    # stalk and fruit together in that finish for every age and wind phase.
    scale = 1.-.097*(.5+.5*sin(phase*3.71))
    rx,h,rz = radii
    skin = harvest.body(form,q,(rx*scale,h,rz*scale),WHITE,PRODUCE,sides,
                        compact=True,phase=phase,blush="ffbf93")
    socket = skin.foot if upright else skin.stalk
    # End the twig just inside the flesh. The knuckle sits towards the
    # outside of the bough, above the pendent fruit.
    end = mix(socket,q,.14)
    d = sub(end,p)
    bend = add(p,(.74*d[0],.33*d[1]+(-.18 if upright else .29)*rx,.74*d[2]))
    harvest.twig(p,bend,end,min(.035,.26*rx),"966549",PRODUCE,compact=True)


def clusters(p,r,kind,seed):
    phase=seed*2.41
    if kind=="orchard":
        # Forked, generous bough. Clusters carry the bright fruit under
        # the leaf skirt and a little white blossom on the outside.
        with sprout(p,CANOPY):
            ell(p,(r,r*.812,r*.934),shade(WHITE,.883+.05*(seed%4)),CANOPY,8,4,.37)
            for i in range(6):
                a=i*2.4+phase
                q=add(p,(r*.61*cos(a),.346*r*sin(a*2.86),r*.62*sin(a)))
                tip=add(p,(r*1.13*cos(a),.28*r,r*1.04*sin(a)))
                tuft(q,tip,.274*r,BONE,curl=.265*r)
                if i%2:
                    v=a+.362
                    end=add(p,(1.256*r*cos(v),-.249*r,1.206*r*sin(v)))
                    tuft(q,end,.263*r,WHITE,curl=.121*r)
        with sprout(p,PRODUCE):
            for i in range(3):
                a=phase+i*tau/3.
                q=add(p,(.806*r*cos(a),-.512*r,.719*r*sin(a)))
                bearing(p,q,(.213*r,.19*r,.211*r),harvest.CITRUS,5 if i==1 else 6,a)
        flower(add(p,(.769*r,.392*r,.591*r)),.257*r,root=p)
        if seed%2:
            flower(add(p,(-.684*r,.441*r,-.591*r)),.219*r,root=p)
    elif kind=="autumn":
        # Lobed, flat fans turn gold along their margins.
        with sprout(p,CANOPY):
            ell(p,(r*.783,.632*r,r*.712),BONE,CANOPY,6,3,.55)
            for i in range(8):
                a=phase+i*.7854
                start=madd(p,(cos(a),.02,sin(a)),.35*r)
                for k in (-1,0,1):
                    v=a+.206*k
                    tip=add(p,((1.06-.185*abs(k))*r*cos(v),(.15+.417*sin(i*2.65))*r,
                               (1.06-.185*abs(k))*r*sin(v)))
                    tuft(start,tip,.106*r,WHITE if i%2 else BONE,curl=.157*r)
        with sprout(p,PRODUCE):
            for i in range(3):
                q=add(p,(.43*r*(i-1),-.518*r,.47*r))
                bearing(p,q,(.125*r,.309*r,.107*r),harvest.POD,5,phase+i*2.4)
    elif kind=="fen":
        # Long pendent sprays hanging from open, crooked branches.
        with sprout(p,CANOPY):
            ell(p,(.987*r,.523*r,.83*r),BONE,CANOPY,7,3,.54)
            for i in range(8):
                a=i*tau/8+phase
                l=r*(1.19+.45*cos(i*2.007))
                q=add(p,(.788*r*cos(a),0,.767*r*sin(a)))
                tail=add(q,(.21*r*cos(a),-l,.11*r*sin(a)))
                sphere8(mix(q,tail,.5),.136*r,l*.58,WHITE,CANOPY,
                        (-.149*r*cos(a),0,.116*r*sin(a)),4)
        with sprout(p,PRODUCE):
            for i in range(4):
                a=phase+i*2.4
                q=add(p,(.706*r*cos(a),-.78*r,.773*r*sin(a)))
                bearing(p,q,(.138*r,.309*r,.129*r),harvest.DROP,6,a)
    elif kind=="prism":
        # Hollow blue shards around a warm central flower.
        with sprout(p,REEDS):
            for i in range(9):
                a=i*2.413+phase
                v=(.475*r*cos(a),(.287+.377*(i%3))*r,.467*r*sin(a))
                sphere8(madd(p,v,.673),r*(.227+.037*(i%2)),.621*v[1],WHITE if i%2 else BONE,
                        REEDS,(v[0]*.76,0,v[2]*.85),5)
        with sprout(p,PRODUCE):
            # The upright core surrounds the actual branch tip.
            harvest.body(harvest.GLASS,add(p,(0,.314*r,.028)),(.347*r,.817*r,.347*r),
                         WHITE,PRODUCE,6,phase=phase,blush="9eeaff")
        flower(madd(p,Y,.876*r),.416*r,n=7,root=p)
    elif kind in ("ember","reed"):
        palm=kind=="reed"
        with sprout(p,REEDS):
            for i in range(12):
                a=phase+i*2.4
                reach=r*(1.233 if palm else .927)*(.714+.17*(i%3))
                up=(.046 if palm else .512)+.693*cos(i*2.66)
                tip=add(p,(reach*cos(a),r*up,reach*sin(a)))
                tuft(p,tip,r*(.19 if palm else .258),BONE if i%3==0 else WHITE,REEDS,
                     r*(.688 if palm else .194))
        with sprout(p,PRODUCE):
            for i in range(4):
                a=i*1.387+phase
                q=add(p,(.21*r*cos(a),r*(-.32 if palm else .57),.254*r*sin(a)))
                bearing(p,q,(.19*r,.35*r,.175*r),harvest.CHERRY if palm else harvest.FIG,
                        5,a,upright=not palm)
        flower(madd(p,Y,.12*r if palm else .696*r),.319*r,root=p)
    else:
        # The dry steppe canopy is open at the sides, flat along the top.
        with sprout(p,CANOPY):
            for j in range(3):
                a=j*tau/3+phase
                q=add(p,(.495*r*cos(a),r*(.089+j*.121),.529*r*sin(a)))
                ell(q,(.829*r,.346*r,.739*r),shade(WHITE,1.-.079*j),CANOPY,6,3,.48)
        with sprout(p,PRODUCE):
            for k in range(6):
                a=k*2.399+phase
                q=add(p,(.839*r*cos(a),-.146*r,.845*r*sin(a)))
                bearing(p,q,(.081*r,.341*r,.067*r),harvest.HUSK,4,a)
        flower(add(p,(.24*r,.471*r,.552*r)),.188*r,root=p)


def graft(kind):
    # A single loadable tree, instanced on three different planting heights.
    palm=kind=="reed"
    high=kind in ("fen","prism")
    broad=kind in ("steppe","autumn")
    tone=TAR if kind=="ember" else (SHALE if kind=="prism" else 'a56b45')
    joints=[(0,-.114,0),(.152,.589,-.037),(-.168,1.219,.015),(.104,2.116,.083),
            (-.061,2.988 if high else 2.697,.048)]
    tube(joints,[.326,.236,.201,.152,.084],tone,WOOD,7)
    for i in range(4):
        a=2.407*i
        foot=(.659*cos(a),-.083,.581*sin(a))
        tube([madd(joints[1],Y,-.125),mix(foot,(0,.342,0),.38),foot],[.188,.125,.064],tone,WOOD,4)
    for j in range(6):
        a=.571+j*2.398
        r=(.821 if palm else 1.314 if broad else 1.094)*(.733+.131*(j%3))
        h=1.868+j*(.337 if high else .146 if broad else .284)
        if j==5:
            r=.159
            h+=.419 if not broad else .078
        p=(r*cos(a),h,r*sin(a)*.916)
        start=joints[min(4,2+j//2)]
        elbow=mix(p,start,.418)
        b=(elbow[0]+.057*cos(j*3.12),elbow[1]-.329,elbow[2]+.126*sin(j*2.636))
        tube([start,b,p],[.144-j*.008,.089,.035],tone,WOOD,5)
        with place(p):
            clusters(O,.815+.121*(j%3),kind,j)
        if j%2==0:
            k=madd(b,(cos(a+.722),.51,sin(a+.722)),.438)
            tube([b,k],[.072,.027],tone,WOOD,4)
            flower(k,.166)
    if palm:
        for i in range(4):
            stripe((.089,.264+i*.074,0),.258-.014*i,.04,PIPE,ALLOY,6)


def vine(p,extent,n,variant):
    last=p
    for i in range(n):
        k=(i+1)/n
        q=add(p,(.171*sin(variant+i*1.931),-extent*k,.243*k))
        tube([last,q],[.029,.021],MOSS,WOOD,4)
        with sprout(q,CANOPY):
            d=1 if i%2 else -1
            tip=add(q,(d*.286,-.337,.105))
            tuft(q,tip,.142,WHITE if i%2 else BONE,curl=.132)
        if i==n-1 or (i+variant)%3==0:
            with sprout(q,PRODUCE):
                # The narrow shoulder encloses the last node of the vine.
                harvest.body(harvest.DROP,add(q,(-.016,-.133,0)),(.096,.18,.09),
                             WHITE,PRODUCE,5,compact=True,phase=i+variant,blush="ffc794")
        last=q


def stock():
    # Fixed, load-bearing vessels. Their wet marks run under the rim.
    vase((0,2.119,-11.94),1.021,1.271,PATINA,12)
    for s in SIDES:
        vase((4.794*s,.701,-10.57),.902,.983,TILE,10)
        vase((6.258*s,3.909,-13.49),.694,.872,PIPE,8)
        for j,x in enumerate((.637,3.565,5.57,6.635)):
            for z,h in [(-11.024,2.16),(-12.602,3.924),(-13.641,5.93)]:
                vine((x*s,h,z),.773+.402*abs(sin(x*3.51+z)),4,j)
                with sprout((x*s,h,z),CANOPY):
                    ell((x*s,h+.069,z),(.556,.302,.31),BONE,CANOPY,6,3,.41)
        # Herb garden on both sides of the court.
        offset=RECORDS[2] if s<0 else SERVICE[2]
        for a,b in [(BACK-.7,offset-3.39),(offset+3.39,11.53)]:
            for j in range(3):
                u=a+(j+.37)*(b-a-.25)/3.
                q=(s*9.202,1.286+.37*sin(j*.95+int(a>0)),u)
                with sprout(q,REEDS):
                    for i in range(10):
                        angle=i*2.396+j*.943
                        r=.579+.203*(i%2)
                        end=add(q,(r*cos(angle),.497+.669*sin(1.139*i),r*sin(angle)))
                        tuft(q,end,.211,WHITE if i%3 else BONE,REEDS,.497)
                flower(madd(q,Y,.495),.329,root=q)
                # A hedge along the parapet drops towards the walk.
                at=(s*8.655,.872,u-.312)
                with sprout(at,CANOPY):
                    ell(at,(.561,.526,.949),WHITE,CANOPY,7,4,.392)


def cuttings():
    # The vulnerable grafts closest to the valve use the very same bent
    # leaf profile as the nursery beds of Echo Orchard.
    for j,x in enumerate([-2.873,-2.429]):
        vase((x,2.441,.47),.257,.201,TILE if j else CINNABAR,8)
        p=(x,2.669,.47)
        # Route the original blade generator's LEAF output through the
        # garden shader's attachment points without changing its source.
        nursery=meshes.copy()
        nursery[LEAF]=meshes[REEDS]
        with batch(nursery),sprout(p,REEDS):
            for i in range(6):
                orchard_blade(p,i*2.397,.317,.297+.177*(i%2),.219 if i%2 else .087,.097,
                              WHITE if i%3 else BONE,twist=.106)
        flower(madd(p,Y,.288),.131,root=p)
