# SPDX-License-Identifier: GPL-3.0-or-later
"""Cuttings, mature specimens and their canopy relatives. Original folded skins."""
from ware import *

# Shadow, mid leaf, growing tip, outer flower, throat, mature sample.
PALETTE = {
    "orchard": ("236c3b","78ba40","c7f257","fff1ce","ff8a77","ffb83e"),
    "autumn": ("913639","f36029","ffbf31","ffe684","bd393a","d92928"),
    "reed": ("147457","6ebd60","d3f682","ffede3","ee7593","ebcd75"),
    "fen": ("155861","13a877","9be16f","e49cf9","ffb957","9446ae"),
    "steppe": ("778040","c5ac4b","ffe499","fff09c","ff8426","fc8128"),
    "prism": ("265b9a","28c6d6","aaffef","bd93ff","fff7f7","5d56d8"),
    "ember": ("5c2855","bc3443","ff8823","ffbf3c","fb4227","9d2743")
}


def blade(base,tip,w,tone,kind,group=CREEPER,face=f.Z,curl=.13,twist=.21,fine=False,coat=LEAF):
    """Longitudinal bow, folded midrib and taper. UV is across and along the blade."""
    delta=f.sub(tip,base)
    run=f.length(delta)
    d=f.norm(delta)
    guide=f.Y if abs(f.dot(d,face))>.974 else face
    if abs(f.dot(d,guide))>.983:
        guide=f.X
    across=f.norm(f.cross(guide,d))
    normal=f.cross(d,across)
    mesh=f.meshes[group+coat]
    # Each coast has a different pressed outline. Short cuts keep the lobes
    # in the silhouette even where the vein pattern is below a pixel.
    if kind=="autumn":
        cut=(.034,.614,1.,.637,.944,.456,.584,.018)
    elif kind=="prism":
        cut=(.036,.613,1.,.739,.017)
    elif kind=="orchard":
        cut=(.054,.844,1.,.785,.462,.031)
    elif kind=="ember":
        cut=(.591,1.,.921,.546,.184,.03)
    elif kind=="petal":
        cut=(.071,.54,.933,1.,.743,.144)
    elif kind=="fen":
        cut=(.071,.768,1.,.69,.382,.016)
    else:
        cut=(.316,1.,.812,.572,.022)
    cols=(-1.,-.37,0.,.37,1.) if fine else (-1.,.0,1.)
    previous=[]
    for j,r in enumerate(cut):
        t=j/(len(cut)-1)
        arc=curl*run*sin(pi*t)
        bias=.118*w*sin(5.*t)*twist
        roll=twist*(t-.21)
        s=f.add(f.scale(across,cos(roll)),f.scale(normal,sin(roll)))
        n=f.norm(f.madd(f.cross(d,s),d,-curl*pi*cos(pi*t)))
        mid=f.madd(f.madd(f.mix(base,tip,t),normal,arc),across,bias)
        row=[]
        for u in cols:
            fold=-.32 if kind=="petal" else (.44 if kind in ("prism","ember") else .258)
            lip=fold*abs(u)+.046*u*u*sin(11.*t+u)
            pos=f.madd(f.madd(mid,s,r*w*u),n,-w*r*lip)
            v=f.norm(f.madd(n,s,u*fold*1.42))
            k=.695+.424*t+.104*(1.-abs(u))+.039*u
            row.append(mesh.vertex(pos,v,f.shade(tone,k),u,t))
        if previous:
            mesh.connect(previous,row)
        previous=row


def flower(p,r,kind,group=CREEPER,axis=(.12,.31,.96),fine=False):
    *_,petal,heart,_fruit=PALETTE[kind]
    count={"prism":6,"fen":5,"ember":7,"steppe":8}.get(kind,5)
    with f.place(p,f.basis(axis)):
        for j in range(count):
            a=tau*j/count
            size=r*(1.+.053*sin(17.*a))
            end=(size*cos(a),(.257+.14*sin(a*3.))*r,size*sin(a))
            shape="prism" if kind in ("ember","prism") else "petal"
            blade((0,-.095*r,0),end,r*(.59 if count==5 else .343),
                  tint(petal,heart,.11*(j%3)),shape,group,f.Y,-.212,.257,fine,PETAL)
        f.ell((0,r*.09,0),(.336*r,.267*r,.336*r),heart,group+PETAL,8,4,.16)
        if fine:
            for i in range(6):
                a=i*tau/6
                f.ell((.252*r*cos(a),r*.338,.252*r*sin(a)),(r*.071,)*3,
                      GOLD,group+SEED,5,3)


