# SPDX-License-Identifier: GPL-3.0-or-later
"""Different loads, different roofs. Three casts sit on the same feet."""
from casting import *

BAYS = (.65, 2.0, 4.40, 6.08)
TONES = {"prism":"bde6ff", "cinder":"ffae54", "sounding":"90ffe5"}


def side(s):
    with place((s*4.85,0,3.5),yaw(-s*pi/2)):
        slab((0,2.4,.018),(6.89,4.80,.129),GUN,PAINT)
        box((0,.376,.355),(6.71,.752,.633),OAK,WOOD,.03)
        box((0,.13,.681),(6.68,.211,.075),SOOT,METAL)
        rod((-3.28,.276,.692),(3.27,.276,.692),.035,BRASS)
        box((0,.79,.407),(6.69,.107,.656),HONEY,WOOD,.025)
        for u in range(9):
            x = .674*(u-4)
            slab((x,.50,.671),(.642,.362,.035),CEDAR,WOOD)
            slab((x,.56,.694),(.251,.042,.037),BRASS,METAL)
        for z,d,w,h,c,m in ((.241,.28,6.59,.12,BRASS,METAL),
                             (.201,.22,6.64,.527,INK,PAINT),
                             (.361,.093,6.41,.058,SUN,HOT)):
            box((0,3.376+h*.5,z),(w,h,d),c,m)
        for x in (-2.15,-.91,.91,2.15):
            box((x,2.083,.091),(1.487,2.42,.121),"ccc7be",HOUSE,.034)
            for y in (.991,3.227):
                slab((x,y,.176),(1.272,.046,.059),SILVER,METAL)
        # The central bay on the left belongs to the watch officer. Shallow
        # scales and binding wires leave air between the portrait and the wall.
        if s<0:
            box((.30,2.07,.19),(1.89,2.32,.118),INK,PAINT,.038)
            for k in range(15):
                x = .3+(k-7)*.116
                slab((x,2.03,.253),(.071,2.172,.028),TAR,WOOD)
            with place((.30,2.245,.287)):
                disk(O,.798,.034,OAK,WOOD,28)
                disk((0,0,.034),.677,.028,MOSS,PAINT,28)
                rim((0,0,.064),.701,.03,BRASS,n=28)
                rim((0,0,.074),.552,.013,PEARL,n=28)
                repeat_arc((0,0,.064),24,.62,(.027,.095,.009),PEARL,METAL)
                ray((0,0,.079),.517,ROPE,FLAG,8)
                ray((0,0,.101),.306,GOLD,METAL,4)
                globe((0,0,.14),.081,MINT)
        for x in (-2.12,2.13):
            box((x,2.08,.174),(.721,2.20,.126),MOSS,PAINT,.032)
            for n in range(6):
                slab((x,1.128+n*.101,.256),(.604,.051,.035),OAK,WOOD)
            for k in SIDES:
                rod((x+k*.398,.763,.268),(x+k*.398,3.409,.268),.044,BRASS)
            disk((x,2.377,.23),.312,.099,INK)
            rim((x,2.377,.336),.278,.023,BRASS,n=16)
            disk((x,2.377,.34),.252,.014,PEARL,OPAL)
            ray((x,2.377,.361),.238,INK,PAINT,6)


def overhead():
    for s in SIDES:
        box((s*3.122,4.824,3.5),(3.15,.085,6.81),TAR,WOOD)
        for i in range(8):
            x = s*(1.67+.344*i)
            slab((x,4.761,3.5),(.316,.055,6.71),CEDAR,WOOD)
        rod((s*1.559,4.741,.193),(s*1.559,4.741,6.889),.068,BRASS)
        for i in range(6):
            z = .659+i*1.133
            slab((s*.748,4.824,z),(1.468,.12,1.091),"a4b4bc",HOUSE)
            slab((s*1.373,4.748,z),(.074,.038,.998),SUN,OPAL)
        for y in (3.98,4.23):
            rod((s*4.278,y,.255),(s*4.278,y,6.872),.108,BRASS)
    box((0,4.786,3.50),(.451,.179,6.737),INK,METAL)
    box((0,4.69,3.50),(.159,.049,6.602),GOLD,OPAL)


def plinth(s,z):
    x = 4.35*s
    box((x,.472,z),(.457,.930,.477),INK,METAL,.051)
    box((x,.877,z),(.487,.17,.50),BRASS,METAL,.028)
    box((x,.218,z),(.482,.22,.54),"f6eecb",HOUSE,.028)


