# SPDX-License-Identifier: GPL-3.0-or-later
"""The municipal rain archive. Two preserved seasons and today's intake."""
from atelier import *

BASE = 1.083
HIGH = 1.436
GLASSES = (-1.637,-1.044,-.451)


def hood(library):
    # Pillars at the edges of the cistern, behind the walkable strip.
    timber((0,1.938,-.629),(6.714,3.784,1.215),SHALE,STONE)
    timber((0,.367,.12),(6.754,.734,2.206),OAK if library else PATINA,WOOD)
    timber((0,.746,.04),(6.78,.177,2.431),BONE,STONE,.027)
    timber((0,.609,1.219),(6.667,.081,.051),GOLD,ALLOY)
    timber((0,.1,1.228),(6.689,.201,.036),TAR,ALLOY)
    for i in range(9):
        x=(i-4)*.727
        timber((x,.392,1.228),(.691,.345,.044),CEDAR if library else TILE,COAT)
        if library:
            timber((x,.392,1.256),(.572,.235,.029),LARCH,WOOD)
            timber((x,.414,1.282),(.191,.042,.047),PIPE,ALLOY)
    for x in (-3.209,-2.054,2.054,3.209):
        timber((x,2.269,.246),(.168,2.988,.522),CEDAR,WOOD)
        for y in (1.,3.291):
            timber((x,y,.273),(.241,.116,.539),GOLD,ALLOY)
    for s in SIDES:
        for y in (.916,1.657,2.406,3.061):
            if not library and s<0 and y>3:
                continue
            timber((s*2.634,y,.412),(1.05,.078,.833),LARCH,WOOD)
            timber((s*2.634,y,.828),(1.054,.049,.046),PIPE,ALLOY)
        for j in range(4):
            timber((s*2.631,.993+j*.635,.038),(.975,.612,.083),CEDAR,WOOD)
        rod((s*3.20,2.65,.482),(s*3.20,3.728,1.151),.144,OAK,WOOD)
        rod((s*3.209,3.723,1.202),(s*3.209,3.118,1.202),.035)
        lantern((s*3.209,2.968,1.202),.103,LAMP,1)
    timber((0,3.578,.138),(6.759,.29,2.189),OAK,WOOD)
    timber((0,3.557,1.236),(6.651,.149,.057),WHITE,COAT)
    timber((0,3.435,1.217),(6.672,.044,.054),GOLD,ALLOY)


def record(p,w,h,tone):
    with place(p):
        timber((0,h*.5,0),(w,h,.498),tone,WOOD)
        timber((0,h*.51,.251),(w*.69,h*.232,.012),shade(tone,1.53),ENAMEL)
        for y in (.139,.886):
            timber((0,h*y,.251),(w*.955,.022,.021),GOLD,ALLOY)


def stacks():
    for s in SIDES:
        for j,h in enumerate((.963,1.702,2.452)):
            if j==(1 if s>0 else 0):
                for i in range(3):
                    with place((2.656*s,h+.091+i*.153,.501),yaw((1-i)*.079)):
                        timber(O,(.829,.135,.514),[PATINA,OAK,CINNABAR][i],WOOD)
                        timber((0,0,.261),(.761,.076,.019),BONE,CANVAS)
                        timber((.175*s,0,.275),(.046,.143,.015),CINNABAR,CORD)
            elif j==2:
                # Rolled plans with end grain and a crimson wax button.
                for k in range(5):
                    x=s*2.642+(k%3-1+.5*(k>=3))*.274
                    y=h+.141+.242*(k>=3)
                    cyl((x,y,.12),(x,y,.767),.136,BONE,CANVAS,7)
                    disc((x,y,.776),.091,OAK,WOOD,.029,7)
                    stud((x,y,.789),.051,ROSE,ENAMEL)
            else:
                for k in range(5):
                    x=s*2.64+(k-2)*.189
                    record((x,h,.509),.179,.42+.199*abs(cos(k*1.91+j)),
                           [MOSS,ROSE,TILE,OAK,CINNABAR][(k+j)%5])


def glass():
    for x in GLASSES:
        # Three open-backed glass jackets. A single visible surface per side.
        turn((x,BASE,.543),[(0,.211),(1.661,.211),(1.717,.176)],CLEAR,GLASS,12,False)


