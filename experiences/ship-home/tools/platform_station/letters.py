# SPDX-License-Identifier: GPL-3.0-or-later
"""Departure tickets set in the mill's own two-piece mechanical alphabet."""
from mill import *
from hall.metalwork import ferry_icon

# Centre lines of the engraved strokes. Flat sides and eased corners keep
# B and D distinct even at the narrowest spacing. Positive Y points up.
TYPES = {
    "A":[[(-.111,-.169),(-.031,.157),(.031,.157),(.111,-.169)],
         [(-.084,-.052),(.084,-.052)]],
    "B":[[(-.094,-.18),(-.094,.18)],
         [(-.094,.15),(.040,.15),(.084,.122),(.087,.056),(.041,.005),
          (-.094,.005)],[(.041,.005),(.098,-.042),(.098,-.108),
          (.061,-.15),(-.094,-.15)]],
    "C":[[(.096,.075),(.096,.111),(.06,.151),(-.054,.151),(-.099,.104),
          (-.099,-.104),(-.054,-.151),(.06,-.151),(.096,-.111),(.096,-.075)]],
    "D":[[(-.094,-.151),(-.094,.151),(.021,.151),(.095,.078),
          (.095,-.078),(.021,-.151),(-.094,-.151)]],
    "E":[[(.103,.151),(-.091,.151),(-.091,-.151),(.103,-.151)],
         [(-.091,.006),(.065,.006)]],
    "F":[[(.103,.151),(-.09,.151),(-.09,-.18)],[(-.09,.017),(.062,.017)]]
}


def cabinet(edition):
    tone=TINT[edition]
    x,y,z=CARD
    # Real feet sit on the counter away from its lamps and card reader.
    # Diagonal brackets fit under the existing canopy. Leave its ferry
    # sign, reading lamp and four standards in place.
    for s in SIDES:
        u=x+.732*s
        table((u,.937,.139),(.143,.076,.442),BRONZE,ALLOY,.032,.011,2)
        panel((u,1.185,.123),(.081,.556,.127),GLAZE,COAT,.021)
        lug((u,1.046,.154),(u,1.517,.306),.052,.057)
        rivet((u,1.079,.211),.036)
        cyl((u,2.11,.234),(x+s*.237,2.997,.168),.034,GOLD,ALLOY,8)
        cyl((x+s*.237,2.818,.168),(x+s*.237,2.942,.168),.068,STEEL,ALLOY,8)
    panel((x,y+.038,.186),(1.737,.824,.244),GLAZE,COAT,.146,.024)
    panel((x,y+.038,.313),(1.677,.773,.069),GOLD,ALLOY,.122,.019)
    panel((x,y+.038,.345),(1.616,.72,.037),NAVY,ENAMEL,.107,.009)
    panel((x,y,.362),(1.554,.524,.017),INK,ENAMEL,.042,.005)
    for s in SIDES:
        for h in (-.266,.341):
            rivet((x+s*.774,y+h,.361),.017)
        # Fluted sliding covers sit under a short brass service cap.
        for j in range(4):
            panel((x+.794*s,1.686+.084*j,.365),(.044,.047,.017),tone,LIT,.012,.004)
        cyl((x-.696,y+.27*s,.383),(x+.696,y+.27*s,.383),.012,COPPER,ALLOY,8)
        panel((x+s*.49,2.237,.211),(.474,.136,.132),BRONZE,ALLOY,.047)
        for j in range(3):
            panel((x+s*(.354+j*.134),2.241,.282),(.099,.033,.031),tone,LIT,.008,.004)
    # A travelling pointer rides under the tickets. A miniature ferry on
    # the bearing identifies this as the same service as the desk icon.
    panel((x,1.504,.352),(1.399,.087,.084),NIGHT,ENAMEL,.034)
    cyl((x-.617,1.507,.394),(x+.617,1.507,.394),.014,GOLD,ALLOY,8)
    disc((x,2.28,.291),.226,GOLD,ALLOY,.213,28)
    disc((x,2.28,.309),.195,INK,ENAMEL,.057,24)
    race((x,2.28,.317),.182,.013,.016,tone,LIT,24)
    ferry_icon((x,2.28,.324),.312)


def tickets(stage,edition):
    # Permanent plate identities avoid any local font or layout dependency.
    # All spare tickets are collapsed into the body by the vertex stage.
    for slot,letter in enumerate("ABCDEF"):
        with stage.section(6+slot,CARD),place(CARD):
            for s in SIDES:
                box((0,s*.121,.021),(.396,.231,.037),
                    "324055" if s>0 else "172634",ENAMEL,.009)
                box((0,s*.213,.043),(.342,.007,.008),STEEL,ALLOY,0)
                cyl((s*.156,0,.047),(s*.193,0,.047),.018,GOLD,ALLOY,7)
            with place((0,0,.048)):
                for line in TYPES[letter]:
                    stroke(line,.057,BONE,LIT)
            # A fine recess separates the two painted halves.
            box((0,.0,.051),(.286,.009,.003),NIGHT,ENAMEL,0)
        hinge=add(CARD,(0,.345,.055))
        with stage.section(12+slot,hinge),place(hinge):
            box((0,-.029,0),(.211,.058,.014),COPPER,ALLOY,0)
            box((0,-.031,.01),(.147,.029,.009),TINT[edition],LIGHT,0)
    with stage.section(4),place((CARD[0],1.507,.442)):
        box(O,(.148,.099,.064),GOLD,ALLOY,.018)
        with place((0,.024,.039),roll(pi*.25)):
            box(O,(.079,.079,.015),CITRUS,LIGHT,.006)
