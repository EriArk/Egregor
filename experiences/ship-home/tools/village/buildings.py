# SPDX-License-Identifier: GPL-3.0-or-later
"""Combinations of district joinery and trade-specific work bays."""
from math import pi, sin
import kit as k
from kit import (ALLOY, BRICK, CANVAS, CORE, CORD, DARK, DISTANT, ENAMEL, GOLD, HEMP, INK,
                 IVORY, LEAF, LIGHT, MIDDLE, MID_ONLY, NEAR, SKYLINE, O, OAK, PLAIN, POT, SIDES, WATER,
                 WOOD, beam, botanics, box, choose, cyl, diamond, ell, float_line,
                 level, nursery, orchard, pitch, place, plank, quay, roll, rr,
                 shade, shutter_window, tube, turn, uniform, yaw)
from details import collector, landing_gear, trellis
from roofs import conservatory_roof, cottage_roof, process_roof

# Plaster or lapstrake siding, shutters, kiln tile or standing seams, canvas.
PALETTES = {
    "terrace":("f4cd94","277467","bc4f2b","e09935"),
    "estuary":("80b6ac","195563","a9442b","287e89"),
    "basin":("cfdaca","305675","37868a","5079a6"),
}


def crest(p, style, size):
    """Inlaid nursery spray, openwork fish or paired rain drops."""
    with place(p, uniform(size)):
        if style=="terrace":
            orchard.crest((0,-.119,0),.133)
            return
        if style=="estuary":
            ell((.01,0,0),(.138,.071,.025),GOLD,ALLOY,10,5)
            for s in SIDES:
                with place((-.078,0,0),roll(s*.709)):
                    ell((-.054,0,0),(.086,.031,.016),GOLD,ALLOY,7,4)
            ell((.087,.013,.027),(.015,.015,.009),DARK,ENAMEL,7,4)
        else:
            for s in SIDES:
                with place((s*.058,-.037,0),roll(s*.193)):
                    turn(O,[(-.036,.012),(-.011,.046),(.022,.051),(.064,.037),(.138,.002)],GOLD,ALLOY,8)
            tube([(i*.031,-.118+.012*sin(i*1.25),0) for i in range(-5,6)],.009,IVORY,ENAMEL,5)


def timber(w,d,h,style,trim,wall,depot):
    a,z=w*.5,d*.5
    # Recess the clerk and ledger shelves inside the existing wall volume.
    with level(CORE):
        if depot:
            box((0,h*.5,-.506),(w,h,d-1.012),wall,PLAIN,.012)
            for x,b in [(-w*.233,w*.534),(w*.470,w*.060)]:
                box((x,h*.5,z-.506),(b,h,1.012),wall,PLAIN,.009)
            box((w*.237,h-.146,z-.502),(w*.41,.292,1.011),wall,PLAIN,.009)
            box((w*.237,.291,z-.088),(w*.417,.58,.176),trim,ENAMEL,.009)
            plank((w*.237,.884,z-.996),(w*.401,1.536,.052),DARK,WOOD,0)
            plank((w*.237,.108,z-.503),(w*.416,.066,.998),OAK,WOOD,0)
        else:
            box((0,h*.5,0),(w,h,d),wall,PLAIN,.021)
        for y in (.242,h-.073):
            plank((0,y,0),(w+.07,.094,d+.074),OAK if style=="terrace" else trim,WOOD,0)
        for s in SIDES:
            for x in [-a,a]:
                plank((x,h*.5,s*z),(.132,h,.137),DARK if style=="terrace" else trim,WOOD,0)
    with level(MIDDLE):
        plank((0,h-.138,0),(w+.089,.032,d+.084),GOLD,ALLOY)
        for s in SIDES:
            for x in [-a,a]:
                for y in (.207,1.353,h-.067):
                    plank((x,y,s*z),(.144,.048,.152),GOLD if y>1 else trim,ALLOY)
            # Plaster infill on the terraces, lapped boards along the marsh.
            with place((s*a,0,0),yaw(s*pi*.5)):
                if style=="terrace":
                    for j in SIDES:
                        beam((j*(z-.049),.297,.029),(j*z*.685,.546,.03),.086,.089,OAK)
                else:
                    for i in range(9):
                        col = shade(wall,rr(.83,1.084))
                        plank((0,.344+i*.139,.004),(d-.119,.133,.028),col,WOOD,0)
    if style!="terrace":
        with level(MIDDLE):
            for j in range(9):
                for s in SIDES:
                    if depot and s==1:continue
                    plank((0,.343+j*.139,s*(z+.004)),(w-.13,.132,.029),
                          shade(wall,rr(.86,1.072)),WOOD,0)


