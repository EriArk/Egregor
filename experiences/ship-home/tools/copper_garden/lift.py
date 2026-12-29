# SPDX-License-Identifier: GPL-3.0-or-later
"""The bypass draws from a raised bladder. Its clutched pump is independent
of the gravity feed from the main water gate high above the terraced beds."""
from register import hood
from atelier import *


def tank():
    with place((1.156,.867,.473)):
        # Segmented pressure bottle. The banded crown drains into the
        # impeller through the bronze crook above the wheel.
        turn(O,[(0,.405),(.181,.544),(.605,.612),(1.278,.61),(1.671,.526),
                (1.961,.301),(2.08,.215)],BONE,CANVAS,14)
        for s in SIDES:
            for i in range(3):
                a=(i+.56)*.544
                path=[(s*sin(a)*(r+.014),h,cos(a)*(r+.014))
                      for h,r in [(.125,.516),(.58,.611),(1.278,.61),(1.66,.532),(1.95,.311)]]
                tube(path,.046,PIPE,ALLOY,5)
        for y,r in [(.257,.589),(1.519,.588),(1.886,.39)]:
            stripe((0,y,0),r,.1,PIPE,ALLOY,14)
            stripe((0,y-.012,0),r+.004,.017,GOLD,ALLOY,14)
        cyl((0,1.966,0),(0,2.211,0),.241,PATINA,ALLOY,10)
        stripe((0,2.175,0),.257,.09,GOLD,ALLOY,10)
        plate((0,.937,.624),(.355,1.297,.117),INK,ENAMEL,.157,.021,3)
        for i in range(6):
            plate((0,.499+i*.171,.698),(.203,.094,.051),MINT,BYPASS,.043,.013,1)
        for s in SIDES:
            rod((s*.417,-.024,.396),(s*.417,.38,.351),.126,BRONZE)
    pipe([(1.156,3.056,.473),(1.156,3.202,.473),(.971,3.29,.473),(.541,3.29,.473),
          (-.413,3.29,.473),(-.57,3.109,.473),(-.57,2.517,.473),(-.57,2.164,.473)],
         .107,PIPE,9,(3,6))
    # The live delivery line crosses in front of the pressure feed.
    # Local -X faces upstream. Mate with the elbow in aqueduct.bypass.
    pipe([(1.479,1.024,.671),(1.716,1.024,.671),(1.843,1.204,.671),
          (1.843,2.949,.671),(1.786,3.153,.767),(1.656,3.318,.851),
          (.893,3.318,.851),(-1.466,3.318,.851),(-2.627,3.318,.851),
          (-2.811,3.491,.671),(-2.811,3.714,.671)],.091,PIPE,7,(1,3,6,7,10))


def casing():
    with place(PUMP):
        disc((0,0,-.198),.571,PATINA,COAT,.715,16)
        disc((0,0,-.157),.473,CEDAR,ALLOY,.069,16)
        rim_z((0,0,-.15),.459,.044,.031,MINT,BYPASS)
        disc((0,0,.0),.124,BRONZE,ALLOY,.285,10)
        for s in SIDES:
            rod((s*.412,-.108,-.418),(s*.749,-.786,-.35),.161,PIPE)
        timber((0,-.755,-.296),(1.7,.147,.45),INK,ENAMEL,.034)
    # Pressure dial is mechanically isolated from the sample compass.
    with place((-.57,2.817,.68)):
        disc(O,.379,TILE,ENAMEL,.282,16)
        rim_z(O,.353,.056,.042)
        disc((0,0,.017),.304,BONE,CANVAS,.038,14)
        for i in range(-3,4):
            with place(O,roll(.539*i)):
                timber((0,.246,.033),(.031,.084,.026),CINNABAR if abs(i)==3 else INK,ENAMEL)
        stud((0,0,.094),.065,PIPE)
    # The socket accepts a red lever, easy to identify by touch.
    disc((-1.53,1.324,.562),.251,BRONZE,ALLOY,.583,10)
    disc((-1.53,1.324,.625),.163,GOLD,ALLOY,.249,9)
    rod((-1.53,1.242,.372),(-1.53,2.31,.372),.154,PATINA)
    for y in [1.625,2.198]:
        timber((-1.53,y,.403),(.456,.104,.232),GOLD,ALLOY)
    pipe([(-1.531,1.092,.322),(-1.531,.935,.322),(-1.293,.817,.322),(.202,.817,.322),
          (.417,.945,.322),(.417,1.185,.322),(.81,1.185,.322)],.112,PIPE,6,(2,4))


def rotor():
    # Grooved rim and a set of swept blades inside, centred at PUMP.
    rim_z(O,.674,.119,.104,CINNABAR,ENAMEL,24)
    rim_z((0,0,.043),.687,.047,.04,GOLD,ALLOY,24)
    for i in range(9):
        with place(O,roll(i*tau/9)):
            rod((0,.096,0),(.135,.631,0),.064,GOLD)
            plane([(-.012,.193,-.04),(-.088,.482,-.073),(.091,.564,.003),(.069,.222,.007)],
                  Z,PIPE if i%2 else TILE,ENAMEL)
            stud((0,.669,.081),.041)
    disc((0,0,.109),.185,PIPE,ALLOY,.223,12)
    stud((0,0,.147),.113,CREAM,BYPASS)
    disc((0,.514,.234),.079,CEDAR,WOOD,.238,8)


def handle():
    rod((0,0,.066),(0,.587,.066),.078,PIPE)
    cyl((0,.544,-.042),(0,.544,.324),.092,CINNABAR,ENAMEL,9)
    disc((0,.544,.343),.077,SULPHUR,BYPASS,.036,8)
    stud((0,0,.148),.092,INK)


def pressure():
    rod((0,-.071,.056),(.0,.238,.056),.033,CINNABAR,ENAMEL)


def parts():
    for i in range(2):
        x=2.63 if i else -2.63
        for j in range(3):
            a=x+(j-1)*.309
            jar=TILE if i else CINNABAR
            turn((a,.951,.464),[(0,.133),(.253,.142),(.306,.081),(.431,.079)],jar,POT,6)
            stripe((a,1.235,.464),.147,.066,CREAM,CANVAS,7)
            cyl((a,1.378,.464),(a,1.463,.464),.093,OAK,WOOD,6)
        # The idle spares stay stationary on the rack.
        for j in range(2):
            with place((x+(j-.5)*.46,2.008,.337)):
                rim_z(O,.182,.068,.119,PIPE,ALLOY,9)
                for s in SIDES:
                    rod((-.132,s*.132,0),(.132,-s*.132,0),.035,GOLD)
                cyl((0,0,-.311),(0,0,.096),.06,STEEL,ALLOY,7)
        for j in range(3 if i else 0):
            u=x+(j-1)*.299
            timber((u,2.606,.437),(.269,.29,.475),OAK,WOOD)
            timber((u,2.606,.437),(.053,.298,.498),GOLD,ALLOY)


def build():
    hood(False)
    tank()
    casing()
    parts()
