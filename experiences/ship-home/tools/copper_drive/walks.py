# SPDX-License-Identifier: GPL-3.0-or-later
"""A level instrument court, two rising races and an inhabited high bridge."""
from bronze import *


def slab(x0,x1,z0,z1,h=0.,depth=.36):
    billet(((x0+x1)*.5,h-depth*.5,(z0+z1)*.5),
           (abs(x1-x0),depth,z1-z0),SLATE,TILE)


def inlay(p,w,d,c,m=ALLOY):
    # The light traces belong to the slab. No hidden vertical faces.
    x,y,z=p
    w*=.5
    d*=.5
    face((x-w,y,z-d),(x+w,y,z-d),(x+w,y,z+d),(x-w,y,z+d),Y,c,m)


def rail(a,b,count,festoon=False):
    """Continuous rolled handrail. At the ramps the stanchions stay plumb."""
    for y,w,c,m in ((.056,.136,TEAL,ENAMEL),(.39,.026,COPPER,ALLOY),(.94,.068,GOLD,ALLOY)):
        bar(madd(a,Y,y),madd(b,Y,y),w,w,c,m)
    for i in range(count+1):
        p=mix(a,b,i/count)
        billet(madd(p,Y,.49),(.086,.98,.086),MOSS,ENAMEL)
        billet(madd(p,Y,.13),(.129,.25,.129),BRONZE)
        if i%2==0:
            billet(madd(p,Y,.92),(.127,.115,.127),GOLD)
            billet(madd(p,Y,1.013),(.098,.075,.098),STAR,LIGHT)
        if festoon and i:
            q=mix(a,b,(i-1)/count)
            mid=madd(mix(p,q,.5),Y,.29)
            for end in (p,q):
                bar(mid,madd(end,Y,.84),.038,.035,COPPER)
            billet(mid,(.12,.173,.12),RIME,LIT)


def arc_tile(r,a,y=.005):
    return r*sin(a),y,r*cos(a)


def landing(at,n):
    # The floor stays flat, even across the inlaid studs.
    x,z=at
    with place((x,.008,z),yaw(pi if n==0 else 0.)):
        for r,w,c,m in ((.867,.022,GOLD,ALLOY),(.77,.011,TEAL,ENAMEL)):
            for i in range(27):
                a=.476+(tau-.952)*i/27
                b=.476+(tau-.952)*(i+1)/27
                face(arc_tile(r+w,a),arc_tile(r+w,b),arc_tile(r-w,b),arc_tile(r-w,a),Y,c,m)
        for i in range(9):
            with place(O,yaw(.585+(tau-1.17)*i/8)):
                inlay((0,.012,.96),.093,.112 if i%2 else .184,MILK if i%2 else MIST,LIT)
        for s in SIDES:
            with place((.12*s,.008,-.608),yaw(-.498*s)):
                inlay(O,.067,.30,STAR,LIT)


