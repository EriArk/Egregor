# SPDX-License-Identifier: GPL-3.0-or-later
"""Timber, fired tile and cane. All three systems land on the same four piers."""
from math import cos, pi, sin
from forge import O, box, mix, norm, place, shade, tube
from casting import band, bar, disk, slab
from joinery import (BRASS, CANE, CEDAR, CLOTH, CREAM, FIR, GOLD, HONEY, HOUSE, LINEN, METAL,
                     OAK, PAINT, PLASTER, SEA, SIDES, SKY, SOAP, SUN, TRIM, WOOD, bay, edge,
                     ellipse, petal, plaque, sheet, tablet)


def portal(style):
    # Raised gate across the top of the stall. The carved thresholds stop
    # 30 mm above the operations volume and never project across the aisle.
    slab((0,3.662,.223),(5.748,.192,.341),FIR,WOOD)
    for s in SIDES:
        box((2.751*s,2.283,.277),(.207,2.943,.212),CEDAR,WOOD,.014)
        plaque((2.751*s,2.197,.389),.062,2.718,SOAP,TRIM)
        for y in (1.029,3.189):
            box((s*2.751,y,.278),(.238,.092,.279),BRASS,METAL,.009)
        if style=="terrace":
            # Doubled angled eaves cut to a small overhanging hip.
            path = [(s*x,y,.275) for x,y in
                    ((.36,4.469),(.77,4.279),(1.97,3.979),(2.514,3.956),(2.845,4.047))]
            sheet(path,[(x,3.714,z) for x,y,z in path],SOAP,HOUSE)
            band(path,.181,.236,CEDAR,WOOD)
            edge([(x,y-.025,z+.129) for x,y,z in path],.041,GOLD)
            for k in range(5):
                x = (.809+k*.392)*s
                h = .452-k*.064
                slab((x,3.705+h*.5,.344),(.068,h,.114),HONEY,WOOD)
            for k in range(3):
                slab((s*(2.771-.074*k),3.571+.133*k,.32),(.231+.121*k,.094,.275),
                     HONEY if k%2 else SEA,WOOD)
        elif style=="estuary":
            stitches = [(s*(.364+2.38*i/14),4.084+.361*cos(pi*i/14)+.171*sin(pi*i/7),.244)
                        for i in range(15)]
            sheet(stitches,[(x,3.641,z) for x,y,z in stitches],SOAP,TRIM)
            band(stitches,.104,.142,OAK,WOOD)
            tube([(x,y,z+.09) for x,y,z in stitches],.037,CREAM,CANE,6)
            for k in range(6):
                path = ellipse(s*(.644+.36*k),3.927,.322,.184,.173,5,pi,2*pi)
                path = [(x,y+(5-k)*.055,z) for x,y,z in path]
                sheet(path,[(x,y+.126,z-.105) for x,y,z in path],
                      SOAP if k%2 else LINEN,TRIM if k%2 else CLOTH)
                edge(path,.025,BRASS)
            for k in (-1,0,1):
                petal((s*2.778,3.505,.415),s*(.295+.438*k),.092,.58,CREAM,CANE)
    if style=="basin":
        curve = ellipse(0,3.703,.237,2.713,.759,24)
        sheet(curve,[(x,3.697,z) for x,y,z in curve],SEA)
        band(curve,.192,.231,SOAP,HOUSE)
        edge([(x,y,z+.12) for x,y,z in curve],.044,GOLD)
        for i,(p,q) in enumerate(zip(curve,curve[1:])):
            if i in (11,12):
                continue
            def inset(point,t):
                return (point[0]*(1.-.029*t),max(3.588,point[1]-.132*t),.335)
            points = [inset(mix(p,q,k),t) for k,t in ((.068,1),(.932,1),(.866,2.5),(.134,2.5))]
            tablet(points,SUN if i%2 else "83e6ea",SKY)
        for s in SIDES:
            with place((s*2.716,3.754,.41)):
                disk(O,.171,.045,GOLD,METAL,12)
                disk((0,0,.046),.118,.025,SOAP,HOUSE,12)
            # A paired porcelain post below each springing stone.
            for x in (2.663,2.829):
                tube([(s*x,1.073,.384),(s*x,3.452,.384)],.038,CREAM,PAINT,7)


def profile(style):
    if style=="terrace":
        half = [(6.306,4.734),(4.617,4.794),(3.667,5.274),
                (2.451,5.661),(1.324,6.027),(1.324,6.393),(.493,6.637),(0,6.693)]
    elif style=="basin":
        half = [(6.306,4.899),(4.999,5.191),(4.364,4.843)]
        half += [(4.234*cos(i*pi/20),4.84+1.833*sin(i*pi/20)) for i in range(11)]
    else:
        half = [(6.306,5.56),(5.264,5.168),(4.076,4.894),(3.481,4.881),(2.611,4.993),
                (1.73,5.272),(1.226,5.652),(.754,6.105),(.414,6.499),(0,6.716)]
    return [(-x,y) for x,y in half]+half[-2::-1]


