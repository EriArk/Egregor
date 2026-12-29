# SPDX-License-Identifier: GPL-3.0-or-later
"""Three yards with different construction, exhaust trains and pressure shells."""
from rib import *
from power import bell, jet, plume, signal, cockpit, windshield, glass_bell


def girders():
    # The roof has two different equipment feet. The third module hangs
    # from the belly. Both little cabins reach the same pressure trunk.
    for z,length in ((-1.98,1.68),(2.68,2.21)):
        f.rounded((0,1.299,z),(2.118,.342,length),SEAM,IRON,.342,.086,3)
        f.rounded((0,1.434,z),(2.205,.132,length+.064),SILVER,IRON,.303,.033,3)
        # Common anti-vibration bed for all the roof-tool castings.
        f.rounded((0,1.502,z),(1.939,.081,length-.127),GUN,RUBBER,.163,.028,2)
        for s in SIDES:
            x = 1.024*s
            rail([(x,1.302,z-length*.44),(x,1.398,z-length*.39),
                  (x,1.398,z+length*.39),(x,1.302,z+length*.44)],.043,COPPER,BRASS)
    f.rounded((0,-1.431,.94),(2.534,.478,2.565),GUN,IRON,.393,.079,3)
    f.rounded((0,-1.631,.94),(2.571,.11,2.554),BELL,BRASS,.393,.039,2)
    for s in SIDES:
        f.box((s*1.135,-1.16,-2.46),(.354,.3,.452),GUN,IRON,.064)
        f.box((s*1.138,-1.281,-2.482),(.349,.127,.127),COPPER,BRASS,.046)
        rail([(s*1.049,-1.222,-2.629),(s*1.125,-1.411,-.41),
              (s*1.196,-1.593,.01),(s*1.196,-1.593,1.87),
              (s*1.132,-1.412,2.262),(s*.872,-.91,3.657)],.088,STEEL,IRON,8)


