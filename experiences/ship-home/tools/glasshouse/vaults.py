# SPDX-License-Identifier: GPL-3.0-or-later
"""Six structures, three families, shared geometry for room and dock views."""
from trellis import *


def section(family, variant, x, far):
    """Each pair is (distance from ridge, height) on one side of a bent."""
    t = x/HALF
    u = (t+1.)*.5
    if family=="prism":
        a = 1.-abs(t) if not variant else 1.-abs(2.*abs(t)-1.)
        peak = 12.17 + (3.42 if not variant else 3.05)*a
        profile = [(0.,peak),(5.24,9.84+a*1.07),(8.39,5.86),(8.86,.29)]
    elif family=="cinder":
        # A boiler house. Single raised monitor or two separated ones.
        a = int(abs(t)<.67) if not variant else int(abs(t)>.25)
        peak = 10.76 + 2.02*a
        profile = [(0.,peak+.48),(3.63,peak),(3.63,8.13),(8.53,6.37),(8.93,.30)]
    else:
        # Shell with transverse ribs, tapering above the gallery windows.
        a = .9+.08*cos(pi*t)
        peak = 12.-2.08*t+(1.72*sin(2*pi*u) if variant else .74*sin(3*pi*u))
        profile = [(0.,peak),(3.85*a,peak-.67),(6.92*a,peak*.68),(9.19*a,4.47),(9.37*a,.31)]
    if far:
        profile = [profile[0],profile[-2],profile[-1]]
    full = [(-z,y) for z,y in profile[:0:-1]]+profile
    return [(x,y,z) for z,y in full]


def gable(p, sign, tint, lod):
    # Project strictly vertical strips down to the sill so concave
    # clerestories never acquire a pane across the outside of a step.
    for a,b in zip(p,p[1:]):
        if abs(a[2]-b[2]) < .001:
            continue
        low_a, low_b = (a[0],.12,a[2]), (b[0],.12,b[2])
        sheet((low_a,a,b,low_b),scale(X,sign),tint,GLASS,.81)
    if lod==2:
        return
    x = p[0][0]
    for q in p[1:-1]:
        if abs(q[2])> .02:
            edge((x,.08,q[2]),q,.15,BONE)
    # The wheel sits above an actual lift gate, not a flat decal.
    for d in SIDES:
        edge((x,.04,1.57*d),(x,3.,1.57*d),.30,GOLD)
    edge((x,3.,-1.72),(x,3.,1.72),.25,GOLD)
    if sign<0:
        box((x,.96,.0),(.23,2.,2.89),DARK,ALLOY,0)
        for j in range(5):
            box((x-.14,1.36,(j-2)*.52),(.09,1.08,.28),tint,LIT,0)


