# SPDX-License-Identifier: GPL-3.0-or-later
"""Shared roof sections. The high ends of a butterfly feed the central gutter."""
from math import cos, pi, sin

from kit import (ALLOY, BRICK, CORD, DARK, ENAMEL, GOLD, INK, IVORY, MIDDLE, NEAR,
                 O, OAK, PLAIN, POT, SIDES, WATER, WOOD, CORE, DISTANT, add, beam,
                 cyl, ell, level, mix, norm, orchard, pitch, place, plank,
                 porthole, quad, shade, tube, turn, yaw)


def cornice(w, d, h, section, trim, glass, tiles):
    # Close the wall where each pitch crosses the bearing line. In particular
    # the high outer wings of a rain collector need an entire transom here.
    for side in SIDES:
        i = -1 if side>0 else 0
        x,y = section[i]
        u,v = section[i-side]
        edge = y+(v-y)*(side*w*.5-x)/(u-x)
        with place((side*w*.5,0,0),yaw(side*pi*.5)):
            with level(DISTANT if tiles else CORE):
                z = .009
                quad((-d*.5,h-.04,z),(d*.5,h-.04,z),(d*.5,edge,z),(-d*.5,edge,z),
                     (0,0,1),WATER if glass else IVORY,CORD if glass else PLAIN,d,1.)
                plank((0,edge-.048,0),(d+.07,.108,.089),trim,ENAMEL,0)
                if edge-h>.263:
                    plank((0,h+.041,0),(d+.082,.071,.084),trim,ENAMEL,0)
                    for j in range(-2,3):
                        plank((j*d*.236,(edge+h)*.5,.015),(.063,edge-h,.084),trim,ENAMEL,0)
            if edge-h>.263 and not glass:
                with level(MIDDLE):
                    for j in range(-2,2):
                        xc=(j+.5)*d*.236
                        plank((xc,(edge+h)*.5,.017),(d*.192,.249,.047),INK,WOOD,0)
                        for k in range(4):
                            with place((xc,(edge+h)*.5+.06*(k-1.5),.071),pitch(-.41)):
                                plank(O,(d*.201,.038,.09),IVORY if k==3 else trim,ENAMEL,0)


def cover(w, d, h, section, tint, trim, *, glass=False, tiles=False):
    """Continuous roof, returns, gable boards, flashing and folded seams."""
    cornice(w,d,h,section,trim,glass,tiles)
    z = d*.5
    end = z+.194
    skin = CORD if glass else ENAMEL
    for i,(x,y) in enumerate(section[1:]):
        u,v = section[i]
        slope = norm((v-y, x-u, 0))
        a,b,c,e = (u,v,-end), (x,y,-end), (x,y,end), (u,v,end)
        with level(DISTANT if tiles else CORE):
            quad(a,b,c,e,slope,tint,skin,x-u,d)
            for s in SIDES:
                r = (u,h-.02,z*s)
                q = (x,h-.02,z*s)
                quad(r,q,(x,y,z*s),(u,v,z*s),(0,0,s),
                     WATER if glass else IVORY, CORD if glass else PLAIN)
                beam((u,v,end*s),(x,y,end*s),.10,.10,trim,ENAMEL,0)
        if tiles:continue
        with level(MIDDLE):
            # A cedar soffit on the underside of each overhang.
            if not glass:
                quad(*[add(p,(0,-.064,0)) for p in [a,b,c,e]],tuple(-n for n in slope),"7d4432",WOOD)
            count = 5 if glass else 8
            for j in range(count+1):
                at = -end+2*end*j/count
                beam((u,v+.016,at),(x,y+.016,at),.043,.035,
                     trim if glass else shade(tint,.70),ENAMEL,.003)
            for s in SIDES:
                cyl((u,v+.022,(end+.044)*s),(x,y+.022,(end+.044)*s),.015,GOLD,ALLOY,5)
            cyl(a,e,.033,GOLD if glass else trim,ALLOY,7)
        with level(NEAR):
            if glass:
                for k in range(1,3):
                    cyl(mix(a,b,k/3),mix(e,c,k/3),.012,trim,ENAMEL,5)
            else:
                # A narrow repair strip over each standing seam.
                for j in range(1,8):
                    at = -end+2*end*j/8
                    cyl((u,v+.034,at),(x,y+.034,at),.008,GOLD,ALLOY,4)
    if tiles:return
    with level(CORE):
        for x,y in (section[0],section[-1]):
            plank((x,y-.027,0),(.095,.098,2*end+.066),trim,ENAMEL,0)
    with level(MIDDLE):
        for x,y in (section[0],section[-1]):
            s = 1 if x>0 else -1
            for j in (-1,0,1):
                beam((s*w*.5,h-.156,j*z*.9),(x,y-.016,j*z*.9),.073,.063,OAK)
            plank((x,y-.075,0),(.108,.022,2*end+.093),GOLD,ALLOY)