def drape(w,z,h,style,trim,cloth):
    # The sign clears a standing player at the inside of a bend. Shallow
    # fabric stays over the counter and leaves the full road width free.
    with level(CORE):
        for j in range(11):
            x=(j-5)*w*.9/11
            tint=cloth if j%2==0 else IVORY
            with place((x,h+.131,z+.368),pitch(.148)):
                plank(O,(w*.9/11+.001,.046,.813),tint,CANVAS,0)
        plank((0,1.966,z+.713),(w*.886,.039,.111),trim,ENAMEL,0)
    with level(SKYLINE):
        plank((0,1.794,z+.718),(w*.87,.30,.1),INK,ENAMEL,0)
    with level(MIDDLE):
        orchard.sign(0,1.794,z+.718,w*.87,.10)
        for j in range(11):
            x=(j-5)*w*.9/11
            ell((x,1.656,z+.688),(w*.9/22,.059,.043),IVORY if j%2 else cloth,CANVAS,8,4)
        for s in SIDES:
            x=s*w*.414
            beam((x,1.336,z+.042),(x,1.94,z+.664),.048,.054,OAK)
            plank((x,1.951,z+.358),(.059,.063,.729),DARK)
            for h2 in (1.309,1.422):
                plank((x,h2,z+.052),(.111,.064,.109),GOLD,ALLOY)
    with level(NEAR):
        for s in SIDES:
            x=s*w*.414
            # Dyed shop pennants with a different weave for each trade.
            plank((x,1.052,z+.12),(.255,.626,.024),trim,CANVAS)
            for y in (.791,.835,1.298):
                plank((x,y,z+.14),(.25,.017,.016),HEMP,CANVAS)
            crest((x,1.076,z+.144),style,.657)
        for j in range(-4,6):
            x=(j-.5)*w*.9/11
            tube([(x,h+.21,z-.01),(x,h+.15,z+.363),(x,1.971,z+.774)],.006,HEMP,PLAIN,4)


def exchange(w,z,h,style,trim,cloth):
    x=w*.21
    drape(w,z,h,style,trim,cloth)
    with level(CORE):
        plank((x,.584,z+.096),(.425*w,.099,.403),OAK,WOOD,.014)
        for s in SIDES:
            plank((w*(.237+.201*s),1.052,z+.026),(.063,1.041,.093),trim,ENAMEL,0)
    with level(MIDDLE):
        plank((x,.563,z+.292),(.417*w,.03,.047),GOLD,ALLOY)
        for s in SIDES:
            plank((x+.175*w*s,.343,z+.047),(.052,.41,.088),GOLD,ALLOY)
        # Light around the glazed office door, not in front of the clerk.
        orchard.lantern((-.033*w,1.14,z+.274))
        with place((x,0.,z-.956)):
            for y in (.781,1.21):
                plank((0,y,0),(.363*w,.046,.183),OAK)
                for j in range(5):
                    b=(j-2)*w*.066
                    col=choose(["7c4631","a9763a","8a9a70","6d9590"])
                    plank((b,y+.109,.012),(w*.06,.165,.113),col,ENAMEL,.006)
                    plank((b,y+.118,.072),(.081,.043,.015),IVORY,PLAIN,0)
        crest((x,.348,z+.061),style,1.11)
    with level(MID_ONLY):
        plank((x+.093,.799,z+.143),(.378,.329,.256),DARK,WOOD,0)
        plank((x+.093,.80,z+.28),(.311,.126,.021),"74cdaf",LIGHT,0)
        for s in SIDES:
            plank((s*w*.414,1.052,z+.12),(.255,.626,.024),trim,CANVAS,0)
            plank((s*w*.414,1.06,z+.142),(.136,.069,.029),GOLD,ENAMEL,0)
    with level(NEAR):
        # Pier 03's mechanical stock till, its brass hood, dial tubes and key.
        with place((x+.093,.635,z+.143),yaw(-.21)):
            nursery.till(O)
        with place((x-.40,.633,z+.128),yaw(-.17)):
            for i in range(4):
                plank((.016*i,.006+i*.011,.005*i),(.231,.011,.154),IVORY,PLAIN,.002)
            plank((.018,.049,.024),(.223,.009,.142),trim,ENAMEL,.003)
            diamond((.052,.055,.018),.048,GOLD)
        if style=="terrace":
            botanics.little_pot((x+.136*w,.642,z+.131),.079,2,enamel=True)
        else:
            turn((x+.136*w,.64,z+.121),[(0,.059),(.027,.069),(.128,.044),(.147,.047)],
                 GOLD,ALLOY,8)
        # One actual, supported wharf packing crate on the returns shelf.
        with place((0,0,-z),yaw(pi)):
            plank((0,.227,.18),(.84,.113,.382),OAK)
            quay.packing_crate((0,.284,.189),.58,.292,.296,strap=2)


