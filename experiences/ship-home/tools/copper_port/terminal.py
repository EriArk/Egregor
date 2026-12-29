# SPDX-License-Identifier: GPL-3.0-or-later
"""Freight terrace, spent lock and three western station rooflines."""
from joinery import *

RIB = 5.68
BOW = -6.62


def floor():
    # The top of the mosaic and the physical floor meet at y=0.
    bar((0, -.35, 0), (21.2, .68, 22.), NAVY)
    k.panel((-10.6, 0, -11), (10.6, 0, -11), (10.6, 0, 11), (-10.6, 0, 11), WHITE, deck)
    for x,z in [(0,7),(-5.2,-.45),(5.2,-.45),(0,-8.45)]:
        for i in range(8):
            with move((x, .0, z), yaw(i*tau/8)):
                bar((0, .009, .915), (.137, .017, .064), GILT, metal)
                bar((0, .019, .915), (.074, .006, .035), WAVE, glow)
    for s in SIDES:
        bar((s*10.51,-.13,0),(.22,.29,22.04),COPPER,metal)
        bar((.0,-.13,s*10.94),(20.93,.29,.18),GILT,metal)
        for i in range(6):
            x=1.+1.61*i
            for j in SIDES:
                bar((s*x,-.457,11.01*j),(1.44,.21,.11),WHITE,hull)
                bar((s*x,-.447,11.072*j),(.917,.051,.023),OIL,glow)


def rails():
    for s in SIDES:
        for x,z,a,w in [(s*10.435,0,0,21.61),(0,10.812*s,pi/2,20.87)]:
            with move((x,0,z), yaw(a)):
                for y,r,c in [(.14,.11,IRON),(.41,.031,FOAM),(.81,.045,COPPER),(.902,.043,GILT)]:
                    bar((0,y,0),(2*r,2*r,w),c,metal)
                for i in range(11):
                    with move((0,0,w*(i/10-.5))):
                        bar(O,(.28,.201,.28),NAVY)
                        bar((0,.47,0),(.111,.89,.13),WHITE,hull)
                        bar((0,.856,0),(.173,.172,.188),COPPER,metal)
                        bar((0,.95,0),(.103,.042,.115),WAVE,glow)
    for s in SIDES:
        # The upright ends beyond the sunken sight slot stay out of the vista.
        for x,z in [(8.76,-8.94),(9.43,4.81)]:
            bloom((x*s,0,z),1.32 if z<0 else 1.14)
        for z in (-8.93,4.81):
            bar((s*9.93,.54,z),(.27,1.08,1.67),BLACK)
            bar((s*9.93,1.07,z),(.35,.122,1.77),GILT,metal)
            torch((s*9.93,1.53,z),1.21)


def hatch():
    # The interlocking arches frame both the return and a 4 m chase boom.
    for s in SIDES:
        for i,z in enumerate((7.96,8.73)):
            path = [(s*2.89, .0, z), (s*2.89, 2.86, z), (s*2.665, 3.49, z),
                    (s*1.73, 4.18, z), (.0, 4.55, z)]
            for a,b in zip(path,path[1:]):
                beam(a,b,.335 if not i else .2,WHITE,hull)
            tube([(x*.91,.94*y,q) for x,y,q in path],.046,IVORY,glow,5)
            for x,y,_ in path[1:-1]:
                cap((x,y,z-.202),.154,.402,COPPER,metal,8)
                cap((x,y,z+.201),.084,.04,GILT,glow,8)
        paint((s*2.93,.41,8.31),(.76,.82,1.12),TEAL,enamel,.084)
        for j in range(3):
            bar((s*2.93,.239+j*.162,7.745),(.461,.054,.018),OIL,glow)
        bar((s*6.65,1.26,8.348),(7.11,2.52,.34),WHITE,hull)
        for i in range(6):
            x=s*(3.748+1.133*i)
            bar((x,1.26,8.36),(1.04,2.22,.45),NAVY)
            for j in range(5):
                bar((x,.62+j*.33,8.36),(.947,.183,.538),IRON if j%2 else TEAL)
            bar((x,2.294,8.36),(.605,.071,.536),WAVE if i%3 else OIL,glow)
        pipe((s*3.18,2.68,8.34),(s*10.25,2.68,8.34),.146)
        for x in (3.94,7.43):
            torch((s*x,3.08,8.33),1.15)
        beam((s*2.96,2.96,8.29),(s*1.22,4.61,8.29),.17,COPPER,metal)
    cap((0,4.33,7.67),.495,1.2,COPPER,metal,16)
    for j in SIDES:
        cap((0,4.33,8.27+j*.577),.42,.076*j,TEAL,enamel,16)
        wave((0,4.33,8.27+j*.663),.29)