def prism():
    # Tall porcelain struts, forked blue glass leaves under the sharp
    # ridge. The pairs are joined with tension rods, like an instrument.
    for s in SIDES:
        for i,z in enumerate(BAYS):
            plinth(s,z)
            x = s*4.32
            with place((x,0,z)):
                turn(O,[(.874,.154),(1.127,.193),(1.234,.119),
                        (2.66,.113),(3.035,.209),(3.19,.23)],PEARL,PAINT,8)
                for k in SIDES:
                    rod((0,.91,.165*k),(0,3.21,.165*k),.038,BRASS)
                rod((-.138*s,1.155,0),(-.138*s,2.878,0),.027,TONES["prism"],HOT)
                for h in (1.034,2.877,3.12):
                    spun((0,h,0),.214,.076,BRASS,n=8)
            line = [(x,3.023,z),(s*4.033,3.565,z),(s*3.286,4.016,z),
                    (s*1.44,4.354,z),(0,4.677,z)]
            band(line,.196,.232,WHITE,PAINT)
            band([add(p,(0,-.114,.0)) for p in line],.046,.249,GOLD)
            high = [(x,2.87,z),(s*3.716,3.859,z),(s*3.283,4.796,z)]
            band(high,.128,.132,"c1ceff",HOUSE)
            if i:
                low = [(x,3.01,z),(s*3.37,3.72,z),(s*2.36,4.147,z)]
                band(low,.066,.118,BRASS)
                for j in range(4):
                    a = (j+.3)/4.
                    bar(mix(low[1],low[2],a),mix(line[2],line[3],a*.56),
                        .025,.048,PEARL,PAINT)
            with place((s*3.632,3.948,z)):
                disk((0,0,-.145),.18,.29,BRASS,METAL,8)
                for k in SIDES:
                    globe((0,0,k*.14),.107,TONES["prism"])
        # Long tapered opaline baffles over the passage.
        for j in range(4):
            x = s*(2.01+j*.32)
            with place((x,4.53,3.49),roll(-s*.23)):
                slab(O,(.19,.285,6.12),"b5d7eb",SHELL)
                slab((0,-.15,0),(.054,.045,6.126),TONES["prism"],OPAL)
        for z in (1.31,3.2,5.25):
            x = 3.907*s
            rod((x,3.39,z),(x,4.757,z),.024)
            with place((x,2.93,z)):
                turn(O,[(0,.01),(.189,.167),(.411,.116),(.555,.011)],"bde9ff",HOT,5)
                spun((0,.166,0),.180,.044,BRASS,n=5)
                spun((0,.428,0),.12,.08,BRASS,n=5)
    # The astrolabe suspended over the visitor, NOT over the glass.
    with place((0,4.155,3.21)):
        rod(O,(0,.697,0),.052)
        for i in (-1,0,1):
            with place(O,roll(i*.236)):
                hoop(O,1.18,.035,BRASS,METAL,40)
        turn(O,[(-.245,.027),(-.091,.26),(.059,.288),(.327,.091)],"b2efff",HOT,7)
        for i in range(12):
            a = tau*i/12
            x,z = 1.18*sin(a),1.18*cos(a)
            globe((x,0,z),.062,TONES["prism"])
            rod((x,0,z),(.19*sin(a),0,.19*cos(a)),.012,PEARL,n=5)