def lintel(w,z,trim,style,loft):
    # A canopy over the doorstep, shallow enough to clear the footbridge.
    with level(MIDDLE):
        for j in range(7):
            with place((-.22*w+(j-3)*.134,1.587,z+.119),pitch(.174)):
                plank(O,(.133,.044,.254),IVORY if j%2 else trim,CANVAS)
        for s in SIDES:
            x=-.22*w+s*.413
            beam((x,1.345,z+.02),(x,1.574,z+.216),.042,.043,OAK)
    with level(NEAR):
        orchard.lantern((-.22*w+.618,1.119,z+.247))
        if style=="terrace":
            botanics.trailing_vine((w*.344,.579,z+.239),-.134,.366,.053)
        elif style=="estuary" and loft:
            float_line((.204*w,1.401,z+.145),1.084,7,trim)
        elif style=="basin":
            for s in SIDES:
                for j in range(3):
                    diamond((s*w*.429,1.18-j*.135,z+.055),.072,trim)


def dwelling(w,d,style,depot=False,loft=False):
    wall,trim,tile,cloth=PALETTES[style]
    if loft:
        wall,trim,tile=(("f2b178","64804c","358476") if style=="terrace"
                        else ("ce6945","254154","336f75"))
    z=d*.5
    h=1.88 if depot else 1.68
    k.sill(w,d)
    timber(w,d,h,style,trim,wall,depot)
    cottage_roof(w,d,h,style,trim,tile,loft or depot)
    k.door(w,z,trim,True)
    for s in SIDES:
        with place((s*w*.5,0,0),yaw(s*pi*.5)):
            shutter_window((0,.978,.016),(d*.384 if loft else d*.416),.60,trim,
                           shutters=style!="basin",planter=style=="terrace" or not depot and s<0)
            if depot and s<0:
                if style=="terrace":trellis(d,trim)
                elif style=="estuary":landing_gear(d,trim)
                else:collector(w,d,h,trim)
            if style=="estuary" and s==1:
                with level(NEAR):
                    float_line((0,.60,.071),d*.76,9,trim,True)
            if style=="basin":
                with level(MIDDLE):
                    for u in SIDES:
                        with place((u*d*.303,.98,.197),yaw(u*.31)):
                            plank(O,(d*.21,.714,.05),trim,ENAMEL)
                            for y in (-.22,.22):
                                plank((0,y,.029),(d*.22,.05,.019),GOLD,ALLOY)
        with place((0,0,-z),yaw(pi)):
            shutter_window((s*w*.242,1.052,.015),w*.239,.572,trim,shutters=False)
    if depot:
        exchange(w,z,h,style,trim,cloth)
    else:
        shutter_window((w*.216,.973,.023),.781,.632,trim,shutters=w>3.,planter=True)
        lintel(w,z,trim,style,loft)


