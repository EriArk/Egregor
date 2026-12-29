# SPDX-License-Identifier: GPL-3.0-or-later
"""Pressure shell and walkable interior. Every opening has one matching room."""
from joinery import *
from hall.collar import service_panel
from hall.metalwork import corners, plaque
from hall.waiting import pad
from west.fittings import sconce

# Roof sockets and window rows agree with the hull in scripts/anchorages/rooms.gd.
SILL, HEAD = .68, 2.77
WINDOWS = ((15.02,3.84),(18.86,3.84),(23.60,5.84))


def glass(p, w, h):
    m = meshes[GLASS]
    m.quad(*[m.vertex(add(p,(x*w*.5,y*h*.5,0)),Z,"7893ce",x,y)
             for x,y in ((-1,-1),(-1,1),(1,1),(1,-1))])


def window(center, span):
    # +Z faces the aisle. Structural returns sandwich the glass at both sides.
    w, h = span-1.38, HEAD-SILL
    y = (SILL+HEAD)*.5
    with place((center,0,0)):
        box((0,SILL*.5,0),(span,SILL,.273),NAVY,ENAMEL,0)
        box((0,3.012,0),(span,.484,.273),GLAZE,COAT,0)
        for s in SIDES:
            box((s*(span-.69)*.5,y,0),(.692,h,.273),GLAZE,COAT,0)
            with place(O,yaw(pi if s<0 else 0)):
                corners((0,y,.018),w,h,.36,NAVY)
                rim((0,y,.159),w,h,.36,.062,.166,NAVY,ENAMEL,.015,5)
                rim((0,y,.176),w+.11,h+.11,.415,.049,.073,GOLD,ALLOY,.015,5)
                for edge in SIDES:
                    x = edge*(span*.5-.134)
                    panel((x,1.663,.147),(.226,2.919,.156),NAVY,ENAMEL,.108)
                    panel((x,1.681,.231),(.115,2.44,.052),PEARL,ENAMEL,.051)
                    for level in (.523,2.821):
                        bolt((x,level,.26),Z,.034)
                for row in range(3):
                    x = (row-1)*(span-.516)/3
                    panel((x,.318,.158),((span-.56)/3,.48,.08),GLAZE,COAT,.058)
                    box((x,.356,.201),((span-1.35)/3,.019,.016),GOLD,ALLOY,0)
                box((0,.608,.162),(span,.12,.139),WOOD_DARK if s>0 else COPPER,WOOD if s>0 else ALLOY)
                box((0,.673,.149),(span,.027,.143),GOLD,ALLOY,.008)
        glass((0,y,0),w,h)
        # Slender posts leave two clear views in the aisle bays.
        for x in ([0] if span<5 else [-.754,.754]):
            box((x,y,0),(.054,h,.122),COPPER,ALLOY)
            box((x,y,.062),(.034,h,.025),GOLD,ALLOY,.006)


