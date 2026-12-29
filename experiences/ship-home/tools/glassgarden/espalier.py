# SPDX-License-Identifier: GPL-3.0-or-later
"""Seven gardens trained on the same pair of buried roots."""
from leafwork import *

# Ties on the glass wall. Each pattern visits both clay tubs. The stems
# lie forward of the window and behind the working benches.
SHAPES={
    "orchard": ((-2.06,1.),(-2.151,1.984),(-1.777,2.57),(-.984,2.91),
                (-.328,3.061),(.484,2.92),(1.604,2.771),(2.104,2.181),(2.06,1.)),
    "autumn": ((-2.06,1.),(-2.192,2.149),(-1.793,2.812),(-1.117,2.803),
               (-.514,2.976),(.441,3.014),(1.664,2.637),(2.083,2.076),(2.06,1.)),
    "reed": ((-2.06,1.),(-1.988,2.348),(-1.482,2.699),(-.688,2.734),
             (.045,2.815),(1.234,2.539),(1.945,2.436),(2.182,1.953),(2.06,1.)),
    "fen": ((-2.06,1.),(-2.198,2.326),(-1.536,2.918),(-.803,3.106),
            (.218,3.015),(.894,2.927),(1.788,2.775),(2.097,1.907),(2.06,1.)),
    "steppe": ((-2.06,1.),(-2.094,1.98),(-1.835,2.597),(-1.004,2.72),
               (-.167,2.773),(.696,2.598),(1.773,2.533),(2.13,1.946),(2.06,1.)),
    "prism": ((-2.06,1.),(-2.176,1.994),(-1.754,2.49),(-.932,2.987),
              (.061,2.8),(.776,2.871),(1.734,2.408),(2.122,1.916),(2.06,1.)),
    "ember": ((-2.06,1.),(-2.163,1.957),(-1.678,2.653),(-1.085,2.603),
              (-.188,2.948),(.701,2.813),(1.491,2.615),(1.955,2.434),(2.06,1.))
}


def _rosette(p,kind,rng,scale,flowering,count=8):
    low,mid,tip,*_=PALETTE[kind]
    offset=rng.random()*tau
    for j in range(count):
        a=tau*j/count+offset
        spread=scale*rng.uniform(.799,1.114)
        d=(spread*cos(a),spread*sin(a),rng.uniform(.031,.168)*scale/.32)
        w=spread*(.278 if kind=="prism" else .346)
        c=tint(low,tip,.334+.554*(j%2)+.082*sin(a))
        blade(p,f.add(p,d),w,c,kind,CREEPER,f.Z,.173,rng.uniform(-.48,.574))
    if flowering:
        flower(p,scale*.51,kind)


def _runner(p,kind,rng,reach):
    low,mid,tip,*_=PALETTE[kind]
    knots=[]
    for i in range(5):
        k=i/4.
        knots.append(f.add(p,(.069*sin(5.*k),-reach*k,.124*k)))
    wire(knots,.014,mid,CREEPER+WOOD,5)
    for j in range(4):
        side=1 if j%2 else -1
        blade(knots[j],f.add(knots[j],(side*rng.uniform(.064,.192),-.21,.052)),.049,
              tint(mid,tip,rng.random()*.91),kind,CREEPER,f.Z,.143,side*.218)
    f.ell(knots[-1],(.038,.061,.038),"ffd783",CREEPER+LIGHT,7,4,.154)


def _fan(p,kind,rng,tall,spread,count):
    low,mid,tip,*_=PALETTE[kind]
    for j in range(count):
        k=(j+.5)/count
        a=k*2.-1.
        h=tall*(1.-.573*abs(a))*rng.uniform(.675,1.)
        end=f.add(p,(spread*a,h,rng.uniform(.05,.236)))
        color=tint(low,tip,rng.uniform(.16,.99))
        blade(p,end,rng.uniform(.026,.064),color,kind,CREEPER,f.Z,.12,.42*sin(k*13.))
    seedhead(p,(rng.uniform(-.467,.345),1.,.25),tall,kind)