def buttress(side, family):
    """Bollard, switch feed, service pipes and the base of a structural arch."""
    m = side
    with move((m*RIB,0,BOW)):
        paint((0,.285,0),(1.38,.56,1.33),NAVY,enamel,.086)
        bar((0,.615,0),(1.24,.132,1.22),GILT,metal)
        for i in SIDES:
            x=i*.358
            bar((x,2.82,0),(.295,4.61,.378),WHITE,hull)
            bar((x,2.82,.221),(.12,4.47,.088),IVORY,glow)
        pipe((.0,.64,.288),(.0,4.9,.288),.19)
        bar((.0,4.958,0),(1.37,.423,1.11),WHITE,trim)
        for h in (1.17,3.78,4.7):
            bar((.0,h,.012),(1.166,.126,.952),BUCKLE,metal)
        torch((0,1.98,.51),1.73,WAVE)
        for x in (-.67,.67):
            beam((x*.69,3.6,.0),(x*2.34,5.839,.0),.164,IVORY)
        for j in range(4):
            y=2.67+j*.183
            bar((0,y,.593),(.314-j*.052,.053,.16),GILT,metal)
    # Integrated section of the two awnings. The sight slot over the tug
    # on the left is open below the rafters.
    a=(m*RIB,5.06,BOW)
    for j in range(3):
        z = -2.4+1.99*j
        b=(m*(9.97-.29*j),4.48,z)
        beam(a,b,.143,COPPER,metal)
        beam(b,(m*5.8,3.878,z+.2),.148,IVORY)
    for j in range(4):
        z1,z2 = -3.36+1.42*j,-3.36+1.42*(j+1)
        p=[(m*10.12,4.502,z1), (m*10.12,4.502,z2),
           (m*5.78,3.858,z2+.23), (m*5.78,3.858,z1+.23)]
        k.panel(*p,WHITE if j%2 else IVORY, trim if j%2 else canopy)
        beam(p[2],p[3],.075,GILT,metal)
        if j==3:
            beam(p[1],p[2],.148,SEA)
            pipe((m*10.08,.031,z2),(m*10.08,4.489,z2),.127)
    for i in (0,1):
        beam((m*(6.7+i*1.9),4.01+i*.28,2.37),(m*(6.7+i*1.9),3.49+i*.28,2.37),.042,NAVY)
        torch((m*(6.7+i*1.9),3.272+i*.28,2.37),.844)


def arch(path, width, col, tag):
    for a,b in zip(path,path[1:]):
        beam(a,b,width,col,tag)
    tube([(x,y,z+.028+width/2) for x,y,z in path],width*.144,GILT,metal,5)


def resonators(s, path):
    # Fan blades and the brass rim all share the upper arch's actual
    # attachment points. Each folded blade has a broad profile at deck LOD.
    for i in range(4):
        a,b=path[2+i:4+i]
        root=k.mix(a,b,.5)
        tip=k.add(root,(s*(.604-.096*i),2.93-i*.624,.184))
        shoulder=k.add(k.mix(a,tip,.58),(.092*s,.117,.195))
        heel=k.add(k.mix(b,tip,.49),(-.157*s,.0,.237))
        edge=k.add(tip,(-.073*s,-.085,.007))
        k.panel(a,b,heel,shoulder,WHITE if i%2==0 else IVORY,hull,Z)
        k.panel(shoulder,heel,edge,tip,FOAM if i%2==0 else IVORY,glass,Z)
        beam(a,shoulder,.066,GILT,metal)
        beam(shoulder,tip,.062,GILT,metal)
        beam(k.mix(a,b,.62),k.mix(shoulder,heel,.58),.045,IVORY,glow)


def outrigger(s, length):
    # Cantilever the paired kilns or crystal cluster back onto the post.
    centre=s*length*.5
    bar((centre,-.19,0),(length+1.595,.335,1.361),WHITE,hull)
    bar((centre,-.034,0),(length+1.649,.094,1.405),GILT,metal)
    for z in SIDES:
        beam((.0,-1.6,z*.188),(s*(.432+length),-.312,z*.532),.196,COPPER,metal)


