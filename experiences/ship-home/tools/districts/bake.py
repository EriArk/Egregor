# SPDX-License-Identifier: GPL-3.0-or-later
"""Atlas wind workshops and trestle streets, in the Pier 03 material atlas."""
import json
from math import pi, sin, cos, tau
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "village"))
import kit as k
from kit import (ALLOY, CANVAS, CORE, DARK, DISTANT, ENAMEL, GOLD, HEMP, INK, IVORY,
                 LIGHT, MIDDLE, MID_ONLY, NEAR, O, OAK, SIDES, SKYLINE, WOOD,
                 beam, choose, cyl, hoop, level, pitch, place, plank, roll, tube,
                 turn, yaw)
from roofs import cottage_roof
from buildings import timber
from trades import CRAFTS, outfit
from shelter import shelter, folio

PAINT = {"terrace": ("f1ca90", "237668", "b64e31"),
         "estuary": ("7cb7a8", "184e5e", "ae452b"),
         "basin": ("e3d9ac", "325770", "37878a")}


def shop(style):
    """Jointed windmill facade. The side workshop, workbench and bearings
    are fixed. Fit local tools as a separate module behind the shaft."""
    w, d, h = 3.44, 2.4, 1.88
    wall, trim, tile = PAINT[style]
    z = d * .5
    k.sill(w, d)
    timber(w, d, h, style, trim, wall, False)
    k.door(w, z, trim, True)
    cottage_roof(w, d, h, style, trim, tile, False)
    for side in SIDES:
        with place((w * .5 * side, 0, 0), yaw(side*pi*.5)):
            k.shutter_window((0, 1., .036), .93, .59, trim, planter=side < 0)
        with place((w * .24 * side, 0, -z), yaw(pi)):
            k.shutter_window((0, .98, .05), .78, .71, trim, shutters=False)
    with level(CORE):
        # Oak frame, cast iron counter and sliding shop shutters.
        plank((.738, 1.047, z+.091), (1.49, .916, .169), trim, ENAMEL)
        plank((.738, 1.058, z+.181), (1.352, .758, .048), "302e35", WOOD)
        plank((.738, .629, z+.28), (1.579, .107, .58), DARK, WOOD)
        plank((.738, .627, z+.559), (1.622, .055, .031), GOLD, ALLOY)
        for s in SIDES:
            x = .738 + s*.662
            beam((x,.24,z+.081), (x,.577,z+.441), .08, .107, OAK)
            plank((x,1.14,z+.21), (.073,1.06,.102), OAK)
        # A single vertical drive feeds the counter from above the eaves.
        for s in SIDES:
            beam((s*.27,1.885,z+.07), (s*.074,3.242,z+.173), .12, .121, DARK)
        cyl((0,3.231,z-.12), (0,3.231,z+.398), .108, trim, ENAMEL, 10)
    with level(MIDDLE):
        for s in SIDES:
            beam((s*.784,1.84,z+.044), (s*.055,2.953,z+.169), .071,.06,OAK)
            beam((s*.122,3.194,z+.049), (s*.358,2.184,-.49), .08,.077,INK,ALLOY)
            for y in (.368,.541):
                plank((.738+s*.66,y,z+.132),(.126,.046,.136),GOLD,ALLOY)
        for y in (2.53, 2.76, 2.99):
            plank((0,y,z+.214),(.426-.315*(y-2.5),.061,.053),GOLD,ALLOY)
        for i in range(7):
            with place((.738+(i-3)*.234,1.475,z+.325), pitch(.178)):
                plank(O,(.233,.032,.576),trim if i%2 else IVORY,CANVAS)
        k.orchard.sign(0,1.723,z+.243,2.63,.129)
        k.orchard.lantern((-1.324,1.115,z+.217))
    with level(NEAR):
        for i in range(11):
            cyl((.136+.12*i,.641,z+.577),(.136+.12*i,.641,z+.589),.009,DARK,ALLOY,6)
        for s in SIDES:
            x = s*1.05
            plank((x,1.713,z+.127),(.087,.224,.165),OAK)
            k.diamond((s*1.141,1.723,z+.335),.09,GOLD)
    with level(SKYLINE):
        plank((0,1.723,z+.244),(2.63,.301,.132),INK,ENAMEL,0)


def pinwheel():
    # Five raked gaff sails. Fabric and rope have distinct levels of detail.
    with level(CORE):
        for j in range(5):
            with place(B=roll(tau*j/5.)):
                cyl((0,.081,0),(0,.968,0),.024,OAK,WOOD,6)
                with place((0,0,0),yaw(.289)):
                    k.quad((.016,.258,0),(.016,.896,0),(.249,.801,0),(.087,.33,0),
                           k.Z,IVORY,CANVAS)
                    k.quad((.016,.897,0),(.021,.97,0),(.27,.857,0),(.249,.802,0),
                           k.Z,"dc6236",CANVAS)
        with place(B=pitch(pi*.5)):
            turn(O,[(-.071,.157),(.025,.159),(.068,.119),(.126,.07),(.129,.03)],GOLD,ALLOY,12)
    with level(MIDDLE):
        for j in range(5):
            with place(B=roll(tau*j/5.)):
                with place(B=yaw(.289)):
                    tube([(.012,.96,0),(.27,.857,0),(.087,.33,0),(.014,.262,0)],.009,HEMP,WOOD,5)
                    cyl((0,.895,0),(.249,.802,0),.012,HEMP,WOOD,5)
        with place(B=pitch(pi*.5)):
            hoop((0,.076,0),.092,.023,INK,ENAMEL,12,5)
            cyl((0,.105,0),(0,.144,0),.059,"ffcf73",LIGHT,10)


