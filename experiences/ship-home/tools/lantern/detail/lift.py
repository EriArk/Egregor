# SPDX-License-Identifier: GPL-3.0-or-later
"""The Lantern funicular. Local cabin +Z is the passenger entrance."""
from foundry import (
    ALLOY, ENAMEL, FLOOR, GLASS, LIGHT, LIT, O, WOOD, beam, box, cyl,
    hoop, part, pi, pitch, place, rounded, yaw,
)

GOLD = "da9c55"
BRONZE = "93502c"
TEAL = "145055"
DARK = "192e38"
IVORY = "fce6bf"
WARM = "ffd085"
MINT = "8ffce1"
MARINE = "0a2029"
WOODEN = "a65a32"
LEVEL = 3.348


def facing(x, y, z, w, h, d, colour, mat=ENAMEL, corner=.05, edge=.007):
    with place((x,y,z), pitch(pi*.5)):
        rounded(O, (w,d,h), colour, mat, corner, edge, 4)


def coin(x,y,z,r,mat=LIGHT):
    with place((x,y,z), pitch(pi*.5)):
        cyl((0,-.008,0), (0,.003,0), r, DARK, ENAMEL, 28)
        hoop((0,.005,0), r, r*.096, GOLD, ALLOY, 24, 6)
        hoop((0,.006,0), r*.796, r*.025, WARM, mat, 20, 5)


def indicator(x,y,z,direction):
    coin(x,y,z,.058)
    for s in (-1,1):
        beam((x+s*.024,y-.009*direction,z+.009),(x,y+.012*direction,z+.009),
             .009,.005,MINT,LIT,.001)


def landing(direction):
    # Cast enamel surround and brass tell-tale. The moving gates sit behind
    # the jamb so the broad stile disappears into it when the gate opens.
    for side in (-1,1):
        x = side*.747
        facing(x,.968,.81,.255,1.965,.202,DARK,ENAMEL,.075,.02)
        facing(x,.974,.906,.195,1.85,.062,TEAL,ENAMEL,.068,.018)
        for dx in (-.079,.079):
            box((x+dx,.98,.943),(.011,1.642,.012),GOLD,ALLOY,.004)
        for h in (.087,1.829):
            facing(x,h,.923,.213,.145,.075,BRONZE,ALLOY,.027,.012)
            facing(x,h,.965,.168,.029,.014,GOLD,ALLOY,.008,.005)
        box((x-side*.129,1.003,.90),(.021,1.727,.034),GOLD,ALLOY,.008)
        for h in (.312,1.587):
            facing(x,h,.946,.086,.224,.033,DARK,ALLOY,.04)
            facing(x,h,.965,.055,.171,.013,WARM,LIGHT,.027,.004)
            for dy in (-.048,.048):
                box((x,h+dy,.974),(.069,.008,.007),BRONZE,ALLOY,.002)
        if side==1:
            facing(x,.939,.935,.17,.274,.04,BRONZE,ALLOY,.056)
            facing(x,.939,.958,.141,.247,.022,DARK,ENAMEL,.052)
            indicator(x,.921,.979,direction)
            box((x,1.009,.977),(.049,.008,.007),MINT,LIT,.002)
        else:
            for j in range(4):
                facing(x,.866+.044*j,.939,.107,.013,.015,BRONZE,ALLOY,.006,.003)
    facing(0,2.012,.785,1.76,.308,.255,DARK,ENAMEL,.114,.022)
    facing(0,2.018,.927,1.712,.253,.067,GOLD,ALLOY,.107,.013)
    facing(0,2.018,.959,1.673,.225,.053,TEAL,ENAMEL,.10,.01)
    facing(0,2.018,.988,1.261,.166,.023,MARINE,ENAMEL,.08,.006)
    for s in (-1,1):
        indicator(s*.694,2.018,.992,direction)
    box((0,1.877,.808),(1.252,.02,.039),WARM,LIGHT,.006)
    for z in (.738,.843,.944):
        box((0,.012,z),(1.236,.025,.079),GOLD if z==.843 else DARK,ALLOY,.004)
    for i in range(25):
        box(((i-12)*.047,.027,.843),(.015,.004,.058),BRONZE,ALLOY,.001)


def frame():
    with place((-2.91,0,16.12)):
        # The only opening in the layered pressure casing is the door.
        for s in (-1,1):
            with place((s*.80,0,0),yaw(-s*pi*.5)):
                box((0,2.762,0),(1.67,5.524,.091),TEAL,ENAMEL,.026)
                for z in (-.536,0,.536):
                    box((z,2.778,-.057),(.022,5.528,.029),GOLD,ALLOY,.006)
                    for h in (.156,1.950,LEVEL+.14,LEVEL+1.949):
                        box((z,h,-.072),(.051,.031,.026),BRONZE,ALLOY,.004)
                for h in (.056,1.887,2.073,LEVEL+.052,LEVEL+1.921,LEVEL+2.054):
                    box((0,h,-.071),(1.605,.068,.047),GOLD,ALLOY,.011)
                for h in [.19+i*.24 for i in range(22)]:
                    box((0,h,.047),(.085,.041,.012),MINT,LIT,.004)
                for h in (.964,LEVEL+.964):
                    for z in (-.253,.253):
                        facing(z,h,-.05,.394,1.478,.062,DARK,ALLOY,.167)
                        facing(z,h,-.088,.351,1.411,.039,"206363",ENAMEL,.149)
        box((0,2.764,-.818),(1.632,5.528,.113),TEAL,ENAMEL,.025)
        for y in (.078,1.89,2.045,LEVEL+.08,LEVEL+1.91,LEVEL+2.037):
            box((0,y,-.882),(1.653,.045,.029),GOLD,ALLOY,.007)
        for x in (-.605,.605):
            cyl((x,.083,-.898),(x,LEVEL+1.992,-.898),.025,BRONZE,ALLOY,8)
        for h in (0,LEVEL):
            for i in range(5):
                w=.623-.035*abs(2-i)
                facing(0,h+.845+.054*i,-.871,w,.026,.034,MARINE,ALLOY,.01)
            with place((0,h,0)):
                landing(1 if h==0 else -1)
        box((0,2.708,.797),(1.656,1.299,.086),DARK,ALLOY,.019)
        box((0,2.284,.874),(1.609,.37,.034),TEAL,ENAMEL,.014)
        for i in range(12):
            facing((i-5.5)*.114,2.30,.892,.053,.141,.023,MARINE,ALLOY,.02)
        box((0,5.507,.0),(1.684,.05,1.674),DARK,ENAMEL,.018)