def roofs(style,outline):
    sections = (0,1,2,3)
    for (x,y),(u,v) in zip(outline,outline[1:]):
        radiance = (abs((x+u)*.5)<(1.42 if style!="estuary" else .85))
        radiance |= (style=="basin" and 3.4<abs((x+u)*.5)<4.32)
        detail = {"estuary":(LINEN,CANE),"basin":("d5dcc8",PLASTER),
                  "terrace":(HONEY,WOOD)}[style]
        for k in sections:
            a,b = -5.75+2.875*k,-5.75+2.875*(k+1)
            c,m = detail
            if radiance:
                c,m = ("c1f6ec" if k%2 else "ffe5bc"),SKY
            normal = norm((v-y,x-u,0))
            tablet([(x,y,a),(u,v,a),(u,v,b),(x,y,b)],shade(c,.94+k%2*.06),m,normal)
        slab((x,y-.023,0),(.101,.132,11.497),FIR if style!="basin" else SEA,WOOD)


def truss(style,z,outline,load_bearing):
    path = [(x,y-.108,z) for x,y in outline]
    band(path,.167,.173,FIR if style!="basin" else SEA,WOOD if style!="basin" else PAINT)
    if not load_bearing:
        return
    for s in SIDES:
        x = s*(3.05 if z<0 else 3.72)
        if style=="terrace":
            box((x,4.755,z),(.251,1.143,.259),OAK,WOOD,.013)
            for k in SIDES:
                bar((x,4.336,z),(x+k*1.152,4.934,z),.12,.152,HONEY,WOOD)
                slab((x+k*.33,4.571,z),(.635,.079,.26),BRASS,METAL)
            # Raised tie over the centre sign, a continuous load path out
            # to the eaves. The two gold pins sit at the scarf joints.
            path = [(s*u,v,z) for u,v in ((0,5.223),(.936,5.061),(2.113,4.369),(6.18,4.369))]
            band(path,.177,.211,CEDAR,WOOD)
            for u,v,w in path[1:3]:
                disk((u,v,w+.097),.067,.042,GOLD,METAL,8)
            for i,foot in enumerate((5.171,4.884,4.424,4.424,4.424)):
                h = 5.774-.274*i-foot
                slab((s*(i*.898+.413),foot+h*.5,z),(.102,h,.125),HONEY,WOOD)
            bar((x,4.453,z),(s*.074,5.959,z),.101,.129,CREAM,WOOD)
        elif style=="basin":
            for k in SIDES:
                path = ellipse(x+k*1.434,4.296,z,1.434,1.076,10,0 if k<0 else pi/2,
                               pi/2 if k<0 else pi)
                band(path,.149,.206,LINEN,PAINT)
                edge([(u,v,w+.109) for u,v,w in path],.031,BRASS)
            slab((x,4.75,z),(.172,.973,.241),SOAP,HOUSE)
            bar((x,4.282,z),(s*4.05,4.86,z),.147,.178,SEA,PAINT)
        else:
            for k in SIDES:
                tube([(x,4.307,z),(x+k*.183,4.622,z),(x+k*.586,4.824,z),
                      (x+k*1.045,4.934,z)],.091,HONEY,CANE,7)
            slab((x,4.603,z),(.137,.668,.162),OAK,WOOD)
            for i in range(4):
                slab((x,4.364+.058*i,z),(.324,.024,.319),CREAM,CANE)
    if style=="terrace":
        slab((0,5.873,z),(.205,1.408,.203),OAK,WOOD)
    elif style=="basin":
        edge(ellipse(0,4.534,z+.113,3.829,1.806,20),.074,GOLD)
    else:
        # Two curved braces meet at the hanging king post.
        tube([(i*.451,4.562+.887*((abs(i)-4.5)/4.5)**2,z)
              for i in range(-8,9)],.031,BRASS,METAL,6)
        slab((0,6.027,z),(.089,1.232,.092),BRASS,METAL)


def hall(style):
    for i in range(3):
        with bay(i):
            portal(style)
    outline = profile(style)
    roofs(style,outline)
    # Pair the smaller ribs on either side of the high shop signs.
    for z in (-5.57,-2.58,-.969,1.169,3.065,5.598):
        truss(style,z,outline,z in (-2.58,3.065))
    for s in SIDES:
        # The continuous plate sits behind the trade medallions. A second
        # cleat above it receives the slings of the mews and elbow lamps.
        slab((s*3.941,4.383,0),(.219,.207,11.44),HONEY,WOOD)
        slab((s*3.941,4.398,0),(.257,.031,11.45),GOLD,METAL)
        slab((s*3.941,4.836,0),(.123,.105,11.46),FIR,WOOD)
        for z in (-5.454,-2.58,-.969,1.169,3.065,5.454):
            slab((s*3.941,4.625,z),(.139,.414,.182),CEDAR,WOOD)
        # The north posts sit inboard. Carry the load onto the long plate.
        slab((s*3.478,4.343,-2.58),(1.248,.148,.375),SOAP,HOUSE)
        slab((s*3.805,4.336,3.065),(.714,.159,.389),SOAP,HOUSE)