def samples():
    plate((-1.033,1.991,.085),(2.007,2.454,.168),INK,ENAMEL,.207,.025,3)
    # A straight, pale tide mark remains on all three ribs. The first
    # two gauges preserve oxidation at their own different fill heights.
    timber((-1.026,BASE+HIGH,.22),(1.96,.051,.052),CREAM,LIT)
    for i,x in enumerate(GLASSES):
        for j in range(9):
            at=BASE+.13+HIGH*.123*j
            w=.193 if j%2==0 else .112
            timber((x-.261+w*.12,at,.242),(w,.025,.053),BONE if j%2 else GOLD,ENAMEL)
        with place((x,0,.543)):
            for y in (BASE-.077,2.787):
                turn((0,y,0),[(-.081,.216),(-.047,.254),(.032,.254),(.089,.198)],PIPE,ALLOY,10)
                stripe((0,y-.026,0),.259,.038,GOLD,ALLOY,10)
            for d in SIDES:
                rod((d*.206,BASE,.0),(d*.206,2.77,.0),.029,GOLD)
            # The rear surface is seen through the waterless part of each jar.
            timber((0,1.891,-.189),(.339,1.711,.057),"497378",ENAMEL)
            rod((-.139,1.116,.142),(-.139,2.731,.142),.017,WHITE,LIT)
            level=BASE+(HIGH,HIGH-.274,HIGH)[i]
            mat=SAMPLE if i==2 else WITNESS
            tint=WATER if i==2 else ("568e98" if i else "498486")
            cyl((0,BASE,0),(0,level,0),.191,tint,mat,10)
            if i==2:
                # The brass float and the free surface move together.
                turn((0,level,0),[(-.058,.187),(.01,.208),(.067,.171)],CREAM,FLOAT,10)
                sphere8((0,level+.122,0),.079,.119,SULPHUR,FLOAT)
                pipe([(0,2.85,0),(0,3.006,0),(.026,3.131,0),(.266,3.232,0),
                      (1.985,3.232,0),(2.258,3.232,-.733)],.07,PIPE,6,(2,4))
            else:
                stripe((0,level-.055,0),.201,.105,MOSS,ENAMEL,10)
                stripe((0,level,0),.201,.042,CREAM,LIT,10)
                # Ring count and patinated seals distinguish old records.
                for k in range(i+1):
                    stripe((0,2.902+.059*k,0),.158,.046,GOLD,ALLOY,9)
                cyl((0,2.853,0),(0,3.071,0),.127,CINNABAR,ENAMEL,8)
                stud((0,2.806,.262),.073,SULPHUR)
        timber((x,.92,.346),(.493,.216,.711),PATINA,ENAMEL)
        for k in range(i+1):
            stud((x+(k-i*.5)*.091,.932,.72),.031,CREAM,LIT)


def dial():
    # The old catchment selector. All eight positions can be read before
    # the player takes the observation. The wheel index increases clockwise.
    with place(DIAL):
        disc((0,0,-.036),.961,PATINA,ENAMEL,.71,24)
        disc((0,0,-.009),.843,"18394a",COAT,.062,24)
        rim_z((0,0,-.027),.92,.109,.104,PIPE,ALLOY,24)
        rim_z(O,.832,.028,.019,GOLD,ALLOY,24)
        rim_z((0,0,.009),.469,.024,.024,GOLD,ALLOY,16)
        for j in range(8):
            with place(O,roll(-j*tau/8)):
                timber((0,.528,.019),(.035,.103,.04),BONE,CANVAS)
                disc((0,.688,.041),.111,GOLD,ALLOY,.061,9)
                disc((0,.688,.053),.083,CREAM,LIT,.025,8)
                for u in SIDES:
                    stud((u*.149,.907,.044),.039,BRONZE)
        # The top socket has a hood, giving the dial a unique vertical.
        for side in SIDES:
            rod((side*.21,.962,.001),(0,1.12,.001),.081,GOLD)
        sphere8((0,1.071,.008),.082,.12,MINT,OBSERVED)
        for d in SIDES:
            rod((d*.68,-.72,-.21),(d*.68,-1.15,-.21),.132,PIPE)
        disc((0,0,.12),.178,GOLD,ALLOY,.161,12)


def needle():
    # One physical pointer riding over the sockets, never over the glass.
    timber((0,.181,.095),(.093,.809,.076),GOLD,ALLOY,.018)
    panel=[(-.118,.428,.149),(0,.857,.149),(.118,.428,.149),(0,.347,.149)]
    plane(panel,Z,SULPHUR,OBSERVED)
    rim_z((0,.688,.109),.141,.046,.078,MINT,OBSERVED,10)
    disc((0,0,.185),.132,CINNABAR,ENAMEL,.073,12)
    stud((0,0,.211),.066,CREAM,LIT)
    sphere8((0,-.307,.093),.132,.143,PIPE,ALLOY)


def ledger():
    # A sloped open logbook. The folds, page edges, old stained cross
    # sections and later copper bindings are genuine relief at arm's reach.
    with place((-.185,.945,.919),pitch(-1.003)):
        timber((0,0,-.036),(1.936,.761,.12),CEDAR,WOOD,.026)
        for s in SIDES:
            with place((s*.445,.01,.066),yaw(-s*.087)):
                timber(O,(.872,.702,.077),BONE,CANVAS,.012)
                for i in range(3):
                    timber((s*.434,.0,(i-1)*.02),(.008,.664,.009),LARCH,WOOD)
                for j in range(3):
                    u=(j-1)*.22
                    h=[.326,.273,.079][j] if s>0 else [.226,.265,.332][j]
                    timber((u,.01,.043),(.155,.461,.013),OAK,WOOD)
                    timber((u,-.191+h*.5,.053),(.104,h,.016),TILE,ENAMEL)
                    timber((u,.102,.067),(.142,.017,.012),CREAM,LIT)
                timber((s*.369,0,.057),(.034,.693,.019),CINNABAR,CORD)
            stud((s*.351,-.288,.151),.057,CINNABAR,ENAMEL)
        cyl((0,-.347,.054),(0,.342,.054),.031,GOLD,ALLOY,8)


def build():
    hood(True)
    stacks()
    samples()
    dial()
    ledger()