def shell():
    for s in SIDES:
        with place((s*4.09,0,0),yaw(-s*pi*.5)):
            for z,d in WINDOWS:window(s*z,d)
        # Rounded shoulders along the two sides support all three crown profiles.
        for z,l in ((16.86,7.86),(23.665,5.776)):
            box((s*3.526,3.358,z),(1.431,.274,l),GLAZE,COAT,.073)
            box((s*4.103,3.109,z),(.397,.657,l),STEEL,ALLOY,.061)
            box((s*4.319,3.201,z),(.058,.062,l),GOLD,ALLOY,.014)
            box((s*3.675,3.048,z),(.204,.396,l),WOOD_DARK,WOOD,.049)
            box((s*3.559,3.015,z),(.044,.058,l-.26),LAMP,LIGHT,.014)
            for i in range(4):
                box((s*3.958,3.43,z+(i-1.5)*l*.248),(.642,.258,.117),COPPER,ALLOY,.036)
        box((s*4.103,-.087,19.774),(.43,.494,13.678),STEEL,ALLOY,.074)
        box((s*4.339,.059,19.774),(.047,.077,13.557),GOLD,ALLOY)
    # Three floors share a flat datum, including the door tracks.
    for a,b,w in ((9.16,13.04,3.68),(13.04,26.566,8.4)):
        box((0,-.263,(a+b)*.5),(w,.486,b-a),INK,ALLOY,0)
    for z,x,l in ((11.175,1.844,3.65),(23.617,4.107,5.794)):
        y=2.522 if z<12 else 2.852
        box((0,y+.164,z),(2*x,.327,l),GLAZE,COAT,.044)
        box((0,y+.346,z),(x*1.92,.12,l-.14),NAVY,ALLOY)
        for side in SIDES:
            box((side*x*.753,y+.431,z),(.169,.134,l-.19),GOLD,ALLOY)
        for i in range(4):
            panel((0,y-.033,z+(i-1.5)*l*.25),(x*1.846,.08,l*.25-.019),PEARL,ENAMEL,.03)
    # Rear service panel is a sealed bulkhead, without a decorative exit.
    box((0,1.568,26.42),(8.4,3.136,.24),NAVY,ENAMEL,0)
    for s in SIDES:
        for i in range(3):
            x=s*(.663+i*1.315)
            panel((x,1.386,26.571),(1.297,2.347,.137),GLAZE,COAT,.178,.042)
            panel((x,1.386,26.66),(1.124,1.942,.096),STEEL,ALLOY,.144)
            for j in range(6):
                box((x,.718+j*.257,26.726),(.984,.147,.147),INK,ENAMEL,.026)
            for j in range(2):
                panel((x+(j-.5)*.485,2.75,26.559),(.394,.111,.081),ICE if j else LAMP,LIT)


def opening(z, stop, width, h, height, door):
    """Pressure leaves slide in a pocket between the two escutcheons."""
    for side in SIDES:
        with place((0,0,z),yaw(pi if side<0 else 0)):
            for s in SIDES:
                panel((s*(width+stop)*.5,h*.5,.149),(stop-width,h,.094),PEARL,ENAMEL,.016)
            panel((0,(h+height)*.5,.152),(stop*2,height-h,.103),GLAZE,COAT,.024)
            if z==9.35 and side<0:continue
            cy=h*.5-.12
            ch=h+.24
            corners((0,cy,.189),width*2,ch,(.248,.248,0,0),NAVY)
            for offset,depth,thick,c,mat in ((0,.215,.049,INK,ALLOY),
                                              (.046,.233,.037,GOLD,ALLOY),
                                              (.082,.269,.128,GLAZE,COAT),
                                              (.207,.238,.033,COPPER,ALLOY)):
                r=.248+offset
                rim((0,cy,depth),width*2+2*offset,ch+2*offset,
                    (r,r,offset,offset),thick,depth-(.107 if door else -.004),c,mat,.012,4)
            plaque((0,2.214 if door else 2.395,.292),2.04 if door else 2.354,.322,INK)
            for s in SIDES:
                x=s*(width+.15)
                panel((x,1.168,.274),(.086,.766,.044),NAVY,ENAMEL,.04)
                for i in range(3):
                    panel((x,1.17+(i-1)*.223,.303),(.056,.18,.021),ICE if door else LAMP,LIGHT,.025)
                for y in (.164,.565,1.719):
                    bolt((x,y,.271),Z,.017)
                if stop>3:
                    x=s*2.552
                    panel((x,1.325,.176),(2.337,2.388,.127),STEEL,ALLOY,.213)
                    panel((x,1.325,.233),(2.263,2.303,.115),NAVY,ENAMEL,.193)
                    box((x,.227,.312),(1.985,.046,.039),GOLD,ALLOY)
                    for j in range(6):
                        box((x+(j-2.5)*.303,.469,.303),(.197,.063,.041),COPPER,ALLOY,.013)
                    if z==13 and side<0:
                        for j in range(4):
                            box((x,1.066+j*.314,.297),(2.016,.193,.086),GLAZE,COAT)
                    elif z==20.72 and side>0:
                        for j in range(4):
                            panel((x+(j-1.5)*.496,1.49,.292),(.454,1.301,.152),GLAZE,COAT,.091)
                            box((x+(j-1.5)*.496,1.79,.372),(.347,.051,.042),GOLD,ALLOY)
                    elif z==13:
                        with place((x,1.266,.296)):
                            for j in range(3):
                                panel((0,(j-1)*.323,.06),(1.549,.273,.172),GLAZE,COAT,.048)
                                box((0,(j-1)*.323,.154),(.38,.058,.053),GOLD,ALLOY)
                            sconce((0,.789,.023))
    box((0,(height+h)*.5,z),(stop*2,height-h,.24),NAVY,ENAMEL,0)
    for s in SIDES:
        if door:
            box((s*2.072,.983,z),(.122,1.967,.242),INK,ENAMEL,0)
            if stop>3:box((s*3.119,.983,z),(1.987,1.967,.242),NAVY,ENAMEL,0)
        else:
            box((s*(stop+width)*.5,h*.5,z),(stop-width,h,.237),GLAZE,COAT,0)
    for j in SIDES:
        box((0,.011,z+j*.085),(width*2,.013,.037),GOLD,ALLOY,0)