def cinder():
    # A short iron prow under a tall, screened wheelhouse. Bright bands
    # around the furnace deck continue right over the curved chine.
    skin = [
        (-5.815,.864,-.512,.405,.66),(-5.695,1.138,-.51,.543,.68),
        (-5.45,1.46,-.448,.721,.52),(-5.22,1.586,-.46,.77,.49),
        (-4.939,1.661,-.473,.776,.45),(-3.652,1.74,-.344,.813,.519),
        (-3.355,1.657,-.024,1.234,.562),(-3.221,1.634,-.012,1.268,.55),
        (-1.252,1.65,.011,1.353,.617),(-1.073,1.777,.044,1.362,.645),
        (-.71,1.84,-.013,1.407,.644),(1.092,1.856,-.046,1.449,.59),
        (1.213,1.86,-.036,1.426,.57),(3.92,1.621,-.093,1.326,.618),
        (4.129,1.51,-.113,1.243,.64),(4.754,1.34,-.231,.966,.571),
        (4.9,1.303,-.261,.834,.552)]
    loft(skin,[SEAM,(BRASS,COPPER),SALT,RED,RED,RED,(BRASS,BELL),RED,
               (IRON,STEEL),(STRIPE,SCARLET),RED,SALT,RED,(IRON,GUN),RED,SEAM])
    for k in (1,3,6,11,14,16):
        frame_band(skin[k],.047,COPPER if k%2 else SALT)
    # The two deck boxes sit above the chines. Real window mullions
    # run back into a wide sheltering cap.
    base = [(-1.44,-.538),(-.854,-1.026),(.854,-1.026),(1.44,-.538),
            (1.25,.749),(-1.25,.749)]
    roof = [(-1.217,-.161),(-.774,-.624),(.774,-.624),(1.217,-.161),
            (1.211,.82),(-1.211,.82)]
    with f.place((0,.429,-4.235)):
        cockpit((0,-.098,-.122),.94)
        windshield(base,roof,1.049,SALT,RED,(0,1,2,3))
        rail([(0,.01,-1.021),(0,1.048,-.626)],.037,SALT,CERAMIC)
        f.rounded((0,1.161,.188),(1.719,.177,.901),GUN,IRON,.233,.064,3)
        f.rounded((0,1.252,.188),(1.557,.068,.752),RED,ENAMEL,.189,.021,3)
        for j in range(5):
            f.box(((j-2)*.264,1.276,.188),(.089,.048,.571),BELL,BRASS,.014)
    f.box((0,-.47,-5.803),(1.817,.361,.138),GUN,IRON,.056)
    for j in range(9):
        f.box(((j-4)*.18,-.47,-5.883),(.092,.277,.066),BELL,BRASS,.026)
    f.box((0,-.191,4.896),(2.467,1.34,.193),GUN,IRON,.091)
    for y in (-.552,-.247,.06,.342):
        f.box((0,y,5.004),(2.241,.178,.11),BRONZE,BRASS,.048)
        f.box((0,y,5.062),(1.916,.057,.029),AMBER,DRIVE,.012)
    for s in SIDES:
        axis = (s,0,0)
        x = 2.394*s
        # Outrigger frame: a solid fork and twin straps, with a clear slot
        # between the boiler and the cabin for the return lines.
        for z in (2.07,3.674):
            f.beam((1.13*s,-.732,z),(x,.392,z),.423,.542,SEAM,IRON,.087)
            f.beam((1.31*s,.503,z),(x,-.591,z),.289,.397,COPPER,BRASS,.061)
        with f.place((x,-.096,0)):
            lathe(f.O,f.Z,[(1.477,.294),(1.63,.637),(1.892,.841),
                           (2.066,.903),(3.752,.903),(4.071,.785),(4.347,.678)],
                  RED,ENAMEL,20)
            for z,r,t in ((1.833,.817,.046),(2.154,.913,.088),
                          (2.98,.914,.044),(3.721,.912,.082)):
                ring((0,0,z),f.Z,r,t,BELL if t>.05 else COPPER,BRASS)
            for i in range(12):
                a = tau*i/12
                u,v = cos(a)*.906,sin(a)*.906
                rail([(u,v,2.196),(u,v,3.676)],.032,BRONZE,BRASS,5)
            bell((0,0,5.553),.799,RED,AMBER)
            disc((0,0,1.503),REVERSE,.391,.065,GUN,IRON,14)
            studs((0,0,1.443),REVERSE,.305,.039,8)
            # Paired exhaust baffles swing up to cool the boiler.
            for j in range(3):
                z=2.015+j*.614
                f.beam((s*.752,.016,z),(s*1.127,.269,z),
                       .163,.22,STEEL,IRON,.04)
                shield([(s*1.008,.172,z-.096),(s*1.476,.365,z-.182),
                        (s*1.806,.564,z+.236),(s*1.805,.564,z+.475),
                        (s*1.008,.172,z+.422)],
                       RED if j!=1 else SALT,SAIL+ENAMEL,(0,.119,0),BELL,SAIL+BRASS)
            signal((s*1.766,.649,3.612),s,SAIL)
        # Black-capped chimneys, working hose and lower thrust unit.
        tower = (s*1.484,.498,3.231)
        f.turn(tower,[(0.,.398),(.517,.42),(.831,.287),(1.588,.257),
                      (1.684,.337),(1.928,.371),(2.008,.314),(1.97,.245)],
               COPPER,BRASS,14)
        for h,r in ((.471,.421),(.857,.29),(1.287,.276),(1.701,.351),(1.918,.373)):
            f.hoop(f.add(tower,(0,h,0)),r,.043,GUN,IRON,14,5)
        disc((s*1.484,2.46,3.231),f.Y,.248,.035,INK,IRON,14)
        for i in range(3):
            f.box((s*1.484,2.507,3.231+(i-1)*.123),(.472,.037,.061),STEEL,IRON,.013)
        rail([(s*1.36,1.455,3.173),(s*1.821,1.527,2.741),
              (s*2.337,1.429,2.739),(s*2.579,.638,2.657)],.087,BELL,BRASS,8)
        rail([(s*.213,-.886,-5.686),(s*1.081,-.904,-5.506),
              (s*1.613,-.851,-5.126),(s*1.713,-.657,-4.056)],.082,SALT,CERAMIC,8)
        jet((s*1.443,-.633,-5.417),f.norm((s*.28,-.06,-1)),.231,True)
        portlight((s*1.652,-.101,-4.324),axis,.242,True)
        jet((s*2.514,-1.02,3.26),(0,-1,0),.218)
        jet((s*3.312,-.284,2.532),axis,.164)
        front=(s*1.205,-.034,-5.604)
        disc(f.add(front,(0,0,.518)),REVERSE,.174,.542,RED,ENAMEL,12)
        disc(front,REVERSE,.164,.112,COPPER,BRASS,12)
        disc(f.add(front,(0,0,-.107)),REVERSE,.124,.02,WHITE,LIGHT,12)
    girders()