def copper_flue(p, tint, h=.65):
    with place(p):
        turn(O,[(0,.137),(.055,.163),(.108,.16),(.161,.119),(h-.12,.108),
                (h-.102,.147),(h-.057,.142),(h-.05,.108),(h,.107)],tint,POT,10)
        for y in (.198,h-.076):
            cyl((0,y,0),(0,y+.023,0),.147,GOLD,ALLOY,10)
        for s in SIDES:
            cyl((s*.097,h,0),(s*.097,h+.105,0),.013,INK,ALLOY,6)
        turn(O,[(h+.097,.177),(h+.126,.171),(h+.189,.043)],INK,ENAMEL,12)


def cottage_roof(w, d, h, style, trim, tile, loft):
    a,z=w*.5,d*.5
    if style=="terrace":
        # The original hand-set tiles at arm's reach. Keep the same ridge
        # and sweep in the long shot with only four planes.
        cap = .624 if loft else .502
        with level(NEAR):
            orchard.shingled(w,d,h,.096,cap,tile)
        shape=[(k*(a+.257)*.5,h+cap*(1.-abs(k)*.5)+.08-.096*sin(pi*abs(k)*.5)) for k in range(-2,3)]
        cover(w,d,h,shape,tile,DARK,tiles=True)
        if h<1.85:
            with level(MIDDLE):
                copper_flue((w*.31,h+.067,-d*.264),BRICK,.622)
            if loft:
                with level(NEAR):
                    for x in [-.474,.474]:
                        porthole((x,h+.19,z+.018),.108,trim)
        return
    if style=="basin":
        # Twin pitches gather rain in a deep central race. The drop pipe
        # empties through a Y connector into closed cisterns at the rear.
        wing=h+.612
        valley=h+.202
        shape=[(-a-.219,wing),(-a*.56,h+.348),(-.146,valley),(.146,valley),
               (a*.56,h+.348),(a+.219,wing)]
        cover(w,d,h,shape,tile,trim)
        with level(MIDDLE):
            for s in SIDES:
                plank((s*.141,valley+.041,0),(.048,.126,d+.5),GOLD,ALLOY)
                for j in (-1,1):
                    beam((s*.43,h+.017,z*j),(s*(a-.117),wing-.119,z*j),.085,.079,trim,ENAMEL)
                porthole((s*a*.775,h+.204,z+.01),.138,trim)
            plank((0,valley+.023,0),(.24,.04,d+.599),INK,ENAMEL)
            turn((0,valley-.31,-z-.213),[(0,.047),(.158,.058),(.27,.151),(.325,.151)],
                 GOLD,ALLOY,12)
            with place((0,0,-z),yaw(pi)):
                cistern(h,trim)
        return
    # Raised asymmetric ridge, lapped like an upturned pilot boat.
    high = .621 if loft else .512
    peak = -.145*w if loft else .055*w
    shape=[(-a-.219,h+.055),(peak,h+high),(.61*a,h+.18),(a+.218,h+.068)]
    cover(w,d,h,shape,tile,trim)
    with level(MIDDLE):
        turn((peak,h+high-.051,z+.201),[(0,.068),(.119,.083),(.18,.031)],GOLD,ALLOY,9)
        cyl((peak,h+high,-z-.24),(peak,h+high,z+.249),.056,GOLD,ALLOY,9)
        for s in SIDES:
            with place((peak,h+.201,z*s),yaw(pi if s==-1 else 0)):
                porthole(O,.17,trim)
        if h<1.85:
            copper_flue((w*.287,h-.01,-d*.266),"664537",.644)
    with level(NEAR):
        for s in SIDES:
            # Paired carved ends with inlaid brass pins.
            for x in (-a-.213,a+.213):
                p=(x,h+.11,s*(z+.244))
                ell(p,(.068,.085,.077),OAK,WOOD,8,5)
                cyl(p,add(p,(0,0,s*.09)),.038,GOLD,ALLOY,8)