def shutter():
    # One half, origin on the left jamb. The other half is mirrored by
    # reversing X around the centreline. The six strips fold into a pocket.
    facing(.318,.945,.826,.632,1.904,.06,TEAL,ENAMEL,.042)
    facing(.318,1.145,.862,.481,1.142,.031,BRONZE,ALLOY,.213)
    facing(.318,1.145,.878,.455,1.113,.019,IVORY,ENAMEL,.212)
    facing(.318,1.145,.887,.427,1.080,.015,DARK,ENAMEL,.19,.005)
    facing(.318,1.145,.896,.394,1.047,.009,"216062",ENAMEL,.183,.004)
    for i in range(5):
        x=(i-2)*.053
        h=.528-abs(i-2)*.011
        box((.318+x,1.145,.905),(.015,h,.012),BRONZE,ALLOY,.003)
    coin(.318,1.145,.916,.119)
    for side in (-1,1):
        for end in (-1,1):
            beam((.318+.071*side,1.145,.925),(.318+.014*side,1.145+.023*end,.925),.007,.01,WARM,LIGHT,.001)
            beam((.318,1.145+.086*end,.925),(.318+.014*side,1.145+.023*end,.925),.007,.01,WARM,LIGHT,.001)
    for i in range(4):
        facing(.318,.212+.055*i,.862,.35,.031,.025,MARINE,ALLOY,.011)
        box((.318,.224+.055*i,.88),(.316,.009,.015),GOLD,ALLOY,.002)
    for x in (.031,.604):
        box((x,.966,.871),(.021,1.748,.038),GOLD,ALLOY,.006)
    facing(.632,.942,.896,.018,1.867,.026,BRONZE,ALLOY,.005,.002)


def car():
    rounded((0,-.029,0),(1.492,.086,1.503),BRONZE,ALLOY,.083,.014,4)
    rounded((0,.014,0),(1.41,.007,1.45),"30424b",FLOOR,.076,.003,4)
    for radius in (.484,.543):
        hoop((0,.018,0),radius,.006,GOLD,ALLOY,40,6)
    for s in (-1,1):
        with place((.733*s,0,0),yaw(-s*pi*.5)):
            box((0,.314,0),(1.47,.616,.035),WOODEN,WOOD,.012)
            for h in (.085,.558):
                box((0,h,.021),(1.462,.032,.035),GOLD,ALLOY,.008)
            box((0,1.225,.005),(1.468,1.21,.024),"3e705d",GLASS,.003)
            cyl((-.627,.685,.075),(.627,.685,.075),.023,GOLD,ALLOY,10)
            for z in (-.631,.631):
                cyl((z,.685,.003),(z,.685,.075),.014,BRONZE,ALLOY,8)
                box((z,1.068,0),(.032,1.929,.064),TEAL,ENAMEL,.008)
    box((0,.986,-.713),(1.477,1.934,.046),TEAL,ENAMEL,.016)
    facing(0,1.142,-.671,1.264,1.282,.041,BRONZE,ALLOY,.124)
    facing(0,1.142,-.649,1.211,1.23,.019,WOODEN,WOOD,.113,.007)
    for i in range(9):
        box(((i-4)*.126,1.146,-.637),(.01,1.049,.012),BRONZE,ALLOY,.003)
    coin(0,1.25,-.61,.25)
    for s in (-1,1):
        for end in (-1,1):
            beam((.175*s,1.25,-.60),(.037*s,1.25+.045*end,-.60),.014,.018,GOLD,ALLOY,.003)
            beam((0,1.25+.198*end,-.60),(.037*s,1.25+.045*end,-.60),.014,.018,GOLD,ALLOY,.003)
    cyl((-.637,.687,-.559),(.637,.687,-.559),.024,GOLD,ALLOY,10)
    for x in (-.582,.582):
        cyl((x,.687,-.69),(x,.687,-.559),.023,BRONZE,ALLOY,8)
    rounded((0,1.985,0),(1.477,.115,1.511),IVORY,ENAMEL,.109,.017,4)
    for rad in (.512,.402):
        hoop((0,1.925,0),rad,.018,BRONZE,ALLOY,36,7)
    cyl((0,1.921,0),(0,1.936,0),.385,WARM,LIGHT,32)


def build(out):
    for key,make in (("lift",frame),("_shutter",shutter),("_car",car)):
        with part(out,"detail/"+key):
            make()