def fruit(p,r,kind,group=CREEPER,fine=False):
    # Origin at stem. Keep the points of the calyx visible beneath a ripe fruit.
    tint0=PALETTE[kind][-1]
    with f.place(p):
        if kind=="orchard":
            f.turn(f.O,[(-2.31*r,.235*r,.65),(-2.06*r,.807*r,.82),
                        (-1.54*r,r),(-1.09*r,.926*r),(-.549*r,.578*r,1.1),
                        (-.148*r,.354*r,1.09),(0.,.195*r)],tint0,group+FRUIT,12 if fine else 8)
        elif kind=="autumn":
            f.turn(f.O,[(-1.72*r,.112*r,.68),(-1.837*r,.461*r,.79),
                        (-1.275*r,.923*r,.87),(-.721*r,r),(-.19*r,.896*r),
                        (.031*r,.518*r,1.15),(-.103*r,.113*r)],tint0,group+FRUIT,12 if fine else 8)
        elif kind=="prism":
            f.turn(f.O,[(-2.33*r,.013*r),(-1.39*r,.887*r,.88),
                        (-.711*r,r),(-.281*r,.688*r),(0.,.146*r)],
                   "7efbff",group+GEM,6)
            for i in range(3):
                a=i*tau/3
                wire([(cos(a)*r*v,-h*r,sin(a)*r*v) for h,v in
                      ((0.,.146),(.281,.691),(.711,1.),(1.39,.89),(2.33,.013))],
                     r*.039,tint0,group+BRASS,4)
        elif kind=="steppe":
            for i in range(5):
                a=i*2.4
                f.ell((.476*r*cos(a),(-.565-.315*i)*r,.476*r*sin(a)),(.515*r,.592*r,.515*r),
                      tint(tint0,GOLD,.16*(i%3)),group+FRUIT,7,4,.22)
        elif kind=="reed":
            droplet((0,-r*.942,0),(.813*r,1.04*r,.81*r),"a5c843",group+FRUIT,4,9)
            for j in range(4):
                a=(j+.37)*pi/2
                u=.386*r*cos(a)
                v=.386*r*sin(a)
                f.ell((u,-1.657*r,v),(.61*r,.546*r,.61*r),PAPER,group+PETAL,7,4,.13)
        elif kind=="ember":
            droplet((0,-1.213*r,0),(r,1.27*r,r),tint0,group+FRUIT,5,10)
            for j in range(5):
                a=tau*j/5
                blade((.654*r*cos(a),-1.908*r,.654*r*sin(a)),(.348*r*cos(a),-2.791*r,.348*r*sin(a)),
                      .375*r,GOLD,"prism",group,(cos(a),0,sin(a)),.186,.04,False,PETAL)
        else:
            f.ell((0,-1.063*r,0),(.91*r,1.15*r,.91*r),tint0,group+FRUIT,9,6,.347)
            for j in range(5):
                a=tau*j/5
                blade(f.O,(r*.968*cos(a),-.908*r,r*.968*sin(a)),.424*r,
                      "80c054","fen",group,f.Y,.111,.29)
        # The twig comes out of the crown, where a pick can actually reach it.
        f.cyl((0,-.32*r,0),(0,.265*r,0),.092*r,BARK,group+WOOD,6)
        if fine:
            blade((0,.165*r,0),(r*1.29,.464*r,.431*r),r*.385,PALETTE[kind][1],
                  kind,group,f.Z,.263,.318,True)


