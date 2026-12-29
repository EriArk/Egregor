# SPDX-License-Identifier: GPL-3.0-or-later
"""Atlas boarding jetty. Pad-local axes, +X towards the public transfer desk."""
from joinery import *
from hall.waiting import suitcase
from west.fittings import foliage, sconce
from hall.metalwork import ferry_icon
from cabins import glass

DECK_X, DECK_Z = 12.2, 13.5
DESK_Z = 1.40
PLAZA_END = 21.72


def pylons():
    # Warning lamps are outside the clear flight box, and sit directly on
    # corner posts, with a second illuminated skirt visible from below.
    for sx in SIDES:
        for sz in SIDES:
            with place((sx*11.731,0,sz*13.026)):
                turn(O,[(-3.974,.09),(-3.244,.546),(-.9,.556),(-.336,.489),(.305,.428),
                        (1.733,.335),(1.896,.281),(1.941,.378)],GLAZE,COAT,12)
                for y,r in ((-2.986,.567),(.226,.484),(1.496,.366),(1.941,.402)):
                    band(r,y,.103,.142,GOLD,ALLOY,12)
                turn(O,[(1.975,.327),(2.501,.336),(2.657,.182),(2.698,.052)],
                     LAMP if sz>0 else ICE,LIGHT,12)
                turn(O,[(-3.537,.372),(-3.324,.511)],LAMP,LIT,12,False)
                for j in range(4):
                    with place(O,yaw(j*pi*.5)):
                        tube([(0,1.85,.364),(0,2.412,.359),(0,2.593,.29),(0,2.739,0)],
                             .033,COPPER,ALLOY,5)
                cyl((0,2.69,0),(0,3.789,0),.032,GOLD,ALLOY,6)


def rail(a,b):
    start, end = (a[0],0,a[1]), (b[0],0,b[1])
    count=max(1,round(length(sub(start,end))/2.26))
    for i in range(count+1):
        x,_,z=mix(start,end,i/count)
        box((x,.469,z),(.127,1.198,.127),STEEL,ALLOY,.021)
        box((x,.957,z),(.162,.097,.162),GOLD,ALLOY,.024)
    for h,w,d,c,mat in ((.094,.191,.146,NAVY,ENAMEL),(.408,.056,.089,COPPER,ALLOY),
                        (.688,.041,.079,COPPER,ALLOY),(1.042,.095,.111,GOLD,ALLOY)):
        beam(madd(start,Y,h),madd(end,Y,h),w,d,c,mat,.018)
    for i in range(count):
        p=mix(start,end,(i+.08)/count)
        q=mix(start,end,(i+.42)/count)
        beam(madd(p,Y,.133),madd(q,Y,.133),.056,.179,LAMP,LIT,0)


def runway():
    # 24.4 by 27 metres at y=0. Recessed optical trim stays flush and
    # makes the orientation legible from inside and outside a ship.
    table((0,-.37,0),(DECK_X*2,.692,DECK_Z*2),NAVY,ENAMEL,.296,.132)
    for i in range(10):
        x=(i-4.5)*2.42
        for j in range(10):
            z=(j-4.5)*2.692
            table((x,-.053,z),(2.401,.106,2.673),shade("646b7d",.98+.024*((i*7+j)%4)),FLOOR,.069,.021,1)
            for side in SIDES:
                bolt((x+side*1.068,.002,z+side*1.201),Y,.034,INK)
    for s in SIDES:
        for x,w,c,m in ((9.807,.071,GOLD,ALLOY),(9.994,.147,IVORY,ENAMEL),(10.268,.169,NAVY,ALLOY)):
            box((s*x,.007,0),(w,.013,22.698),c,m,0)
            box((0,.007,s*(x+1.4)),(19.55,.013,w),c,m,0)
        for i in range(11):
            z=(i-5)*2.019
            box((s*10.281,.018,z),(.082,.012,1.27),ICE if z<0 else LAMP,LIGHT,0)
            box(((i-5)*1.794,.018,s*11.668),(1.063,.012,.089),ICE if s<0 else LAMP,LIGHT,0)
        with place((0,.013,0),pitch(-pi*.5)):
            for i in range(3):
                stroke([(s*.068,7.87+i*1.129),(s*2.226,6.89+i*1.129)],.206,IVORY,LIT)
        rail((-12.086,13.363*s),(12.083,13.363*s))
    rail((-12.086,-13.363),(-12.086,13.363))
    for z,stop in ((-13.363,-.918),(13.363,3.718)):
        rail((12.086,z),(12.086,stop))
    for i in range(4):
        with place(O,yaw(i*pi*.5)):
            for r,width,mat,color in ((7.714,.234,COAT,GLAZE),(7.964,.04,ALLOY,GOLD)):
                ring(r,[(-width,.007),(width,.007),(width,.019),(-width,.019)],color,mat,18,.081,pi*.5-.081)
    # Solid footings under the outer rail. The truss behind the desk plugs
    # into the corresponding socket on each of the three host structures.
    for z in (-12.326,-6.,0.,6.,12.326):
        truss((-11.76,-1.691,z),(11.76,-1.691,z),1.883,.224,9)
    for x in (-11.73,-5.,5.,11.73):
        truss((x,-1.637,-13.018),(x,-1.637,13.018),1.841,.231,12)
    for z in (-6.,6.):
        truss((5.,-2.339,z),(20.74,-2.339,z),1.613,.263,7)
        pipe([(5,-1.634,z),(6.734,-3.385,z),(19.019,-3.385,z),(20.834,-2.479,z)],.19)
    pylons()


