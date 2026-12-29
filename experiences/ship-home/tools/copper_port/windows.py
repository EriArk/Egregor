# SPDX-License-Identifier: GPL-3.0-or-later
"""The watch board, bypass cutaway and slotted tools of the on-duty fitter."""
from joinery import *

FACE = (-.925, 1.748, .187)
PUMP = (-1.286, 1.12, .445)


def rim_bolt(p, radius, n, phase=0.):
    for i in range(n):
        a=tau*i/n+phase
        cap((p[0]+radius*sin(a),p[1]+radius*cos(a),p[2]),.033,.029,IVORY,metal,5)


def elbow(p, r, side):
    x,y,z=p
    tube([(x,y,z),(x,y+.176,z),(x+.064*side,y+.26,z),
          (x+.16*side,y+.30,z),(x+.35*side,y+.30,z)],r,COPPER,metal,8)
    cap((x,y+.182,z),r*1.31,r+.056,GILT,metal,8)


def post(x, y, z, h):
    paint((x,y+h/2,z),(.146,h,.186),TEAL,enamel,.022)
    bar((x,y+.5*h,z+.1),(.046,h*.97,.026),COPPER,metal)
    for f in (.12,.23,.87):
        bar((x,y+h*f,z),(.222,.065,.248),GILT,metal)


def board():
    """Model train diagram in a wooden wheelhouse, legible without text."""
    left,right=-2.139,1.49
    paint((-.33,.32,-.075),(3.86,.64,.79),NAVY,enamel,.074)
    paint((-.33,.565,.0),(3.96,.173,.916),TEAK,wood,.045)
    bar((-.33,.528,.463),(3.878,.031,.024),GILT,metal)
    for j in range(8):
        x=-1.932+.46*j
        bar((x,.288,.324),(.403,.31,.036),WHITE,hull)
        bar((x,.302,.343),(.046,.151,.029),IVORY)
    paint((-.33,1.733,-.075),(3.647,2.226,.178),CEDAR,wood,.062)
    bar((-.33,1.762,.03),(3.543,2.085,.045),"122437",plain)
    for x in (left,right):
        post(x,0,-.059,3.04)
        torch((x,3.079,-.052),.787)
    for y in (.73,2.775):
        bar((-.33,y,.085),(3.71,.063,.101),GILT,metal)
    for x in (-1.996,.099,1.329):
        bar((x,1.75,.08),(.044,2.019,.057),COPPER,metal)
    # Dial zero is physically up. The raised triangular needle is independent.
    dial(FACE,.918,BUCKLE,"173343")
    x,y,z=FACE
    rim((x,y,z+.024),.551,.019,TEAL,enamel,28)
    rim((x,y,z+.026),.643,.01,GILT,metal,28)
    rim_bolt((x,y,z+.021),.799,8,pi/8)
    for j in range(8):
        with move(FACE,roll(j*pi/4)):
            cap((0,.54,.04),.085,.022,GILT,metal,8)
            cap((0,.54,.063),.048,.018,SEA,enamel,8)
    # A seed star engraved under the glass.
    for i in range(4):
        with move(FACE,roll(pi*.125+i*pi/4)):
            bar((0,0,.021),(.014,.86,.008),FOAM,metal)
    # Three connected line icons. The orchard disc and the under-water
    # workings are separate sources, and only one dispatch route is live.
    track=[(.46,2.38,.105),(1.,2.05,.105),(.554,1.56,.105),(.983,1.114,.105)]
    tube(track,.036,WHITE,status,6)
    for i,(u,v,w) in enumerate(track):
        cap((u,v,w-.032),.211,.066,TEAL,enamel,12)
        rim((u,v,w+.041),.185,.021,GILT,metal,12)
        if i==0:
            wave((u,v,w+.072),.137)
        if i==1:
            for s in SIDES:
                blade((u,v-.032,w+.085),(u+.142*s,v+.091,w+.085),.047,"53ba84","dfff7b",.01,display)
            bar((u,v-.048,w+.078),(.017,.136,.011),GILT,metal)
        if i==2:
            for s in SIDES:
                beam((u-.102*s,v-.082,w+.068),(u,v+.094,w+.068),.04,OIL,glow)
        if i==3:
            rim((u,v,w+.084),.079,.021,WAVE,glow,10)
            beam((u,v-.063,w+.074),(u,v+.071,w+.072),.02,IVORY)
    for j in range(5):
        bar((.286+j*.212,.876,.109),(.114,.074,.037),WHITE,lamp)
    # A hood, brass shade and two quills above the timetable.
    paint((-.326,2.876,0),(4.04,.171,.75),WHITE,hull,.054)
    bar((-.326,2.825,.387),(3.941,.027,.028),OIL,glow)
    for i in range(8):
        x=-2.+.478*i
        beam((x,2.927,.345),(x,3.277,-.313),.078,GILT,metal)
    k.panel((-2.311,2.93,.345),(1.659,2.93,.345),(1.659,3.278,-.31),(-2.311,3.278,-.31),WHITE,trim)
    for z0 in (-.182,.119):
        bar((-.336,.722,z0),(3.376,.079,.236),IVORY,wood)
    # A sturdy repeater on the far side.
    bar((-.33,1.794,-.22),(3.41,1.982,.126),TEAL)
    for i in range(7):
        bar((-1.72+.467*i,1.68,-.311),(.071,1.641,.097),IRON)
    for h in (1.,2.47):
        pipe((-1.944,h,-.395),(1.231,h,-.395),.046)