def cinder():
    # Foundry: visibly bolted, plate-girder knees and hollow sawtooth truss.
    for s in SIDES:
        for i,z in enumerate(BAYS):
            plinth(s,z)
            x = s*4.323
            path = [(x,.711,z),(x,3.386,z),(s*3.34,4.376,z),(0,4.376,z)]
            band(path,.344,.233,GUN)
            for k in SIDES:
                band([add(p,(0,0,k*.143)) for p in path],.405,.061,
                     "f6ece9",HOUSE)
                for x1,y1 in ((x,3.254),(3.406*s,4.286)):
                    with place((x1,y1,z+k*.192),yaw(pi if k<0 else 0)):
                        disk(O,.212,.056,INK,METAL,10)
                        disk((0,0,.053),.146,.037,BRASS,METAL,8)
                        disk((0,0,.089),.094,.038,GUN,METAL,6)
            box((x,1.916,z),(.36,1.526,.473),MOSS,METAL,.055)
            rod((x-s*.174,1.374,z),(x-s*.174,2.446,z),.044,SUN,HOT)
            for h in (1.254,2.565,2.783):
                slab((x,h,z),(.438,.081,.519),COPPER)
            # A punched lower chord, supported at the outer gusset.
            box((1.704*s,3.918,z),(3.42,.118,.291),INK,METAL)
            for j in range(10):
                x0,j0 = j*.335*s, j%2
                bar((x0,3.955+j0*.249,z),(x0+.335*s,4.204-j0*.249,z),
                    .058,.113,COPPER,METAL)
            slab((s*1.206,3.855,z),(1.867,.034,.115),TONES["cinder"],HOT)
        # A pair of longitudinal insulated steam mains with real elbows.
        for j in range(2):
            x = (2.842+j*.377)*s
            y = 4.623
            tube([(x,4.276,.119),(x,4.493,.143),(x,y,.469),
                  (x,y,6.451),(x,4.495,6.653),(x,4.29,6.726)],
                 .117,RED if j else BRASS,METAL,9)
            for z in BAYS:
                rod((x,y,z-.08),(x,y,z+.08),.144,INK)
        for z in (1.314,3.26,5.257):
            with place((s*4.514,0,z),yaw(-s*pi/2)):
                rod((0,3.18,0),(0,3.18,.554),.049)
                with place((0,3.18,.456)):
                    disk(O,.327,.14,OAK,WOOD)
                    rim((0,0,.145),.288,.033,BRASS,n=18)
                    disk((0,0,.143),.253,.031,SUN,OPAL,18)
                    repeat_arc((0,0,.178),12,.20,(.018,.071,.015),INK,METAL)
                    with place((0,0,.194),roll(1.1+z)):
                        slab((0,.078,0),(.028,.211,.022),RED)
                    disk((0,0,.19),.052,.046,INK,METAL,8)
    # An overhead drum feeds the chain cupboards aft.
    for s in SIDES:
        rod((s*.69,4.319,.289),(s*.69,4.319,6.65),.158,COPPER,n=12)
        for z in (1.323,3.263,5.221):
            rod((s*.69,4.319,z-.168),(s*.69,4.319,z+.168),.276,GUN,n=12)
            for dz in (-.119,0,.119):
                rod((s*.69,4.319,z+dz-.025),(s*.69,4.319,z+dz+.025),
                    .285,BRASS,n=12)
    for z in (1.33,3.25,5.25):
        box((0,4.282,z),(1.48,.217,.149),GUN,METAL)
        box((0,4.11,z),(.672,.21,.783),INK,METAL,.037)
        box((0,4.006,z),(.52,.112,.654),SUN,HOT,.04)
        for x in (-.201,0,.201):
            slab((x,3.943,z),(.029,.033,.705),COPPER,METAL)


def sounding():
    # Bell-shaped vault with porthole mullions, pressure piping and rows
    # of hanging oil lamps. The low haunches only occur behind the window.
    for i,z in enumerate(BAYS):
        path = [(4.28*cos(j*pi/24.),3.26+1.286*sin(j*pi/24.),z)
                for j in range(25)]
        path = [(4.28,.79,z),*path,(-4.28,.79,z)]
        band(path,.241,.187,"efe7d8",HOUSE)
        for h in SIDES:
            tube([add(p,(0,0,.132*h)) for p in path],.048,BRASS,METAL,6)
        for s in SIDES:
            plinth(s,z)
            x = s*4.286
            for y in (.931,2.833,3.223):
                spun((x,y,z),.211,.126,COPPER,n=10)
            rod((x,.924,z),(x,2.862,z),.172,SEA,n=10)
            for j in (-1,0,1):
                rod((x-.16*s,1.197,z+j*.091),(x-.16*s,2.684,z+j*.091),
                    .021,SUN if not j else BRASS,OPAL if not j else METAL,n=6)
    for s in SIDES:
        x = s*3.85
        for j in range(5):
            a = (j+1)*pi/14
            rod((s*4.407*cos(a),3.267+1.375*sin(a),.19),
                (s*4.407*cos(a),3.267+1.375*sin(a),6.718),
                .124,JADE if j%2 else SEA,n=8)
        for z in (1.325,3.171,5.246):
            with place((x,3.33,z)):
                rod((0,.241,0),(0,1.373,0),.025)
                turn(O,[(-.39,.087),(-.22,.214),(.12,.207),(.23,.097)],
                     "ffe7ae",HOT,10)
                for h in (-.352,.157):
                    spun((0,h,0),.176,.076,COPPER,n=10)
                for k in range(4):
                    with place(O,yaw(k*pi/2)):
                        tube([(.101,-.38,0),(.218,-.212,0),
                              (.218,.071,0),(.11,.208,0)],.017,BRASS,METAL,5)
                globe((0,-.427,0),.071,MINT,OPAL)
    # Vault pendants on hanging loops.
    for z in (1.321,3.247,5.26):
        with place((0,4.278,z)):
            for x in SIDES:
                rod((.54*x,.42,0),(.398*x,-.08,0),.032)
            turn(O,[(-.203,.15),(-.096,.404),(.06,.466),(.16,.15)],"c5fff7",OPAL,16)
            hoop((0,-.076,0),.448,.053,BRASS,METAL,20)