def shelter():
    table((16.94,-.278,DESK_Z),(9.56,.554,13.),STEEL,ALLOY,.151,.051)
    for i in range(8):
        for j in range(10):
            table((12.777+i*1.182,-.036,DESK_Z+(j-4.5)*1.283),(1.162,.08,1.266),
                  shade(WOOD_DARK,.94+.047*((j*3+i)%4)),WOOD,.043,.017,1)
    for s in SIDES:
        # A twin line leads from the right side of a parked ship directly to
        # the presentation face. The return side uses a different inlay.
        for z,d,c,m in ((.949,.07,GOLD,ALLOY),(1.03,.077,INK,ENAMEL),(1.109,.033,IVORY,LIT)):
            box((14.57,.013,DESK_Z+s*z),(7.128,.011,d),c,m,0)
        with place((0,.016,DESK_Z),pitch(-pi*.5)):
            for i in range(4):
                x=10.869+i*1.596
                stroke([(x,.59*s),(x+.392,.02*s)],.093,IVORY,LIT)
        z=DESK_Z+s*6.358
        rail((12.106,z),(21.572,z))
        # Glazed side screens break the wind, keeping the skyline visible.
        for i in range(3):
            x=13.727+i*3.106
            glass((x,1.317,z),3.107,2.37)
            box((x-1.554,1.244,z),(.088,2.499,.086),COPPER,ALLOY,.011)
        box((16.834,2.49,z),(9.361,.096,.117),GOLD,ALLOY,.014)
    rail((21.572,DESK_Z-6.358),(21.572,DESK_Z+6.358))
    for s in SIDES:
        for j in range(2):
            x=14.609+j*4.39
            z=DESK_Z+s*4.969
            # An actual waiting bay, out of the route to the service counter.
            with place((x,0,z),yaw(pi if s>0 else 0)):
                table((0,.174,0),(2.424,.349,.607),GLAZE,COAT,.096,.029)
                for k in range(3):
                    rounded(((k-1)*.761,.389,.039),(.746,.131,.593),"537181",CANVAS,.057,.039,3)
                    panel(((k-1)*.761,.671,-.227),(.753,.546,.178),"475977",CANVAS,.091)
                for edge in SIDES:
                    box((edge*1.157,.42,.01),(.079,.443,.655),GOLD,ALLOY,.031)
                box((0,.113,.319),(2.103,.046,.027),LAMP,LIT)
        with place((16.804,0,DESK_Z+s*5.347)):
            turn(O,[(0,.239),(.56,.395),(.624,.346)],GLAZE,COAT,14)
            band(.36,.623,.042,.064,GOLD,ALLOY,14)
            foliage((0,.619,0),1.097,.367,5443+s,flowers=True)
    with place((15.92-2.931,0,5.415-16.606)):suitcase()
    with place((19.034,0,DESK_Z),yaw(-pi*.5)):
        for s in SIDES:
            # The canopy sits on four visible hollow standards.
            for z in (-1.729,1.228):
                x=s*2.762
                turn((x,0,z),[(0,.253),(.233,.253),(.352,.183),(2.551,.144),(2.842,.298),
                              (3.204,.315)],GLAZE,COAT,12)
                for y in (.3,2.527):
                    cyl((x,y,z),(x,y+.072,z),.217,GOLD)
                cyl((x,.501,z),(x,2.313,z),.119,COPPER,ALLOY,10)
                box((x,1.441,z+.18),(.073,1.51,.048),LAMP,LIGHT)
                beam((x,2.313,z),(s*1.974,3.062,z),.117,.131,GOLD,ALLOY)
        table((0,3.241,-.24),(6.781,.439,3.916),GLAZE,COAT,.621,.089)
        table((0,3.063,-.24),(6.692,.129,3.843),GOLD,ALLOY,.601,.061)
        table((0,2.979,-.24),(5.904,.113,3.441),NAVY,ENAMEL,.491,.037)
        for x in (-1.849,0.,1.849):
            table((x,2.896,-.257),(.984,.073,2.504),IVORY,LIGHT,.315)
        panel((0,3.153,1.736),(4.544,.611,.162),GOLD,ALLOY,.293)
        panel((0,3.153,1.837),(4.432,.532,.086),NAVY,ENAMEL,.246)
        # Existing ferry icon and a luminous route line mark boarding.
        for s in SIDES:
            with place((s*1.692,3.176,1.89)):ferry_icon(O,.724)
            for j in range(3):
                panel((s*(.467+j*.314),3.138,1.886),(.239,.051,.041),ICE,LIT,.022)
        with place((0,3.177,1.911)):spoke(O,.321,IVORY,COPPER)
        # Freestanding fascia faces -X. Its centre is the interaction anchor.
        table((0,.436,.237),(3.791,.866,.978),GLAZE,COAT,.204,.049)
        table((0,.822,.222),(3.928,.096,1.089),GOLD,ALLOY,.194)
        table((0,.872,.227),(3.996,.056,1.134),WOOD_DARK,WOOD,.186)
        for s in SIDES:
            panel((s*1.347,.364,.726),(.71,.428,.107),INK,ENAMEL,.067)
            for j in range(4):
                box((s*1.347,.236+j*.086,.79),(.634,.039,.071),COPPER,ALLOY)
        panel((0,.514,.692),(1.404,.371,.163),GOLD,ALLOY,.138)
        panel((0,.523,.78),(1.287,.279,.063),NAVY,ENAMEL,.084)
        for j in range(3):
            box((0,.463+j*.067,.817),(.961-.193*j,.024,.017),ICE,LIT,0)
        # A physical ticket reader with a slot and a pair of pilot LEDs.
        with place((0,.998,.677),pitch(-.193)):
            panel(O,(.945,.373,.243),NAVY,ENAMEL,.096)
            panel((0,.024,.129),(.716,.131,.051),GOLD,ALLOY,.063)
            panel((0,.026,.162),(.623,.069,.027),INK,ENAMEL,.032)
            box((0,.034,.173),(.419,.031,.018),LAMP,LIT,0)
            for s in SIDES:disc((s*.399,.063,.133),.029,ICE,LIGHT,.013,9)
        for s in SIDES:
            turn((s*1.43,.906,.282),[(0,.165),(.063,.161),(.116,.087),(.216,.07)],COPPER,ALLOY,14)
            ell((s*1.43,1.139,.282),(.146,.174,.146),LAMP,LIGHT,12,7)
            panel((s*2.763,1.482,1.433),(.413,.622,.136),NAVY,ENAMEL,.116)
            sconce((s*2.763,1.485,1.537))