def petals(s):
    # A shell-shaped array of separately framed cells. Two hinge bearings
    # at the leading edge carry the membrane as it reefs on approach.
    x = 2.04*s
    for z in (1.918,3.608):
        f.beam((1.136*s,.02,z),(x,.1,z),.253,.442,SILVER,IRON,.061)
        disc((x,.1,z-.146),f.Z,.216,.285,BRONZE,BRASS,10)
        ring((x,.1,z),f.Z,.208,.037,BELL,BRASS,12,5)
    rail([(x,.1,1.787),(x,.1,4.41)],.103,STEEL,IRON,8)
    spar = [(2.04,.10,1.847),(2.574,.828,2.219),(3.493,2.489,4.686),
            (3.526,2.437,5.142),(2.73,1.094,4.62),(2.04,.1,3.722)]
    rail([(s*a,b,z) for a,b,z in spar],.061,SALT,SAIL+CERAMIC,7,True)
    for i in range(5):
        # Sweep increases from root to tip, leaving light between louvres.
        a,b = i/5.,(i+.939)/5.
        def corner(t,fore):
            if fore:
                u,v,z = f.mix(spar[0],spar[1],t/.355) if t<.355 else f.mix(spar[1],spar[2],(t-.355)/.645)
            else:
                u,v,z = f.mix(spar[5],spar[4],t/.475) if t<.475 else f.mix(spar[4],spar[3],(t-.475)/.525)
            return (s*u,v,z)
        pts = [corner(a,True),corner(b,True),corner(b,False),corner(a,False)]
        shield(pts,["317fbc","7ed4dd","36bdae","61a7d6","74e5ed"][i],
               SAIL+FOIL,(s*.034,-.019,0),BELL,SAIL+BRASS)
        rail([pts[0],pts[3]],.024,SILVER,SAIL+IRON,5)
        rail([f.mix(pts[0],pts[3],.185),f.mix(pts[1],pts[2],.185)],
             .012,WHITE,SAIL+LIGHT,5)
    signal((s*3.557,2.469,4.807),s,SAIL)
    # Fixed low wing with a split amber navigation bar.
    leaf=[(s*1.304,-.221,1.693),(s*2.201,-.279,1.653),(s*4.3,-.457,3.736),
          (s*4.21,-.451,4.604),(s*2.402,-.303,4.298),(s*1.32,-.212,3.687)]
    shield(leaf,SALT,CERAMIC,(0,.133,0),GUN,IRON)
    rail(leaf,.045,TEAL,ENAMEL,7,True)
    for j in range(2):
        a = (s*(3.812+j*.203),-.273-.019*j,3.444+j*.182)
        b = (s*(3.707+j*.203),-.266-.019*j,4.523+j*.043)
        rail([a,b],.029,TEAL,STRIPE)
    with f.place((s*3.014,-.385,0)):
        lathe(f.O,f.Z,[(2.085,.197),(2.246,.324),(3.621,.395),
                      (4.049,.343),(4.22,.262)],SALT,CERAMIC,10)
        bell((0,0,4.886),.454,TEAL,AQUA)
        jet((0,.015,2.066),REVERSE,.161,True)