def seedhead(p,axis,length,kind,group=CREEPER,detail=False):
    with f.place(p,f.basis(axis)):
        f.cyl((0,-.014,0),(0,length*.985,0),length*.022,"ccab4d",group+WOOD,5)
        if kind=="reed":
            width=length*.106
            f.turn(f.O,[(length*.184,width*.36),(length*.23,width),(length*.849,width),
                        (length*.927,width*.601)],"d57d41",group+FRUIT,8)
            f.ell((0,length*.874,0),(width*.96,width*1.26,width*.96),CREAM,group+PETAL,7,4)
            return
        for j in range(9 if detail else 6):
            a=j*2.388
            h=length*(.097+.083*j)
            thick=length*.059
            end=(.142*length*cos(a),h+length*.295,.142*length*sin(a))
            blade((0,h,0),end,thick,"f7d276","steppe",group,(cos(a),.0,sin(a)),
                  -.094,.42,False,PETAL)


def cutting(kind,small=False):
    # A rooted shoot, grown to different forms in the clear bell and in its
    # biodegradable transport cup. All vane anchors are on a real branch.
    rng=Random("bud/"+kind+str(small))
    group=START if small else GRAFT
    low,mid,bright,_,_,_=PALETTE[kind]
    grass=kind in ("reed","steppe")
    succulent=kind in ("ember","prism")
    h=.222 if small else .518
    width=.107 if small else .272
    trunk=[(0,-.014,0)]
    for j in range(1,7):
        t=j/6.
        trunk.append((h*.063*sin(5.*t),h*t*(.784 if succulent else .931),
                      h*.037*sin(t*7.)))
    wire(trunk,h*(.038 if small else .031),tint(low,mid,.32),group+WOOD,7)
    # Lower cantilevered leaves wrap around the root, new leaves face upward.
    for j in range(6 if small else (17 if succulent else 13)):
        a=j*2.4+rng.uniform(-.3,.31)
        knot=1+j%(4 if small else 5)
        if grass:
            knot=1+j%2
        p=trunk[knot]
        reach=width*rng.uniform(.706,1.)*(1.-.067*(knot-1))
        rise=h*(.61 if grass else .246 if succulent else .128)
        end=(reach*sin(a),p[1]+rise*rng.uniform(.462,1.21),reach*cos(a))
        rib=f.add(p,(.026*width*sin(a),0,.026*width*cos(a)))
        w=reach*(.137 if grass else .361 if succulent else .417)
        blade(rib,end,w,tint(mid,bright,rng.uniform(.03,.73)),kind,group,(0,.977,.21),
              .211 if grass else .118,rng.uniform(-.765,.833),not small)
    crown=trunk[-1]
    if grass:
        seedhead(trunk[4],(.14,1.,.201),h*.507,kind,group,not small)
        if not small:
            seedhead(trunk[3],(-.44,1.,.065),h*.502,kind,group,True)
    elif small:
        blade(trunk[-2],f.add(crown,(.051,.053,0)),.022,bright,kind,group,f.Z,.15,.211)
    else:
        flower(crown,.129 if succulent else .094,kind,group,(.227,.75,.721),True)
        for s in SIDES:
            base=trunk[3 if s<0 else 4]
            tip=(s*.161,base[1]+.069,.088)
            wire([base,f.mix(base,tip,.578),tip],.009,mid,group+WOOD)
            if s<0:
                fruit(tip,.059,kind,group,True)
            else:
                flower(tip,.071,kind,group,(s*.328,.422,1.))
            blade(f.mix(base,tip,.578),f.add(tip,(.062*s,.043,-.011)),.051,bright,
                  kind,group,f.Y,.243,.461,True)


def seedling(kind):
    # Browning rush wraps, compressed plugs and damp fibre wick.
    f.turn(f.O,[(0.,.059),(.018,.078),(.116,.098),(.134,.097)],"b96a38",START+CLOTH,11)
    f.turn(f.O,[(.121,.086),(.133,.096),(.15,.067)],"573236",START+LOAM,10)
    for y,r in ((.046,.084),(.105,.095)):
        f.hoop((0,y,0),r,.008,CREAM,START+CLOTH,11,4)
    with f.place((0,.14,0)):
        cutting(kind,True)