def ribs(family, variant, lod):
    dark, trim, lumen, tint = SCHEME[family]
    n = ([8,6,4] if family!="sounding" else [10,6,4])[lod]
    rows = [section(family,variant,HALF*(i*2/n-1.),lod==2) for i in range(n+1)]
    middle = len(rows[0])//2
    for i,row in enumerate(rows):
        if lod==2 and i%2:
            continue
        heavy = i in (0,n) or i==n//2
        # Eave to eave, continuous mitred members. The upper light is
        # slightly lifted from the arch to keep the two readable in orbit.
        tube(row,.29 if heavy else .186,BONE if family!="cinder" else trim,
             ALLOY,5 if lod==0 else 4)
        if lod==0:
            lift = [madd(p,Y,.26 if heavy else .148) for p in row]
            tube(lift,.101,lumen,LIT,4)
            for j in (1,-2):
                p = row[j]
                foot = (p[0],.0,p[2])
                edge((p[0],.0,p[2]),p,.22,dark)
                with place(foot):
                    turn(O,[(-.12,.43),(.68,.32),(1.17,.19)],trim,ALLOY,5)
                    rim_light(O,.59,.36,.149,LAMP,LIT,5)
            if family=="prism":
                # Lobed pendants hanging from the pointed arches.
                for j in (2,-3):
                    a = row[j]
                    drop = 1.06+.46*((i+variant)%3)
                    edge(a,madd(a,Y,-drop),.066,GOLD)
                    bud(madd(a,Y,-drop),.366,.77,OPAL,PILOT)
            if family=="sounding" and i%2==1:
                # Rolled lip of a shell. The return peak casts a narrow
                # line of shadow below the bright metal.
                path = [add(q,(-.36,.57,.0)) for q in row[1:-1]]
                tube(path,.174,trim,ALLOY,6)
                for j in (1,-2):
                    edge(path[j],row[j+1 if j>0 else j-1],.15,BONE)
    for a,row in enumerate(rows[:-1]):
        other = rows[a+1]
        for j in range(len(row)-1):
            scale_tint = .90+.06*((a+j)%3)
            facing = (0.,.51,1. if j>=middle else -1.)
            panel = (row[j], row[j+1], other[j+1], other[j])
            sheet(panel,facing,shade(tint,scale_tint),GLASS,.82)
    for j in range(len(rows[0])):
        if j==middle or j in (0,len(rows[0])-1):
            tube([p[j] for p in rows],.242,dark,ALLOY,5)
            if lod!=2:
                tube([madd(p[j],Y,.171) for p in rows],.135,GOLD,ALLOY,4)
        elif lod<2:
            tube([p[j] for p in rows],.106,trim,ALLOY,4)
    for s in SIDES:
        row = rows[-1] if s>0 else rows[0]
        gable(row,s,tint,lod)
        # A side veranda, now visible from the pad. Keep open spaces
        # between the columnettes for the planted beds.
        z = 9.08*s
        box((0.,.03,z),(29.71,.43,.63),trim,ALLOY,0)
        if lod<2:
            edge((-HALF,1.62,z),(HALF,1.62,z),.18,lumen,LIT)
            edge((-HALF,.84,z),(HALF,.84,z),.093,BONE)
            if not lod:
                for i in range(13):
                    x = HALF*(i/6.-1.)
                    edge((x,.07,z),(x,1.61,z),.109,BONE)
                for x in [-12.8, .0, 12.8]:
                    box((x,.04,z),(.54,.59,1.44),GOLD,ALLOY,0)
    return rows


