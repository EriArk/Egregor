# SPDX-License-Identifier: GPL-3.0-or-later
"""Cast sockets, extraction bells, overhead lifting rail and refrigerant circuit."""
from framing import *
from fittings import trunk


def gantry(z,h,w,c,depth=.391):
    # Load-bearing lattice with front and back webs.
    for y in (h,h+depth):
        board((0,y,z),(w,.124,.236),c,ALLOY,.013)
    for side in SIDES:
        for i in range(16):
            a=w*(i/16-.5)
            b=a+w/16
            y0=h+depth*(i%2)
            y1=h+depth*((i+1)%2)
            strip((a,y0,z+side*.086),(b,y1,z+side*.086),.084,.081,BRASS,ALLOY)
            if i%2==1:
                board((a,y0,z+side*.132),(.113,.227,.049),STEEL,ALLOY,0)


def hopper(x,y,z,w,h,tone):
    # Rolled grain bins taper continuously down to the discharge chute.
    with place((x,y,z)):
        turn(O,[(0,w*.21),(.16*h,w*.203),(.422*h,w),(.873*h,w),
                (.94*h,w*.887),(h,w*.536)],tone,ALLOY,14)
        for ht,r in ((.142,w*.256),(.447,w*1.041),(.844,w*1.044),(.947,w*.899)):
            cuff((0,ht*h,0),r,.086,BRASS,ALLOY,14)
        for j in range(10):
            with place(O,yaw(j*tau/10)):
                board((0,h*.657,w),(.067,h*.379,.083),GUN,ALLOY,.008)
        board((0,h*.625,w+.032),(.377,h*.27,.126),INK,ALLOY,.018)
        for j in range(4):
            board((0,h*(.543+.055*j),w+.102),(.244,.038,.019),HONEY if j<3 else STEEL,LIT,0)


def furnace(room):
    # Couple directly to the two actual flues on the existing forge.
    for x,r in ((-2.785,.213),(-1.964,.144)):
        cuff((x,2.966,-3.268),r+.062,.127,BRASS,ALLOY,14)
    with place((-2.375,2.961,-3.262)):
        turn(O,[(0,.843),(.176,.825),(.561,.412),(1.79,.412)],GUN,ALLOY,12,
             sc=(1.064,.747))
        for y in (.557,.786,1.169,1.393):
            cuff((0,y,0),.491,.108,COPPER if y>.7 else HONEY,ALLOY,12)
        board((0,.067,.638),(1.459,.201,.126),SLATE,ALLOY,.026)
        for j in range(9):
            board(((j-4)*.144,.067,.704),(.086,.144,.013),SAFFRON,LIT,0)
    # The right bin feeds the press. Its narrow feeder clears the moving ram.
    hopper(2.223,2.417,-3.792,.807,1.825,'943934')
    pipework([(2.223,4.102,-3.792),(2.223,4.416,-3.792),
              (1.717,4.517,-3.792),(.749,4.517,-3.792),(.644,4.687,-3.792),
              (.644,5.651,-3.792)],.204,GUN,ALLOY,10)
    for sign in SIDES:
        x=2.22+sign*.788
        strip((x,2.226,-3.761),(x,room.height(x),-3.761),.138,.167,SLATE,ALLOY)
        strip((x,2.285,-3.761),(2.223,3.176,-3.761),.104,.168,BRASS,ALLOY)
    for z in (-1.106,2.197):
        gantry(z,3.854,6.224,GUN,.484)
        for s in SIDES:
            strip((s*3.535,2.807,z),(s*2.694,4.582,z),.261,.238,GUN,ALLOY)
            strip((s*3.593,2.913,z),(s*1.797,3.932,z),.217,.261,SLATE,ALLOY)
            for h in (2.906,3.067,3.228):
                x=s*(3.535-.839*(h-2.807)/1.775)
                with place((x,h,z+.129),roll(s*.373)):
                    board(O,(.277,.077,.027),SAFFRON,ENAMEL,0)
            peg((s*2.986,3.841,z+.199),.129,COPPER)
    # Heat louvers fitted between the forge and roof vent.
    for j in range(6):
        board((0,4.342+j*.162,-4.036),(1.668,.113,.159),INK,ALLOY,0)
        board((0,4.37+j*.162,-3.957),(1.564,.042,.021),SAFFRON,SKYLIGHT,0)