def crown(family):
    z=BOW
    for s in SIDES:
        buttress(s,family)
        with move((RIB*s,5.16,z)):
            if family == "sounding":
                # Fluted receiver under a pearly acoustic lens.
                turn(O, [(0,.50),(.39,.69),(.96,.66),(1.44,.93),(1.67,1.32),(1.96,1.485)],WHITE,hull,14)
                turn(O,[(1.823,1.492),(1.955,1.508),(2.,1.444)],GILT,metal,14)
                k.ell((0,2.07,0),(1.26,.91,1.26),FOAM,glass,14,6,.55)
                for i in range(6):
                    with move(O,yaw(i*tau/6)):
                        tube([(0,.38,.66),(0,1.27,.851),(0,1.99,1.52),(0,2.69,.945),(0,3.049,0)],.056,GILT,metal,5)
                torch((0,3.17,0),.81)
            elif family == "cinder":
                # The stacks are deliberately staggered like the kilns on the old hub.
                outrigger(s,1.817)
                for i in range(2):
                    x=s*(.16+i*1.657)
                    h=4.22-i*1.34
                    turn((x,0,0), [(-.12,.701),(.79,.793),(1.,.67),(h-.553,.496),(h,.59)],WHITE,hull,10)
                    for y in (.232,1.33,h-.688,h-.178):
                        turn((x,y,0),[(0,.802 if y<1 else .688),(.18,.802 if y<1 else .688)],
                             GILT if y==1.33 else COPPER,metal,10,False)
                    turn((x,h,0),[(0,.5),(.175,.54)],OIL,glow,10)
                for i in range(3):
                    beam((-.48*s,.05+i*.69,.627),(s*1.84,.05+i*.69,.627),.138,IVORY)
            else:
                outrigger(s,.792)
                bar((0,-.134,.0),(3.156,.206,1.205),TEAL,enamel)
                for i in (-1,0,1):
                    h = 4.48-1.5*abs(i)
                    turn((i*.98,.0,.0),[(-.31,.318),(.22,.553),(.77,.642),(h*.83,.265),(h,.029)],
                         WHITE,trim if i else hull,6)
                    beam((i*.98,.56,.61),(i*.98,h-.12,.134),.105,IVORY,glow)
                    torch((i*.98,h,.0),.69,WAVE)
                beam((-1.4,.65,0),(1.4,.65,0),.139,COPPER,metal)
        if family=="sounding":
            crest=[]
            for i in range(10):
                t=i/9
                crest.append((s*RIB*(1-t),4.9+1.92*t+.89*sin(pi*t),z))
            lower=[k.add(p,(0,-.39,.6)) for p in crest]
            arch(crest,.188,SEA,enamel)
            arch(lower,.11,IVORY,enamel)
            for i in range(9):
                k.panel(crest[i],crest[i+1],lower[i+1],lower[i],WHITE,trim if i%2 else hull)
            resonators(s,crest)
        elif family=="cinder":
            arch([(s*RIB,4.81,z),(s*4.44,6.01,z),(0,6.01,z)],.37,WHITE,hull)
            arch([(s*RIB,6.84,z),(0,6.84,z)],.201,COPPER,metal)
            for i in range(6):
                beam((i*.912*s,6.09,z),((i+1)*.912*s,6.84,z),.112,IVORY)
            pipe((0,7.32,z),(s*RIB,7.32,z),.223)
        else:
            for j in (0,1):
                path=[(s*RIB,4.91,z), (s*3.832,6.595-j*.43,z), (s*1.92,6.863-j*.54,z),
                      (0,8.61-j*.894,z)]
                arch(path,.216 if not j else .103,WHITE if j else IVORY,hull if j else enamel)
            for i in range(4):
                x=3.54-.69*i
                # The suspension wire terminates on the lower arch.
                y=6.323-(x-1.92)*(.158/1.912 if x>=1.92 else 1.393/1.92)
                beam((x*s,y,z),(x*s,y-.483-i*.129,z),.054,GILT,metal)
                turn((x*s,y-.483-i*.129,z),[(-.277,.014),(.0,.122),(.188,.036)],BLUE if i%2 else IVORY,glow,5)
    y={"sounding":6.61,"cinder":6.36,"prism":7.48}[family]
    cap((0,y,z-.24),.899,1.14,TEAL,enamel,22)
    rim((0,y,z+.924),.801,.077,GILT,metal)
    cap((0,y,z+.887),.655,.053,NAVY,enamel,20)
    wave((0,y,z+.987),.496,IVORY)
