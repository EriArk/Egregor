# SPDX-License-Identifier: GPL-3.0-or-later
"""The deep counter, framing, shore-side lifesaving gear and pantry."""
from tackle import *


def register(lod, timber):
    # A continuous heavy cupboard matches the walker's stop plane.
    box((0,.38,.0),(9.32,.76,2.32),timber,WOOD,.026 if not lod else 0.)
    box((0,.767,.0),(9.36,.1,2.48),CHALK,WOOD,.018 if not lod else 0.)
    box((0,.708,.014),(9.36,.056,2.44),GOLD,ALLOY,0)
    box((0,.071,0),(9.35,.141,2.39),TAR,ALLOY,0)
    if lod==2:
        return
    for j in range(8):
        u = (j-3.5)*1.147
        box((u,.403,1.169),(1.11,.473,.036),SALT,HULL,0)
        if not lod:
            for k in range(3):
                box((u+(k-1)*.325,.4,1.193),(.314,.379,.028),shade(timber,1.26-.154*(k%2)),WOOD,0)
            latch((u,.528,1.207),.167)
            for s in SIDES:
                box((u+.476*s,.22,1.219),(.13,.081,.037),BRONZE,ALLOY,.007)
    # A length of half round brass protects the front edge of the wood.
    cyl((-4.65,.78,1.24),(4.65,.78,1.24),.021,COPPER,ALLOY,6)
    for s in SIDES:
        box((4.66*s,.12,0),(.073,.19,2.47),BRONZE,ALLOY,0)
        for k in range(5):
            box((4.667*s,.413,(k-2)*.413),(.052,.41,.389),TEAK,WOOD,0)


def frame(lod, timber=CEDAR, lamps=True):
    register(lod,timber)
    # Dark backing over tongue-and-groove lining. Shelf ends actually
    # enter the upright at each bay. No doorway or empty merchant seat.
    box((0,1.588,-1.049),(9.219,1.578,.14),SHADE,WOOD,0)
    if lod<2:
        for i in range(7):
            box((0,.925+i*.201,-.965),(9.169,.19,.044),shade(timber,.62+i*.035),WOOD,0)
    for s in SIDES:
        for z in [-1.,1.027]:
            for x in [s*2.139,s*4.548]:
                box((x,1.626,z),(.145,1.674,.146),timber,WOOD,.014 if not lod else 0.)
                if lod<2:
                    for y in (.95,2.106):
                        box((x,y,z),(.182,.093,.183),COPPER,ALLOY,0)
        box((s*4.521,1.558,-.03),(.107,1.55,2.108),shade(timber,.73),WOOD,0)
        box((s*2.145,1.517,.153),(.069,1.43,1.66),shade(timber,.79),WOOD,0)
        box((s*3.337,1.392,-.481),(2.27,.07,1.014),TEAK,WOOD,0)
        box((s*3.337,1.398,.015),(2.29,.067,.05),GOLD,ALLOY,0)
        with place((s*4.612,1.56,0),yaw(s*pi*.5)):
            if lod<2:
                box((0,.281,-.029),(1.75,.469,.093),SALT,HULL,0)
                for z in [-.56,-.37]:
                    box((0,z,-.04),(1.78,.144,.088),RUSK,WOOD,0)
                box((0,.394,.073),(.078,.211,.143),GOLD,ALLOY,0)
            lifebuoy((0.,-.052,.092),.405,lod)
    # The shutter is carried by the lower runner. The lamp is outboard
    # of it and illuminates the stock from above after a delivery.
    box((0,2.288,1.033),(9.328,.187,.221),SALT,HULL,0)
    box((0,2.239,-.046),(9.29,.093,2.182),timber,WOOD,0)
    if lod<2:
        box((0,2.362,1.142),(9.318,.036,.051),GOLD,ALLOY,0)
        box((0,2.227,1.142),(9.302,.024,.024),CHALK,LIGHT,0)
        box((0,2.143,.686),(4.188,.15,.332),COPPER,ALLOY,0)
        box((0,2.145,.94),(1.571,.119,.264),SHADE,ALLOY,.015)
        box((0,2.073,.945),(1.424,.063,.213),LAMP,LIT,0)
        for s in SIDES:
            for x in ([s*3.197,s*4.34] if lamps else []):
                post((x,2.26,.978),(x,1.995,.978),.047,BRONZE,ALLOY)
                lantern((x,1.861,.978),.087,LAMP,lod)
            post((s*4.49,1.719,1.036),(s*3.93,2.273,1.036),.092,timber)
            post((s*2.148,1.843,1.025),(s*2.48,2.211,1.025),.082,timber)


def shutter(lod):
    # Paired slatted shutters in their own mesh. Opening changes the
    # display surface in place and reuses the counter's lamp and layer.
    box((0,1.457,.623),(4.138,1.308,.084),SHADE,WOOD,0)
    for s in SIDES:
        u = s*1.039
        box((u,1.446,.684),(2.025,1.206,.043),SALT,HULL,0)
        if lod<2:
            for i in range(7):
                box((u,.95+i*.163,.71),(1.929,.143,.029),shade(SALT,.85+.1*(i%2)),HULL,0)
            for v in [-.95,.95]:
                box((u+v,1.461,.736),(.076,1.22,.053),RUSK,WOOD,0)
            for v in [-.372,.372]:
                box((u,1.452+v,.738),(1.982,.081,.06),TEAK,WOOD,0)
            post((u-.89*s,1.09,.747),(u+.89*s,1.807,.747),.065,RUSK)
            latch((s*.289,1.277,.759),.228)
    if lod<2:
        plate((0,1.474,.791),(.453,.309,.052),BRONZE,ALLOY,.071,.016,2)
        lifebuoy((0.,1.524,.846),.232,lod)
        cyl((0,.859,.698),(0,1.959,.698),.031,GOLD,ALLOY,6)
        for side in SIDES:
            box((side*.538,.846,.688),(1.02,.049,.106),GOLD,ALLOY,0)