def prism():
    # A long diamond section cut away beneath the pilot. There is a visible
    # break between the forward medical cabin and the aft solar engine.
    skin = [(-6.043,.125,-.358,.162,.95),(-5.733,.617,-.389,.387,1.),
            (-5.083,1.202,-.418,.561,.87),(-4.284,1.483,-.453,.683,.81),
            (-3.702,1.664,-.223,.814,.79),(-3.327,1.659,-.003,1.223,.658),
            (-1.405,1.642,.048,1.321,.674),(-1.181,1.697,.026,1.351,.654),
            (.933,1.752,-.004,1.427,.742),(1.339,1.786,.002,1.398,.688),
            (3.491,1.486,.034,1.374,.885),(3.707,1.416,.008,1.321,.944),
            (4.254,1.104,.029,1.096,.924),(4.55,.917,.002,.918,.986)]
    loft(skin,[(BRASS,BELL),TEAL,SALT,(STRIPE,AQUA),SALT,SALT,TEAL,
               SALT,(IRON,GUN),SALT,TEAL,SALT,(IRON,SEAM)],n=12,hard=True)
    for k in (1,4,7,10,12):
        frame_band(skin[k],.04,TEAL if k==4 else BELL,n=12)
    base = [(-1.187,-.269),(-.429,-1.233),(.429,-1.233),(1.187,-.269),
            (1.141,.696),(.774,1.012),(-.774,1.012),(-1.141,.696)]
    roof = [(-1.007,.058),(-.512,-.481),(.512,-.481),(1.007,.058),
            (.996,.656),(.703,.948),(-.703,.948),(-.996,.656)]
    with f.place((0,.346,-4.475)):
        cockpit((0,-.129,.056),.876)
        windshield(base,roof,.943,STEEL,SALT,(0,3,4,7))
        f.rounded((0,1.041,.319),(1.132,.114,.938),TEAL,ENAMEL,.192,.044,2)
        for j in (-1,0,1):
            f.box((j*.312,1.099,.288),(.138,.039,.562),AQUA,LIGHT,.012)
    for s in SIDES:
        # Cantilever from the hull to the faceted windscreen sill.
        shield([(s*.137,-.165,-5.862),(s*.629,.19,-5.488),
                (s*1.392,.341,-4.366),(s*1.31,.318,-3.527),
                (s*.171,.279,-3.584)],SALT,CERAMIC,(0,-.27,0),TEAL,ENAMEL)
        rail([(s*.173,-.192,-5.866),(s*.68,.112,-5.497),
              (s*1.322,.168,-4.619),(s*1.572,.183,-3.644)],.065,BELL,BRASS,8)
        # Follow the lower chine to keep the light strip off the brake jet.
        edge = [section(row,12)[11] for row in skin[:5]]
        rail([(s*u,v,z) for u,v,z in edge],.034,AQUA,LIGHT,7)
        # A ceramic seed case on either side of the upper drive.
        with f.place((s*1.277,.241,0)):
            lathe(f.O,f.Z,[(1.514,.24),(1.686,.554),(2.087,.654),
                          (3.617,.588),(4.092,.419),(4.233,.158)],TEAL,ENAMEL,12)
            for z,r in ((1.984,.658),(2.842,.647),(3.616,.604)):
                ring((0,0,z),f.Z,r,.047,SALT,CERAMIC,12,6)
            for k in range(4):
                a = (k+.53)*pi/5.
                rail([(s*r*sin(a),r*cos(a),z) for r,z in ((.656,2.056),(.627,2.914),(.593,3.67))],
                     .026,BELL,BRASS)
        petals(s)
        jet((s*1.319,-.431,-4.946),f.norm((.59*s,-.05,-.85)),.183,True)
        jet((s*3.082,-.813,3.244),(0,-1,0),.184)
        signal((s*4.285,-.414,4.078),s)
        # Raised caduceus petal sign on the cabin cheeks.
        with f.place((s*1.587,-.277,-4.12)):
            disc((-.236*s,0,0),(s,0,0),.311,.225,TEAL,ENAMEL,14)
            for a in (0,pi/3.,-pi/3.):
                with f.place(f.O,f.pitch(a)):
                    f.ell(f.O,(.033,.082,.249),SALT,CERAMIC,10,4,.13)
            disc((s*.027,0,0),(s,0,0),.086,.033,BELL,BRASS,9)
    bell((0,0,5.668),.945,TEAL,AQUA)
    girders()