def _cluster(p,kind,rng,j):
    low,mid,tip,*_=PALETTE[kind]
    if kind in ("prism","ember"):
        _rosette(p,kind,rng,rng.uniform(.207,.353),j%3==1)
    elif kind in ("steppe","reed"):
        _fan(p,kind,rng,rng.uniform(.436,.585),.363,8)
    else:
        for k in range(9):
            a=k*2.367+.475*j
            r=rng.uniform(.186,.347)
            drop=.107 if kind=="fen" else .032
            d=(r*cos(a),r*sin(a)-drop,rng.uniform(.032,.244))
            color=tint(low,tip,rng.uniform(.147,.951))
            blade(p,f.add(p,d),r*rng.uniform(.34,.553),color,kind,CREEPER,f.Z,
                  .123*cos(3.*a),rng.uniform(-.88,.793))
        if j%3==0:
            flower(f.add(p,(0,.0,.018)),.118,kind,CREEPER,(.17,.16,.943))


def _hanging(p,kind,rng,j):
    # The line starts at a live node. Strong lights only on the damp
    # tendrils. A bay without supplies still has its established tree.
    tip=f.add(p,(.051*sin(j),-.128,.215))
    wire([p,f.mix(p,tip,.379),tip],.016,BARK,CREEPER+WOOD,5)
    if kind=="fen" and j%2==0:
        normal=abs(p[0])<1.8
        _runner(tip,kind,rng,.514 if normal else .647)
    elif kind=="steppe" and j%2:
        flower(tip,.11,kind)
    elif j%3!=0 or kind in ("orchard","ember","prism"):
        fruit(tip,rng.uniform(.084,.127),kind)
    else:
        flower(tip,.127,kind)
    if kind in ("orchard","autumn","fen") and j%4==1:
        short=f.add(tip,(-.117,.0,-.051))
        wire([p,short],.012,BARK,CREEPER+WOOD,5)
        fruit(short,.074,kind)


def grove(kind):
    rng=Random("espalier/"+kind)
    wood={"prism":"4682a8","fen":"41594a","ember":"80313a","reed":"88763b"}.get(kind,BARK)
    trunk=[(x,y,-1.312-.226*sin(j*pi/8)+.097*sin(j*4.)) for j,(x,y) in enumerate(SHAPES[kind])]
    trunk[0]=(-2.06,.975,-1.312)
    trunk[-1]=(2.06,.975,-1.312)
    b=curve(trunk,4)
    f.tube(b,[.052+.058*abs(j/16.-1.) for j in range(len(b))],wood,CREEPER+WOOD,8)
    twine=[]
    for j,p in enumerate(b):
        prev=b[max(0,j-1)]
        nxt=b[min(j+1,len(b)-1)]
        m=f.norm(f.cross(f.Z,f.sub(nxt,prev)))
        twine.append(f.madd(f.madd(p,m,.076*cos(j*.885)),f.Z,.083*sin(j*.885)))
    wire(twine,.029,tint(wood,HONEY,.31),CREEPER+WOOD,5)
    for j in range(2,31,2):
        p=b[j]
        _cluster(p,kind,rng,j//2)
        if j>3 and j<30:
            toward=(.143 if p[0]<0 else -.143) if abs(p[0])>1.8 else .071*sin(j)
            q=f.add(p,(toward,-.065,.288))
            wire([p,f.madd(f.mix(p,q,.43),f.Y,.067),q],.032,wood,CREEPER+WOOD,5)
            _cluster(q,kind,rng,j//2+9)
            _hanging(q,kind,rng,j//2)
    # The two lower rosettes and fresh runners are in real pots behind the
    # counter. Nothing hangs into the gardener's face or the central sweep.
    for s in SIDES:
        p=(s*2.06,1.036,-1.313)
        if kind in ("steppe","reed"):
            _fan(p,kind,rng,.759,.396,13)
        else:
            _rosette(p,kind,rng,.341,True,12)
        for j in (1,2):
            start=(s*(2.06-.128*j),1.1+.307*j,-1.184)
            p=b[1+j] if s<0 else b[-2-j]
            wire([p,f.mix(p,start,.319),start],.032,wood,CREEPER+WOOD)
            if kind in ("reed","steppe"):
                _fan(start,kind,rng,.633,.201,7)
            else:
                _rosette(start,kind,rng,.206,j==1,7)