def span():
    # Width 1.68, length 2.4. Top at y=0, sheared onto the grade at runtime.
    with level(CORE):
        plank((0,-.1,0),(1.678,.12,2.399),"593629",WOOD,0)
        for s in SIDES:
            plank((s*.809,-.049,0),(.062,.098,2.399),INK,ENAMEL,0)
    with level(MIDDLE):
        for j in range(12):
            plank((0,-.023,(j-5.5)*.2),(1.559,.046,.196),
                  choose(["b57b49","b8744a","c28952","a96643","b9774a"]),WOOD,0)
        for s in SIDES:
            plank((s*.802,.002,0),(.016,.006,2.399),GOLD,ALLOY,0)
    with level(NEAR):
        for j in range(12):
            for s in SIDES:
                plank((s*.664,.002,(j-5.5)*.2),(.027,.005,.021),"593629",ALLOY,0)
    with level(SKYLINE):
        plank((0,-.021,0),(1.566,.042,2.399),"b97649",WOOD,0)


def timber_post():
    with level(CORE):
        plank(O,(1.,1.,1.),"693e2f",WOOD,0)
    with level(MIDDLE):
        for s in SIDES:
            plank((0,s*.425,0),(1.093,.041,1.093),"b6743b",ALLOY,0)


def handrail():
    with level(CORE):
        plank(O,(1.,1.,1.),"824229",WOOD,0)
    with level(MIDDLE):
        plank((.0,.0,.501),(.33,.998,.098),GOLD,ALLOY,0)


def festoon():
    # Each socket lands at the same height, over a clear pedestrian passage.
    with level(CORE):
        for s in SIDES:
            x = 1.118*s
            turn((x,0,0),[(-.186,.077),(.126,.077),(.172,.045),(3.016,.053),
                          (3.03,.093),(3.113,.09),(3.18,.027)],INK,ENAMEL,7)
        def hanger(t):
            return (1.118*t, 2.679+.352*t*t, 0)
        tube([hanger(j/12.) for j in range(-12,13)],.013,HEMP,WOOD,5)
        for i in range(-3,4):
            with place(hanger(.254*i)):
                turn(O,[(-.264,.047),(-.223,.074),(-.118,.078),(-.087,.051)],
                     "ffcf78" if i%2 else "9ce4d6",LIGHT,8)
                cyl(O,(0,-.107,0),.012,DARK,WOOD,5)
    with level(MIDDLE):
        for s in SIDES:
            x = 1.118*s
            for y in (.263,1.99,2.86,3.043):
                cyl((x,y,0),(x,y+.048,0),.067,GOLD,ALLOY,8)
            beam((x,2.243,0),(x*.548,2.759,0),.046,.048,OAK)
        for i in range(-3,4):
            with place(hanger(.254*i)):
                turn(O,[(-.119,.105),(-.088,.092),(-.031,.019)],INK,ENAMEL,8)
                cyl((0,-.277,0),(0,-.234,0),.062,GOLD,ALLOY,8)
                cyl((0,-.334,0),(0,-.27,0),.026,"ce5035",CANVAS,5)


def waymark():
    # The same five sails as on the local mill, in ceramic and brass.
    # The first rail and the office carry the two faces of this seal.
    with level(CORE):
        cyl((0,-.414,0),(0,-.228,0),.068,INK,ENAMEL,8)
        cyl((0,-.4,0),(0,-.371,0),.087,GOLD,ALLOY,9)
        cyl((0,0,-.044),(0,0,.044),.317,"316066",ENAMEL,20)
        for side in SIDES:
            for j in range(3):
                y = .042-j*.069
                plank((.344*side,y,0),(.245-j*.072,.045,.04),GOLD,ALLOY,0)
            with place(B=yaw(pi if side<0 else 0.)):
                for i in range(5):
                    with place(B=roll(tau*i/5.+.36)):
                        k.quad((-.008,.055,.047),(-.032,.242,.047),
                               (.137,.167,.047),(.038,.041,.047),k.Z,
                               "ffe7ae" if i else "ec8436",LIGHT)
                cyl((0,0,.046),(0,0,.068),.062,GOLD,ALLOY,9)
    with level(MIDDLE):
        with place(B=pitch(pi*.5)):
            hoop(O,.297,.034,"cf813a",ALLOY,24,6)
            for side in SIDES:
                hoop((0,side*.047,0),.262,.014,"f4c16b",ALLOY,24,5)
        for side in SIDES:
            beam((0,-.41,0),(.133*side,-.278,0),.029,.038,GOLD,ALLOY,0)
            cyl((0,0,.065*side),(0,0,.08*side),.037,"f4c571",LIGHT,8)


def build(out):
    info = {}
    def piece(name, fn, *args, size=None):
        k.begin("atlas_"+name)
        fn(*args)
        k.f.save(out/(name+".bin"), k.GROUPS)
        info[name] = size or []
    for style in PAINT:
        piece("mill_"+style,shop,style,size=[3.44,2.4])
        piece("shelter_"+style,shelter,PAINT[style][-1])
    for craft in CRAFTS:
        piece("bench_"+craft,outfit,craft)
    for op in (pinwheel, span, timber_post, handrail, festoon, folio, waymark):
        piece(op.__name__,op)
    (out/"modules.json").write_text(json.dumps(info),encoding="utf-8")


if __name__=="__main__":
    build(Path(sys.argv[1]))