def impeller():
    # Rotor blades are separate from the fixed lip and stator vanes.
    # Their common XY bearing lies exactly on the main shaft.
    with f.place((0,-.16,0)):
        lathe(f.O,f.Z,[(3.546,1.298),(3.886,1.627),(4.427,1.77),
                      (5.008,1.671),(5.213,1.539),(5.26,1.378),
                      (5.113,1.28),(4.297,1.217),(4.121,1.06)],DEEPSEA,ENAMEL,28)
        for z,r,w,c in ((3.945,1.658,.062,BELL),(4.393,1.754,.08,SALT),
                        (4.954,1.692,.037,AMBER),(5.259,1.451,.041,COPPER)):
            ring((0,0,z),f.Z,r,w,c,BRASS,28)
        disc((0,0,4.259),f.Z,1.236,.184,INK,IRON,24)
        ring((0,0,4.472),f.Z,.937,.068,AQUA,DRIVE,28)
        for j in range(10):
            with f.place(f.O,f.roll(tau*j/10)):
                shield([(.248,-.052,4.77),(.979,-.294,4.844),
                        (1.221,-.159,4.976),(1.211,.016,5.041),
                        (.852,.103,5.037),(.275,.154,4.948)],
                       SALT if j%2 else BELL,TURBINE+CERAMIC,(0,0,.058),GUN,TURBINE+IRON)
                f.box((1.702,0,4.549),(.16,.159,.625),GUN,IRON,.044)
        lathe(f.O,f.Z,[(4.29,.202),(4.759,.367),(5.059,.361),(5.28,.242),(5.341,.079)],
              OCHRE,TURBINE+ENAMEL,16)
        disc((0,0,5.306),f.Z,.14,.042,AQUA,DRIVE,12)
        for i in range(4):
            a = tau*i/4.+.786
            plume((.986*cos(a),.986*sin(a),5.073),f.Z,.257,.809,AQUA,EXHAUST)