def court(part):
    # The floor under the glass shares the surrounding collision plane.
    part.walk(-RETURN,RETURN,LIP,DECK)
    part.walk(-HATCH,HATCH,DECK,DOOR)
    slab(-HATCH,HATCH,DECK,DOOR)
    slab(-GAP,GAP,5.70,DECK)
    slab(-GAP,GAP,LIP,-5.24)
    # Eight pressure windows let the visitor watch and cross the current.
    for i in range(9):
        z=-5.24+10.94*i/8
        billet((0,-.074,z),(GAP*2,.16,.088),GOLD)
        if i<8:
            face((-GAP,-.007,z),(GAP,-.007,z),(GAP,-.007,z+10.94/8),
                 (-GAP,-.007,z+10.94/8),Y,MIST,GLASS)
    for s in SIDES:
        slab(GAP*s,RETURN*s,LIP,DECK)
        part.walk(BERTH*s,RETURN*s,END,LIP)
        slab(BERTH*s,RETURN*s,END,LIP)
        part.walk(RETURN*s,RAMP*s,END,BOTTOM)
        slab(RETURN*s,RAMP*s,END,BOTTOM)
        for x,w,y,c,m in ((.89,.11,-.135,COPPER,ALLOY),(1.012,.036,-.139,GOLD,ALLOY),
                          (1.16,.028,-.139,RIME,LIT)):
            billet((s*x,y,.23),(w,.292,10.96),c,m)
        for i in range(13):
            inlay((s*1.093,.013,-4.87+i*.848),.054,.095,GOLD)
        # Inside quayside of the central well. The instrument wall substitutes
        # for the railing only in the middle of the run.
        a=(s*BERTH,0,LIP)
        b=(s*BERTH,0,END)
        c=(s*RAMP,0,END)
        d=(s*RAMP,0,BOTTOM)
        for left,right,n in ((a,b,5),(b,c,4),(c,d,2)):
            rail(left,right,n)
            part.stop(left,right)
        # Floor-edge parapet on the low side of the sloping aqueduct.
        part.stop((s*RETURN,0,BOTTOM),(s*RETURN,0,DECK))
        rail((s*RETURN,0,BOTTOM),(s*RETURN,0,DECK),9)
        a=(s*RETURN,0,DECK)
        b=(s*HATCH,0,DECK)
        c=(s*HATCH,0,DOOR)
        for left,right in ((a,b),(b,c)):
            rail(left,right,3,True)
            part.stop(left,right)
        # Brass rule embedded down the galleries leads visitors to the turn.
        for x in (5.35,7.28):
            inlay((s*x,.011,-5.1),.041,14.4,GOLD)
        for j in range(4):
            with place((6.31*s,.008,-9.4+2.86*j),yaw(pi*.25)):
                inlay((0,.007,0),.155,.155,MILK,LIT)
    part.stop((-BERTH,0,LIP),(BERTH,0,LIP))
    part.stop((-HATCH,0,DOOR),(HATCH,0,DOOR))
    part.block((0,2.56,10.43),(7.32,5.12,.43))
    for s in SIDES:
        part.block((s*3.53,2.15,8.52),(.83,4.3,3.86))
        for z in (TOP+.09,BRIDGE-.09):
            part.block((s*7.55,2.96,z),(.57,5.92,.56))
    for n,at in enumerate(LANDINGS):
        landing(at,n)
    # A cast stone plinth and two short stops overlap the instrument fence.
    part.block((0,2.37,-6.16),(9.698,4.74,.87))
    part.block((2.8,.86,-5.392),(1.006,1.72,.666))
    part.block((-3.64,1.11,-5.59),(1.18,2.22,.33))
    # Two swept ramps without nosings or steps. The floor, handrail guards
    # and head liner are all described by the same ends as the visible spans.
    for s in SIDES:
        part.walk(s*RETURN,s*RAMP,BOTTOM,TOP,0.,CROWN)
        for x in (RETURN,RAMP):
            part.stop((s*x,0,BOTTOM),(s*x,CROWN,TOP))
        part.stop((s*RAMP,CROWN,TOP),(s*RAMP,CROWN,BRIDGE))
    part.walk(-RAMP,RAMP,TOP,BRIDGE,CROWN,CROWN)
    part.stop((-RAMP,CROWN,BRIDGE),(RAMP,CROWN,BRIDGE))
    part.stop((-RETURN,CROWN,TOP),(RETURN,CROWN,TOP))