def rose(family,variant,lod):
    # End window, facing the transfer pier. A hanging tide dial, iris or
    # exhaust fan on a fixed axle. Its full swept disc is inside the sill.
    dark, trim, lumen, _ = SCHEME[family]
    n = [20,10,6][lod]
    y = 6.24 if family=="cinder" else 6.79
    center = (-14.99,y,0.)
    with place(center):
        with place(O,roll(pi*.5)):
            race(O,3.19,.33,.38,trim,ALLOY,n)
            if lod<2:
                race((0,.17,0),2.89,.13,.16,lumen,LIT,n)
        if lod==2:
            return
        count = {"prism":8, "cinder":7, "sounding":6}[family] + (2 if variant else 0)
        for j in SIDES:
            edge((0.,-2.39,j*2.1),(.37,-2.67,j*3.67),.186,BONE)
            edge((0.,2.39,j*2.1),(.37,3.51,j*1.21),.186,GOLD)
        with rotor(SPIN_X,O):
            for j in range(count):
                with place(O,pitch(tau*j/count)):
                    if family=="cinder":
                        # Swept vanes leave the oranges visible in the gaps.
                        sheet([(-.05,.29,-.18),(-.22,2.08,.11),(-.09,2.76,1.0),
                               (.07,.54,.37)],scale(X,-1),ROSE if j%2 else GOLD,ALLOY)
                        edge((-.18,.32,.0),(-.12,2.64,.82),.115,lumen)
                    elif family=="prism":
                        tube([(.0,.34,.0),(-.11,1.61,.57),(-.06,2.83,.0)],.103,GOLD,ALLOY,4)
                        if not lod:
                            bud((-.17,1.96,.0),.29,.69,lumen,PILOT)
                    else:
                        path = [(-.09,.41,.0),(-.14,1.38,.69),(.0,2.58,.72)]
                        tube(path,.13,trim,ALLOY,5)
                        bud(path[-1],.27,.29,CLOUD,LIT)
        cyl((.23,0.,0.),(-.37,.0,.0),.61,dark,ALLOY,n//2)
        cyl((-.38,.0,.0),(-.47,.0,.0),.39,LAMP,LIT,n//2)
        if not lod:
            for j in range(8):
                with place(O,pitch(j*pi/4.)):
                    box((-.21,3.23,0.),(.28,.46,.197),BONE,ALLOY,0)


def instrument(family, variant, lod, rows):
    n = (12,8,6)[lod]
    dark, trim, lumen, _ = SCHEME[family]
    if family=="prism":
        at = [-6.8,6.8] if variant else [0.]
        for x in at:
            h = 15.19 if variant else 15.52
            with place((x,h-.42,0.)):
                turn(O,[(-.61,.85),(.38,1.06),(.96,.46)],trim,ALLOY,n)
                jewel((.0,1.63,.0),.54,2.15,OPAL,5)
        if lod<2:
            with place((.0,8.67,.0)):
                edge(O,(0.,rows[len(rows)//2][len(rows[0])//2][1]-8.67,.0),.147,GOLD)
                jewel(O,.93,3.37,lumen,7,PILOT)
                with rotor(SPIN_Y,O):
                    for i in range(3 if not lod else 2):
                        with place(O,pitch(.33+i*.89)):
                            race(O,2.+i*.53,.19,.14,GOLD if i!=1 else IVORY,ALLOY,n)
                            ell((.0,.0,2.+i*.53),(.34,.34,.34),ICE,LIT,6,4)
    elif family=="cinder":
        for s in SIDES:
            # Paired exhaust trunks return to the actual shoulder panels.
            for i,x in enumerate((-8.12,8.12) if variant else (-5.44,4.7)):
                y = (12.76 if i==0 else 15.93) + s*.43
                with place((x,0.,s*6.24)):
                    turn(O,[(6.4,.92),(8.27,1.),(y-1.56,.51),(y-.46,1.09),(y,.93)],COPPER,ALLOY,n//2)
                    if lod<2:
                        rim_light(O,y-.56,1.09,.31,GOLD,ALLOY,n)
                        rim_light(O,8.32,1.08,.42,lumen,LIT,n)
                    cyl((0.,y-.31,.0),(.0,y+.047,.0),.79,DARK,ALLOY,n//2)
            if lod<2:
                x = 8.12 if variant else 4.7
                path = [(x,9.,s*6.24),(x,10.9,s*7.19),(x-1.27,11.46,s*7.48),
                        (-6.4,11.46,s*7.48),(-7.26,10.63,s*7.69),(-7.26,6.42,s*7.69)]
                tube(path,.334,GOLD,ALLOY,7)
                for j in range(6):
                    edge((j*1.67-5.2,11.43,s*7.48),(j*1.67-5.2,6.42,s*7.48),.171,trim)
    else:
        # Offset nacre scales along the dorsal seam. No contact with
        # the three much larger receiver dishes on the host.
        for j,section_row in enumerate(rows):
            apex = section_row[len(section_row)//2]
            if j%2 or lod==2:
                continue
            with place(apex):
                h = (2.58 if variant else 1.79)+.47*sin(j*1.68)
                turn(O,[(-.41,.69),(.45,.83),(h*.72,.21)],GOLD,ALLOY,n//2)
                bud((0,h-.12,0),.47,.8,CLOUD)
        if lod<2:
            with place((.0,7.5,.0)):
                edge(O,(0.,rows[len(rows)//2][len(rows[0])//2][1]-7.5,.0),.14,BONE)
                with rotor(SPIN_Y,O):
                    race(O,2.81,.29,.23,MINT,ALLOY,n)
                    for j in range(7):
                        with place(O,yaw(j*tau/7)):
                            a = j*pi*.68
                            p = (0.,-1.54+sin(a),2.8)
                            edge((0.,0.,2.8),p,.081,GOLD)
                            bud(p,.291,.585,ICE if j%2 else OPAL,PILOT)