def needle():
    # Origin at the centre arbor, local +Y points to the selected notch.
    cap((0,0,-.073),.159,.179,BUCKLE,metal,12)
    cap((0,0,.106),.105,.032,WHITE,reveal,12)
    tube([(0,-.325,0),(0,.191,0),(0,.526,0),(0,.793,0)],
         [.077,.033,.109,.008],OIL,glow,6)
    rim((0,.535,.016),.135,.022,WHITE,reveal,16)
    cap((0,.535,.048),.044,.053,WHITE,reveal,8)


def arm():
    """The block signal lowers across the line when ore is delayed."""
    cap(O,.104,.12,COPPER,metal,12)
    bar((.314,0,.071),(.677,.096,.047),WHITE,status)
    cap((.665,0,.064),.144,.041,NAVY,enamel,14)
    rim((.665,0,.118),.131,.021,IVORY,metal,14)
    bar((.665,0,.124),(.195,.061,.021),WHITE,status)


def wrench():
    # Curved open jaws, striped handle, hexagonal box at the heel.
    paint((0,0,0),(.038,.221,.033),CEDAR,wood,.006)
    for h in (-.104,-.048,.055,.097):
        bar((0,h,0),(.043,.017,.037),GILT,metal)
    bar((0,.133,0),(.035,.069,.026),IVORY,metal)
    rim((0,-.135,0),.026,.009,GILT,metal,8)
    for s in SIDES:
        beam((0,.143,0),(.043*s,.184,0),.024,IVORY,metal)
        beam((.043*s,.183,0),(.038*s,.233,0),.026,IVORY,metal)
    cap((0,.13,.011),.014,.008,TEAL,enamel,6)


def coupler():
    # A brass fitting presented to the customer. Both spigots are bored.
    turn(O,[(-.076,.022),(-.062,.04),(-.043,.033),(.043,.033),(.058,.044),
            (.083,.046),(.084,.028),(.059,.026)],COPPER,metal,10,False)
    cap((0,.043,.03),.038,.038,SEA,enamel,10)
    rim((0,.043,.064),.034,.006,GILT,metal,10)
    bar((0,.043,.071),(.033,.006,.004),WAVE,glow)


def meter(p, r):
    dial(p,r,NAVY,IVORY,10)
    x,y,z=p
    rim((x,y,z+.018),r*.68,.008,TEAL,enamel,14)
    cap((x,y,z+.018),r*.15,.036,RED,enamel,7)


def ticker():
    bar((0,.064,0),(.023,.17,.014),RED,enamel)
    cap((0,.145,0),.021,.021,BUCKLE,metal,6)