def cistern(h, trim):
    # The overflow standpipe, two bands and a scaled sight glass.
    turn((0,0,.182),[(.081,.146),(.12,.18),(.62,.18),(.714,.158),(.757,.081)],trim,ENAMEL,12)
    for y in (.143,.582,.697):
        cyl((0,y,.182),(0,y+.031,.182),.192,GOLD,ALLOY,12)
    tube([(0,h+.16,.217),(0,h-.1,.217),(0,.916,.198),(0,.737,.178)],.041,GOLD,ALLOY,7)
    for y in (.821,h-.265):
        cyl((0,y,.209),(0,y+.055,.209),.057,INK,ALLOY,8)
        plank((0,y,.106),(.106,.051,.232),INK,ENAMEL)
    plank((0,.366,.371),(.079,.383,.044),INK,ENAMEL)
    plank((0,.318,.397),(.04,.218,.016),WATER,CORD)
    for k in range(4):
        plank((.041,.264+.061*k,.396),(.044,.012,.018),IVORY,ENAMEL,0)


def conservatory_roof(w,d,h,style,trim,arched):
    a,z=w*.5,d*.5
    if arched:
        with level(CORE):
            orchard.curved_band(O,h,a,.612,-z,d,"85b9bc",CORD,16,rev=CORD)
        with level(MIDDLE):
            for j in range(6):
                tube(orchard.arc((0,h,-z+d*j/5),a+.026,.632,n=16),.044,trim,ENAMEL,5)
            for j in range(1,8):
                q=pi*j/8
                x,y=(a+.012)*cos(q),h+.628*sin(q)
                cyl((x,y,-z-.04),(x,y,z+.04),.018,GOLD,ALLOY,5)
                if j%2:
                    for s in SIDES:
                        cyl((0,h,s*(z+.032)),(x,y,s*(z+.032)),.021,trim,ENAMEL,6)
        return
    if style=="basin":
        # Raised edge collectors divert rain past the hot flues.
        shape=[(-a-.074,h+.469),(-a*.62,h+.413),(-.34,h+.569),
               (.34,h+.569),(a*.62,h+.413),(a+.074,h+.469)]
    else:
        shape=[(-a-.106,h+.049),(-a*.32,h+.558),(a*.32,h+.558),(a+.106,h+.049)]
    cover(w,d,h,shape,WATER,trim,glass=True)
    with level(MIDDLE):
        for s in SIDES:
            for j in range(4):
                plank((0,h+.06+j*.066,(z+.038)*s),(.59-j*.058,.047,.088),trim,ENAMEL)
            if style=="basin":
                x=s*.62*a
                tube([(x,h+.413,-z-.19),(x,h+.308,-z-.19),(0,h+.117,-z-.19)],.049,GOLD,ALLOY,6)
            else:
                for k in range(2):
                    beam((s*.31*w,h-.018,(z+.03)*(-1 if k else 1)),
                         (s*.16*w,h+.546,(z+.03)*(-1 if k else 1)),.051,.068,trim,ENAMEL)
        if style=="basin":
            with place((0,0,-z),yaw(pi)):cistern(h,trim)


def process_roof(w, d, h, style, trim):
    # Only the existing Seed Bank has a paired water manifold. Both coastal
    # districts keep the two distinct chimney stacks of the smokehouse.
    if style=="terrace":
        with level(CORE):
            for s in SIDES:
                cyl((0,h+.56,s*.41),(0,h+1.093,s*.41),.262,trim,ENAMEL,10)
        with level(MIDDLE):
            for s in SIDES:
                z=.41*s
                for y in (.593,.937,1.072):
                    cyl((0,h+y,z),(0,h+y+.035,z),.272,GOLD,ALLOY,12)
                turn((0,h+1.1,z),[(0,.257),(.081,.176),(.114,.056),(.176,.056)],OAK,ALLOY,10)
                tube([(.174,h+.82,z),(.372,h+.82,z),(.507,h+.743,z),(.51,h+.54,z)],
                     .038,GOLD,ALLOY,7)
            cyl((0,h+1.271,-.45),(0,h+1.271,.45),.068,INK,ALLOY,8)
    else:
        with level(MIDDLE):
            for s in SIDES:
                copper_flue((-.066,h+.49,.382*s),INK if s==1 else "793c2b",.659 if s==1 else .931)
        with level(CORE):
            for s in SIDES:
                cyl((-.066,h+.481,.382*s),(-.066,h+(1.03 if s==1 else 1.308),.382*s),.094,INK,ALLOY,7)