def socket():
    # In OuterPort coordinates. A low gangway carries the jetty outboard of
    # all three station profiles, with no arm over the moving ship.
    for z in (-3.8,3.8):
        truss((-94.63,-1.53,z),(-12.,-5.52,z),1.912,.345,19)
        pipe([(-93.5,-1.633,z),(-90.2,-3.616,z),(-25.4,-7.41,z),(-12.51,-5.11,z)],.426)
    for i in range(11):
        x=-89.267+i*6.935
        y=-1.42-.339*i
        box((x,y,0),(6.91,1.794,7.723),STEEL,ALLOY,.231)
        for s in SIDES:
            box((x,y,s*3.972),(5.778,.376,.317),ICE,LIT,0)
    for x in (-85.,-71.,-54.):
        truss((x,-3.12,-3.84),(x,-3.12,3.84),1.52,.261,4)


def distant_pad():
    # The cruise mesh keeps the silhouette of the outer apron even after
    # the near hardware is culled. These plates nest inside the real slabs.
    with place((-112.,0.,0.)):
        box((0,-.36,0),(24.13,.352,26.58),STEEL,ALLOY,.09)
        box((16.89,-.249,DESK_Z),(9.37,.286,12.63),COPPER,ALLOY,.079)
        box((19.27,3.226,DESK_Z),(3.702,.244,6.445),GLAZE,COAT,.082)
        box((18.801,.401,DESK_Z),(.819,.768,3.605),NAVY,ENAMEL,.07)
        for s in SIDES:
            box((12.075*s,-.756,0),(.132,.144,22.428),ICE,LIT,0)
            box((0,-.756,s*13.364),(20.559,.144,.136),ICE if s<0 else LAMP,LIT,0)
            for x in (-11.73,11.73):
                cyl((x,-2.24,s*13.026),(x,2.42,s*13.026),.206,LAMP if s>0 else ICE,LIT,6)
            for x in (17.806,20.763):
                cyl((x,0,DESK_Z+s*2.762),(x,3.28,DESK_Z+s*2.762),.122,STEEL,ALLOY,6)