def locks():
    opening(9.35,1.914,.98,1.92,2.638,True)
    opening(13.,4.197,.98,1.92,3.377,True)
    opening(20.72,4.197,1.085,2.11,3.387,False)
    for s,z in ((-1,11.72),(1,11.18)):
        with place((s*1.769,0,11.167),yaw(-s*pi*.5)):
            box((0,1.318,0),(3.506,2.636,.212),GLAZE,COAT,0)
            for i in range(4):
                x=(i-1.5)*.838
                panel((x,1.24,.095),(.813,2.289,.125),IVORY,ENAMEL,.085)
                panel((x,1.343,-.123),(.799,2.05,.134),NAVY,ENAMEL,.092)
                box((x,1.11,-.194),(.707,.149,.024),GOLD,ALLOY,.009)
            for y in (.188,2.276):
                box((0,y,.168),(3.292,.14,.069),WOOD_DARK,WOOD)
                box((0,y-.057,.213),(3.31,.038,.034),COPPER,ALLOY)
                box((0,y,-.207),(3.528,.13,.14),COPPER,ALLOY)
        with place((s*1.635,0,z),yaw(-s*pi*.5)):
            service_panel(s>0)
            for x in (-.773,.773):
                panel((x,1.226,.045),(.079,1.885,.119),GOLD,ALLOY,.038)
                panel((x,1.226,.104),(.039,1.279,.036),LAMP,LIGHT,.017)
    for z in (10.32,12.021,21.984,24.373,25.766):
        y=2.441 if z<13 else 2.772
        table((0,y,z),(1.74,.133,.272),STEEL,ALLOY,.111)
        table((0,y-.069,z),(1.597,.052,.183),LAMP,LIGHT,.086)


def tiles():
    for a,b,w,n in ((9.137,13,1.791,3),(13,20.72,4.027,6),(20.72,26.463,4.027,5)):
        span=(b-a)/n
        for j in range(n):
            z=a+(j+.5)*span
            table((0,-.027,z),(2.055,.054,span-.014),shade("566078",1-(j%2)*.044),FLOOR,.05,.012,2)
            for s in SIDES:
                for i in range(3 if w>3 else 1):
                    size=(w-1.178)/(3 if w>3 else 1)
                    x=s*(1.178+(i+.5)*size)
                    table((x,-.049,z),(size-.014,.098,span-.016),
                          shade("5d4b4a",1.12 if (j+i)%2 else .99),WOOD,.041,.01,1)
                x=s*1.1
                box((x,-.017,z),(.133,.045,span-.008),NAVY,ENAMEL,.007)
                for k in SIDES:
                    box((x+k*.054,.007,z),(.027,.012,span-.016),GOLD,ALLOY,0)
                box((x,.011,z),(.052,.018,.253),LAMP,LIT,.006)
    for s in SIDES:
        for z in (13.655,20.04,21.329):
            for i in range(3):
                box((s*(.944-.111*i),.008,z),(.056,.009,.169),GOLD,ALLOY,0)