def display(w,z,style,trim):
    x=w*.217
    with level(SKYLINE):
        # Keep the boards under world-space lettering right up to its fade.
        plank((0,1.71,z+.21),(2.10,.30,.13),INK,ENAMEL,0)
        plank((x,.643,z+.197),(1.069,.081,.349),OAK,WOOD,0)
        if style!="terrace":
            plank((x,1.351,z+.24),(1.109,.04,.04),GOLD,ALLOY,0)
    with level(MIDDLE):
        orchard.sign(0,1.71,z+.21,2.10,.13)
        for s in SIDES:
            plank((s*.844,1.706,z+.077),(.065,.227,.179),OAK)
        # The shelf and the empty hooks remain when all stock is committed.
        plank((x,.643,z+.197),(1.069,.081,.349),OAK)
        plank((x,.656,z+.369),(1.077,.022,.017),GOLD,ALLOY)
        for s in SIDES:
            beam((x+s*.443,.409,z+.036),(x+s*.443,.619,z+.308),.046,.043,trim,ENAMEL)
            plank((x+s*.507,1.,z+.088),(.048,.894,.058),trim,ENAMEL)
        if style!="terrace":
            for s in SIDES:
                plank((x+s*.507,1.346,z+.164),(.049,.054,.254),OAK)
            cyl((x-.552,1.351,z+.24),(x+.552,1.351,z+.24),.021,GOLD,ALLOY,8)
        else:
            # Small seed jars on the inner high shelf are distinct from
            # the dispatch baskets below them.
            plank((x,1.236,z+.133),(1.057,.061,.217),trim,ENAMEL)
            for i in range(5):
                b=x+(i-2)*.191
                cyl((b,1.266,z+.143),(b,1.431,z+.143),.065,choose(["af6234","cb913e","748345"]),POT,10)
                cyl((b,1.418,z+.143),(b,1.459,z+.143),.069,GOLD,ALLOY,10)
        orchard.lantern((-.062,1.113,z+.264))
    with level(NEAR):
        for s in SIDES:
            crest((s*.866,1.71,z+.282),style,.71)
        if style=="terrace":
            botanics.trailing_vine((x+.479,1.469,z+.066),.119,.722,.054)
        elif style=="estuary":
            float_line((w*.21,.481,z+.122),.855,5,trim,net=True)
        else:
            # A second drip tray drains the hooks into the lidded basin.
            turn((x,.119,z+.192),[(.011,.106),(.116,.145),(.146,.139),(.161,.063)],
                 trim,ENAMEL,12)
            cyl((x,.279,z+.19),(x,.593,z+.19),.043,GOLD,ALLOY,8)
            tube([(x+s*.397,.591,z+.19) for s in SIDES],.022,GOLD,ALLOY,6)


def trays(w,d,style,trim):
    # True Pier 03 glazed pottery and folded foliage, in shallow side bays.
    for s in SIDES:
        with place((s*w*.5,0,0),yaw(s*pi*.5)):
            with level(MIDDLE):
                plank((0,.446,.106),(d*.842,.098,.245),OAK)
                for j in (-1,0,1):
                    beam((j*.32*d,.213,0),(j*.32*d,.42,.197),.05,.038,DARK)
            with level(MID_ONLY):
                for j in range(5):
                    x=d*.168*(j-2)
                    col=choose(["c56d44","d7903a","97835e"])
                    cyl((x,.49,.11),(x,.632,.11),.092,col,POT,5)
                    ell((x,.711,.119),(.115,.149,.123),
                        "789f41" if j%2 else "3b864b",LEAF,5,3)
                if style=="estuary":
                    float_line((0,1.75,.086),d*.766,9,trim)
            with level(NEAR):
                if style=="estuary":
                    float_line((0,1.75,.086),d*.766,9,trim,net=True)
                for j in range(5):
                    x=d*.168*(j-2)
                    if j==1 and style=="terrace":
                        botanics.little_pot((x,.5,.119),.109,4,label=True)
                        continue
                    turn((x,.49,.117),[(0,.063),(.031,.075),(.119,.091),(.124,.099),(.151,.097)],
                         choose(["c66638","914634","dd955f","56a992"]),POT,9)
                    for _ in range(7):
                        with place((x,.627,.113),roll(rr(-1.18,1.18))):
                            orchard.frond(rr(.13,.339),choose(["4a7d38","77a344","a9b943","3b834c"]))