def high_walk():
    length=hypot(TOP-BOTTOM,CROWN)
    grade=atan2(-CROWN,TOP-BOTTOM)
    for s in SIDES:
        x=s*(RAMP+RETURN)*.5
        with place((x,0,BOTTOM),pitch(grade)):
            # Leave the top surface on the exact inclined plane.
            slab(-(RAMP-RETURN)*.5,(RAMP-RETURN)*.5,0,length,0.,.31)
            for i in range(25):
                z=(i+.5)*length/25
                inlay((0,.009,z),RAMP-RETURN-.18,.038,COPPER)
                if i%4==0:
                    inlay((0,.015,z),.363,.061,MIST,LIT)
            for k in SIDES:
                inlay((1.42*k,.012,length*.5),.075,length,GOLD)
                billet((1.62*k,-.242,length*.5),(.188,.438,length),PATINA,ENAMEL)
        for x in (s*RAMP,s*RETURN):
            rail((x,0,BOTTOM),(x,CROWN,TOP),8)
        rail((s*RAMP,CROWN,TOP),(s*RAMP,CROWN,BRIDGE),2)
        # The gallery has open webs to reveal moving water behind the ramp.
        for n in range(4):
            z=-7.+n*3.11
            h=(z-BOTTOM)/(TOP-BOTTOM)*CROWN-.26
            a=(s*9.48,-1.3,z)
            b=(s*9.48,h,z)
            bar(a,b,.38,.46,IRON,ENAMEL)
            billet(b,(2.99,.21,.42),TEAL,ENAMEL)
            for k in SIDES:
                bar((a[0],h-1.26,z),madd(b,X,1.25*k),.184,.174,COPPER)
    slab(-RAMP,RAMP,TOP,BRIDGE,CROWN,.35)
    rail((-RETURN,CROWN,TOP),(RETURN,CROWN,TOP),10,True)
    rail((-RAMP,CROWN,BRIDGE),(RAMP,CROWN,BRIDGE),14,True)
    for s in SIDES:
        x=s*7.52
        for z in (TOP+.09,BRIDGE-.09):
            turn((x,0,z),[(0,.26),(.52,.26),(.78,.177),(4.06,.199),
                          (4.42,.26),(5.23,.278),(5.86,.344)],TEAL,ENAMEL,8)
            for y in (.37,4.37,5.14):
                cyl((x,y,z),(x,y+.105,z),.304,GOLD,ALLOY,8)
            # Spread the thrust out over a deep double spandrel at either end.
            profile=[(x-s*3.45,5.858,z),(x-s*2.13,5.72,z),(x-s*1.26,5.49,z),
                     (x-s*.63,5.067,z),(x-s*.23,4.52,z),(x,3.82,z)]
            tube(profile,.157,PATINA,ENAMEL,7)
            tube([madd(p,Y,-.14) for p in profile],.043,GOLD,ALLOY,6)
            for i in (2,3,4):
                bar(profile[i],(profile[i][0],5.91,z),.096,.108,COPPER)
    for z in (TOP,BRIDGE):
        billet((0,5.975,z),(2*RAMP,.454,.22),TEAL,ENAMEL)
        for h in (5.795,6.212):
            billet((0,h,z),(2*RAMP,.061,.268),GOLD)
        for i in range(-9,10):
            with place((1.122*i,5.995,z),roll(pi*.25)):
                billet(O,(.24,.24,.25),PATINA,ENAMEL)
                billet(O,(.112,.112,.279),STAR,LIT)
    for i in range(-5,6):
        billet((i*1.44,5.846,3.95),(.17,.158,2.85),IRON,ENAMEL)
        # Recessed glass lights trace two bays beneath the crossing.
        if i%2:
            billet((i*1.44,5.763,3.95),(.082,.043,1.875),STAR,LIT)
    # Copper vine on the soffit, facing the viewer below the footbridge.
    for x in (-2.88,0,2.88):
        with place((x,5.758,3.95),PIN):
            race(.728,0,.062,.038,BRONZE,ALLOY,18)
            spoke(O,.713,RIME,GOLD,6)
    for z in (2.84,5.06):
        inlay((0,CROWN+.014,z),21.73,.061,GOLD)
    with place((0,CROWN+.012,3.97),FRONT):
        race(1.,0,.049,.011,GOLD)
        spoke((0,0,.012),.92,MILK,COPPER)


def gate():
    # Looking home down +Z, through an open stone arch to paired lift leaves.
    with place((0,0,10.49),yaw(pi)):
        billet((0,2.57,-.19),(7.42,5.33,.36),TEAL,ENAMEL)
        for s in SIDES:
            billet((1.2*s,2.03,.007),(2.386,4.17,.081),SLATE,ENAMEL)
            for i in range(4):
                billet(((.34+.556*i)*s,2.03,.067),(.09,4.06,.094),MOSS,ENAMEL)
            billet((.071*s,2.,.111),(.057,4.,.049),GOLD)
            billet((2.62*s,1.48,.21),(.23,2.96,.203),GOLD)
            billet((2.62*s,1.48,.32),(.111,2.54,.062),RIME,LIGHT)
        with place((0,1.86,.102)):
            disc(O,1.18,BRONZE,ALLOY,.127,32)
            disc((0,0,.046),1.039,BLUE,ENAMEL,.066,32)
            race(1.115,.066,.035,.049,STAR,LIT)
            race(.85,.056,.056,.071,COPPER)
            ripple((0,0,.094),1.16,1.14)
        for s in SIDES:
            x=3.52*s
            billet((x,2.05,2.69),(.235,4.1,5.84),IRON,ENAMEL)
            for j in range(4):
                z=.58+j*1.47
                billet((x,1.997,z),(.48,4.03,.15),PATINA,ENAMEL)
                billet((x,2.38,z),(.493,1.25,.08),STAR,LIT)
    with place((0,0,7.09),yaw(pi)):
        for s in SIDES:
            for y,r,h,c in ((0.,.345,.38,SLATE),(.38,.224,2.26,PATINA),
                            (2.64,.29,.25,GOLD)):
                turn((s*3.395,y,0),[(0,r),(h,r)],c,ALLOY if c==GOLD else ENAMEL,10)
        for r,w,d,c,m in ((3.39,.409,.55,TEAL,ENAMEL),(3.25,.104,.611,GOLD,ALLOY),
                          (3.12,.05,.14,STAR,LIT)):
            with place((0,2.70,0)):
                race(r,0,w,d,c,m,28,-pi*.5,pi*.5)
        for s in SIDES:
            billet((3.116*s,1.34,0),(.047,2.73,.14),STAR,LIT)
        with place((0,5.53,.349)):
            seal(O,.57)