def benches():
    # The backs stop short of the glass. Keep the passage at its original width.
    for s in SIDES:
        with place((s*3.492,0,18.2),yaw(-s*pi*.5)):
            table((0,.178,0),(2.142,.347,.542),WOOD_DARK,WOOD,.073,.025)
            table((0,.307,0),(2.17,.058,.557),GOLD,ALLOY,.072)
            panel((0,.147,.284),(1.892,.076,.032),LAMP,LIGHT,.036)
            with place((0,.646,-.216),pitch(-.16)):
                panel((0,0,-.051),(2.087,.739,.101),WOOD_DARK,WOOD,.096)
                panel((0,.332,.005),(2.041,.057,.069),GOLD,ALLOY,.027)
                for i in range(8):
                    pad(((i-3.5)*.248,0,.049),.25,.562,.202,"4c587e")
            for i in range(3):
                rounded(((i-1)*.66,.37,.013),(.647,.121,.536),"495a7f",CANVAS,.071,.051,4)
                box(((i-1)*.66,.393,.281),(.536,.008,.012),GOLD,CORD,.004)
            for edge in SIDES:
                x=edge*1.037
                panel((x,.422,0),(.077,.356,.566),GLAZE,COAT,.038)
                table((x,.607,.017),(.094,.061,.528),GOLD,ALLOY,.047)


def freight():
    with place((3.62,0,22.38),yaw(-pi*.5)):
        for y in (.102,.56,1.034):
            table((0,y,0),(2.371,.071,.705),NAVY,ALLOY,.053)
            box((0,y,.357),(2.278,.024,.032),GOLD,ALLOY,.005)
        for s in SIDES:
            for z in (-.293,.312):
                box((s*1.159,.597,z),(.071,1.198,.083),COPPER,ALLOY)
                for y in (.141,.571,1.027):
                    bolt((s*1.159,y,z+.042),Z,.021)
        plaque((0,1.157,.371),2.218,.235,INK)
    # The tabletop matches the existing scaled foundry and hydrography sockets.
    with place((0,0,24.4),yaw(pi)):
        table((0,.322,0),(2.177,.64,.634),NAVY,ENAMEL,.076,.023)
        for i in range(4):
            x=(i-1.5)*.521
            panel((x,.321,.306),(.488,.426,.107),GLAZE,COAT,.033)
            box((x,.438,.371),(.185,.031,.031),GOLD,ALLOY,.007)
        table((0,.649,0),(2.317,.086,.748),WOOD_DARK,WOOD,.051)
        table((0,.686,0),(2.303,.016,.738),GOLD,ALLOY,.046,.006)
    # Brass flying buttresses close the workroom behind the machines.
    with place((0,0,26.29),yaw(pi)):
        for s in SIDES:
            for i in range(2):
                x=s*(2.109+i*1.016)
                panel((x,1.189,.05),(.987,2.163,.137),GLAZE,COAT,.094)
                for j in range(5):
                    panel((x,1.23+(j-2)*.346,.139),(.851,.292,.117),STEEL,ALLOY,.038)
                    box((x,1.247+(j-2)*.346,.206),(.27,.042,.034),GOLD,ALLOY,.012)
            sconce((s*1.501,1.901,.144))
        plaque((0,2.359,.144),2.61,.414)
        for s in SIDES:
            panel((s*1.615,2.334,.059),(.465,.059,.062),LAMP,LIT)