def greenhouse(w,d,style,works=False,high=False):
    trim=PALETTES[style][1]
    h=1.88
    z=d*.5
    if high:trim="578a50" if style=="terrace" else "a95638"
    k.sill(w,d)
    # The orchard's removable potting trays, vault, louvres and vents
    # remain a complete module. Its simpler distance levels share the arc.
    classic = style=="terrace" and high and not works
    if classic:
        k.door_panel(w,z,trim)
        with level(NEAR):orchard.hothouse(w,d,h,trim,False,0)
        with level(DISTANT):
            box((0,.99,0),(w,1.79,d),WATER,CORD,0)
            orchard.curved_band(O,h,w*.5,.66,-z,d,"8ec1bb",CORD,12,rev=CORD)
            plank((0,.27,0),(w+.055,.35,d+.055),trim,ENAMEL,0)
            plank((0,h,0),(w+.08,.081,d+.093),OAK,WOOD,0)
            for j in range(5):
                tube(orchard.arc((0,h,-z+d*j/4),w*.5,.686,n=12),.04,trim,ENAMEL,4)
        with level(MID_ONLY):
            for s in SIDES:
                plank((s*w*.5,1.07,0),(.058,.043,d+.084),IVORY,WOOD,0)
                for j in range(-2,3):
                    plank((s*w*.5,1.076,j*d*.244),(.115,1.621,.066),trim,ENAMEL,0)
                    plank((w*j*.167,1.128,s*z),(.041,1.436,.093),trim,ENAMEL,0)
                plank((s*(w*.5+.104),.58,0),(.239,.201,.827*d),BRICK,POT,0)
                plank((s*(w*.5+.104),.69,0),(.256,.163,.807*d),"699241",LEAF,0)
        return
    arched=style=="terrace" and works or style=="estuary" and not works and not high
    with level(CORE):
        box((0,1.067,0),(w,1.589,d),"598f9d",CORD,.01)
        plank((0,.292,0),(w+.078,.343,d+.087),trim,ENAMEL,.01)
        for y in (.47,1.825):
            plank((0,y,0),(w+.105,.094,d+.095),OAK,WOOD,0)
        for s in SIDES:
            for x in (-w*.5,w*.5):
                plank((x,.994,s*z),(.11,1.772,.116),trim,ENAMEL,0)
    with level(MIDDLE):
        for s in SIDES:
            for i in range(1,5):
                plank((s*w*.5,1.115,d*(i/5-.5)),(.081,1.363,.05),trim,ENAMEL,0)
            for j in range(1,6):
                plank((w*(j/6-.5),1.12,s*z),(.05,1.341,.078),trim,ENAMEL,0)
            for y in (.951,1.471):
                plank((0,y,s*z),(w,.028,.081),IVORY,ENAMEL,0)
                plank((s*w*.5,y,0),(.083,.028,d),IVORY,ENAMEL,0)
    conservatory_roof(w,d,h,style,trim,arched)
    trays(w,d,style,trim)
    k.door(w,z,trim,works)
    if works:
        display(w,z,style,trim)
        process_roof(w,d,h,style,trim)
    else:
        with level(MIDDLE):
            orchard.lantern((-.025,1.271,z+.274))
            crest((0,h+.156,z+.061),style,.926)
        with level(NEAR):
            orchard.wreath((.219*w,.577,z+.169),w*.307)
            if style=="terrace":
                botanics.trailing_vine((w*.381,.63,z+.172),-.108,.344,.06,True)
            elif style=="estuary":
                float_line((.21*w,1.587,z+.099),w*.347,7,trim,True)