def sounding():
    # Mantled round vessel with a forward observation bell, ring-drive,
    # a pair of sounding floats and a suspended pressure sampler.
    skin = [(-3.953,1.303,.09,1.246,1.),(-3.794,1.507,.072,1.413,1.),
            (-3.648,1.574,.04,1.536,.983),(-3.391,1.694,.019,1.522,.966),
            (-2.951,1.713,.052,1.475,.942),(-1.36,1.681,.034,1.407,.931),
            (-1.074,1.861,.032,1.499,.847),(.009,1.918,.026,1.466,.83),
            (1.292,1.897,.019,1.45,.929),(1.576,1.835,.011,1.486,.942),
            (3.42,1.696,-.049,1.428,.982),(3.862,1.43,-.166,1.313,1.)]
    loft(skin,[SEAM,OCHRE,(BRASS,BELL),SALT,OCHRE,(IRON,GUN),
               DEEPSEA,DEEPSEA,SALT,DEEPSEA,GUN],n=28)
    for k in (1,3,6,9,10):
        frame_band(skin[k],.064,COPPER if k%2 else BELL,n=28)
    p=(0,.09,-3.93)
    glass_bell(p,1.44,1.716)
    cockpit((0,-.572,-4.596),.958)
    f.ell((0,-.712,-4.438),(.935,.188,.791),GUN,IRON,18,6,.32)
    for s in SIDES:
        axis=(s,0,0)
        # Forward lamp yokes stay inside the hatch sweep.
        rail([(s*1.023,-.283,-3.33),(s*1.478,-.62,-3.863),
              (s*1.39,-.709,-4.31)],.121,SEAM,IRON,9)
        lathe((s*1.39,-.709,-4.218),REVERSE,[(-.116,.24),(.224,.288),(.262,.232)],
              OCHRE,ENAMEL,14)
        disc((s*1.39,-.709,-4.48),REVERSE,.187,.038,WHITE,LIGHT,12)
        f.cyl((s*1.39,-.709,-4.218),(s*1.203,-1.013,-4.047),.146,STEEL,IRON,8)
        jet((s*1.232,-1.056,-4.103),f.norm((.282*s,-.418,-.85)),.199,True)
        rail([(s*1.407,-.83,-3.691),(s*1.223,-1.181,-4.041),
              (s*.687,-1.422,-4.279),(0,-1.52,-4.321)],.066,BELL,BRASS,7)
        x=2.138*s
        with f.place((x,-.831,0)):
            lathe(f.O,f.Z,[(-.66,.112),(-.506,.341),(-.167,.521),(.053,.598),
                          (2.961,.611),(3.387,.51),(3.641,.297),(3.687,.113)],OCHRE,ENAMEL,18)
            for z,r in ((.056,.609),(.519,.621),(2.476,.64),(2.894,.622)):
                ring((0,0,z),f.Z,r,.055,SALT,CERAMIC,16)
            for j in range(7):
                with f.place(f.O,f.roll(j*tau/7)):
                    rail([(.595,0,.262),(.614,0,2.769)],.028,COPPER,BRASS)
            rail([(s*.26,-.529,-.362),(s*.22,-.966,.182),
                  (s*.264,-1.182,1.255),(s*.277,-1.141,2.757),
                  (s*.26,-.943,3.023),(s*.198,-.534,3.24)],.088,GUN,IRON,7)
            for z in (1.017,2.478):
                f.beam((.0,-.292,z),(.245*s,-1.138,z),.133,.241,STEEL,IRON,.047)
        for z in (.02,2.583):
            f.beam((1.196*s,-.412,z),(x,-.734,z),.401,.465,DEEPSEA,IRON,.069)
        # Nested receiver horns with insulated outer baskets, aft of the pads.
        a=(s*2.168,.19,2.739)
        lathe(a,axis,[(-.923,.524),(-.368,.847),(.17,.987),(.519,.886),
                      (.643,.77),(.747,.719)],SALT,CERAMIC,20)
        ring(f.add(a,(s*.529,0,0)),axis,.867,.065,DEEPSEA,ENAMEL,20)
        studs(f.add(a,(s*.737,0,0)),axis,.652,.036,13)
        portlight(f.add(a,(s*.75,0,0)),axis,.509,False,COPPER,sides=20)
        for j in range(4):
            with f.place(a,f.pitch(pi/4+j*pi/2)):
                rail([(s*.056,1.007,0),(s*.593,1.067,0),
                      (s*1.029,.61,0),(s*1.124,.362,0)],.062,OCHRE,ENAMEL)
        ring((s*3.282,.19,2.739),axis,.411,.063,BELL,BRASS,16)
        # A brace runs down to each service flotation chamber.
        rail([(s*2.122,.986,2.74),(s*2.356,1.587,2.79),
              (s*1.634,1.779,2.79),(s*1.33,.846,2.79)],.119,COPPER,BRASS,8)
        signal((s*3.307,.19,2.348),s)
        jet((s*2.555,-1.206,2.33),f.norm((s*.61,-.833,0)),.17)
    impeller()
    girders()


YARDS={"cinder":cinder,"prism":prism,"sounding":sounding}