def dispatch(room):
    # Siding behind the weighing station. The crane spans from the packing
    # platform to the mechanical scales. All suspension lines terminate.
    for x in (-3.26,-1.36,1.421,3.214):
        beam((x,2.747,-4.015),(x,room.height(x)-.047,-4.015),.144,.158,GUN,ALLOY,.018)
        strip((x,2.82,-4.015),(x,3.643,-2.716),.101,.129,BRASS,ALLOY)
    gantry(-2.738,3.387,6.997,LAGOON,.331)
    x=2.066
    z=-2.584
    board((x,3.506,z),(.817,.491,.411),SAFFRON,ENAMEL,.048)
    for s in SIDES:
        peg((x+s*.222,3.549,z+.232),.134,INK)
        peg((x+s*.222,3.549,z+.257),.056,MILK,LIT)
        strip((x+s*.212,3.391,z),(x+s*.074,2.994,z),.027,.035,SLATE,ALLOY)
    board((x,2.97,z),(.372,.186,.251),OCHRE,ALLOY,.031)
    hook=arc((x,2.733,z),.108,.108,14,pi*.48,1.971*pi)
    pipework([(x,2.99,z)]+hook,.039,BRASS,ALLOY,8)
    for side in SIDES:
        x=2.398*side
        y=2.576 if side<0 else 2.422
        board((x,y,-3.297),(2.332,.174,1.333),LACQUER,WOOD,.026)
        for j in range(3):
            trunk((x+(j-1)*.714,y+.089,-3.195),.626,.673-.124*((j+1)%3),.635,
                  [LAGOON,SAFFRON,RED][(j+side)%3])
        for edge in SIDES:
            q=x+1.103*edge
            strip((q,y,-2.714),(q,room.height(q),-2.714),.111,.128,STEEL,ALLOY)
    for s in SIDES:
        for z in (-1.106,2.197):
            strip((3.527*s,2.781,z),(2.053*s,3.891,z),.138,.159,LAGOON,ALLOY)
            strip((3.529*s,3.293,z),(2.053*s,3.891,z),.097,.141,GUN,ALLOY)
            for x in (1.752,2.156,2.524,2.873):
                y=4.016-.719*(x-1.752)
                strip((s*x,y,z),(s*x,room.height(x*s),z),.054,.064,BRASS,ALLOY)
        for j in range(4):
            with place((s*(3.449-.117*j),2.844+.088*j,-1.012),roll(s*.771)):
                board(O,(.178,.07,.033),SAFFRON,ENAMEL,0)


def chiller(room):
    # Two pressure drums hang beneath the lobes of the double vault.
    for s in SIDES:
        x=s*2.357
        z=-3.682
        for j in range(3):
            q=x+(j-1)*.511
            turn((q,2.612,z),[(0,.112),(.142,.235),(1.465,.235),(1.681,.111)],
                 LAGOON,ALLOY,12)
            cuff((q,3.428,z),.24,1.073,"7edbe7",SKYLIGHT,12)
            for i in range(5):
                cuff((q,2.941+i*.243,z),.272,.061,NICKEL,ALLOY,12)
            for h in (2.717,4.166):
                cuff((q,h,z),.262,.112,SLATE,ALLOY,12)
        for y in (2.571,4.361):
            cyl((x-.927,y,z),(x+.927,y,z),.12,COPPER,ALLOY,10)
        for j in range(2):
            u=x+(j-.5)*1.846
            strip((u,2.437,z),(u,room.height(u),z),.114,.144,STEEL,ALLOY)
            for y in (2.566,4.361):
                peg((u,y,z+.134),.122,GUN)
        # A duct follows the two arcs through the full depth of the ceiling.
        for j in range(3):
            q=s*(1.027+j*.313)
            y=room.height(q)-.387
            pipework([(s*1.573,4.361,z),(q,4.361,z),(q,y,-3.177),(q,y,3.584),(q,3.539,4.076)],.117,
                     [COPPER,ICE,NICKEL][j],ALLOY if j!=1 else SKYLIGHT,9)
            for t in (-2.738,-1.106,.513,2.197,3.56):
                cyl((q,y,t-.068),(q,y,t+.068),.166,GUN,ALLOY,10)
                strip((q,y,t),(q,y+.381,t),.068,.083,STEEL,ALLOY)
    # Complete the pressure loop at the visible hardware.
    pipework([(-2.388,2.664,-2.993),(-2.388,2.782,-2.993),(-2.388,2.782,-3.531),
              (-2.388,2.578,-3.682)],
             .078,COPPER,ALLOY,8)
    pipework([(2.388,2.348,-2.763),(2.388,2.573,-3.68)],.081,COPPER,ALLOY,8)
    for z in (-1.106,2.197):
        for s in SIDES:
            arc_pts=[(s*x,y-.226,z) for x,y in room.profile if x>=0]
            bow(arc_pts,.146,.153,NICKEL,ALLOY)
            pipework([add(p,(0,-.072,.061)) for p in arc_pts],.033,ICE,LIT,6)