def wheel():
    cap((0,0,-.046),.104,.163,COPPER,metal)
    cap((0,0,.118),.064,.023,GILT,metal,8)
    for i in range(7):
        with move(O,roll(i*tau/7)):
            beam((0,.052,0),(.077,.228,.006),.042,GILT,metal,.081)
            beam((.076,.224,.0),(.041,.318,.023),.051,IVORY,metal,.096)
            bar((.042,.317,.071),(.039,.04,.024),WAVE,glow)
    rim((0,0,0),.332,.031,COPPER,metal,24)


def bench():
    # A split counter leaves a full recess for a real SDK worker.
    for x,w in [(-1.265,1.408),(1.036,1.144)]:
        paint((x,.352,.182),(w,.696,.912),WHITE,hull,.062)
        paint((x,.713,.18),(w+.107,.108,1.03),TEAK,wood,.025)
        bar((x,.695,.704),(w+.079,.028,.015),GILT,metal)
        for j in range(3):
            bar((x,.166+.193*j,.668),(w-.181,.149,.066),TEAL)
            bar((x,.187+.193*j,.71),(.273,.032,.029),GILT,metal)
    for x in (-2.059,1.747):
        post(x,0,-.268,2.878)
    paint((-.142,1.361,-.365),(3.821,2.741,.138),CEDAR,wood,.046)
    for j in range(8):
        bar((-1.763+j*.464,1.46,-.267),(.448,2.361,.084),TEAL if j%2 else NAVY)
    for y in (.383,1.652,2.507):
        bar((-.141,y,-.154),(3.824,.093,.136),GILT,metal)
    paint((-.144,2.741,0),(4.203,.189,1.275),WHITE,hull,.041)
    bar((-.144,2.646,.56),(4.173,.058,.092),OIL,glow)
    bar((-.144,2.884,.067),(3.582,.105,.744),IVORY)
    # Feed from the main receiver to the top flange, with pressure taps.
    tube([(-1.786,.823,.319),(-1.786,1.741,.319),(-1.679,1.864,.319),
          (-1.27,1.864,.319),(-1.27,1.448,.319)],.088,COPPER,metal,9)
    for x in (-1.784,-1.272):
        cone((x,1.552,.319),(x,1.616,.319),.111,GILT,metal,10)
    x,y,z=PUMP
    cap((x,y,z-.309),.438,.397,SEA,enamel,24)
    rim((x,y,z+.101),.391,.055,COPPER,metal,24,6)
    cap((x,y,z+.089),.358,.017,WHITE,stream,24)
    rim_bolt((x,y,z+.142),.397,8)
    pipe((x,1.66,.0),(x,2.09,.0),.082)
    meter((-1.29,2.143,.226),.239)
    # Spares and teal fluid vials sit within removable brass bands.
    for i in range(3):
        x=.694+i*.339
        turn((x,.783,.212),[(0,.107),(.065,.148),(.54,.144),(.631,.092),(.706,.074)],
             WHITE,stream if i!=1 else glass,10)
        for y in (.861,1.329,1.466):
            turn((x,y,.212),[(0,.153 if y<1.4 else .092),(.044,.157 if y<1.4 else .092)],GILT,metal,10)
        bar((x,1.13,.364),(.031,.218,.016),IVORY,glow)
    for x in (.591,.914,1.211,1.516):
        for s in SIDES:
            beam((x,2.184,-.028),(x+.084*s,2.294,-.028),.037,IVORY,metal)
        beam((x,1.88,-.029),(x,2.194,-.029),.049,COPPER,metal)
        rim((x,1.845,-.029),.051,.014,IVORY,metal,8)
    # Hanging crest and intake seen from the return lane.
    cap((0,2.16,-.204),.332,.126,SEA,enamel,16)
    rim((0,2.16,-.073),.292,.026,GILT,metal,16)
    wave((0,2.16,-.024),.205,WHITE,union)
    for i in range(7):
        bar((-1.54+i*.469,1.346,-.472),(.349,1.911,.119),WHITE,hull)
    for y in (.806,1.68):
        pipe((-1.653,y,-.611),(1.392,y,-.611),.054)
