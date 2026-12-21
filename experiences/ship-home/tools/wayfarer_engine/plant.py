# SPDX-License-Identifier: GPL-3.0-or-later
"""Engine-room instruments and their live inserts.

Positive Z faces the operator on every assembly. Do not bake a needle angle,
breaker position, drive lamp colour, tank level or fault light into a housing.
"""
from math import cos, pi, sin, tau
from foundry import (
    ALLOY, CANVAS, CORD, ENAMEL, GLASS, LIT, O, X, Y, Z, box, cyl, hoop, place,
    roll, rounded, tube, turn, yaw,
)
from stock import (
    BAND, BRONZE, CABLE, DARK, INK, IRON, LIP, PAPER, RUBBER, SEAL, STEEL,
    TEAL, bezel, button, face, ferrule, grille, lamp, line, polygon, rim,
    screw,
)


def dial():
    """A moving-coil meter with a 126-degree engraved scale."""
    face((0,0,-.017),(.233,.172,.055),IRON,ALLOY,.034,.016,3)
    face((0,0,.013),(.211,.153,.032),SEAL,ENAMEL,.031,.013,3)
    face((0,.006,.031),(.184,.125,.012),"e9b466",LIT,.022,.005,2)
    bezel((0,.006,.032),.187,.129,.021,.006,BAND,ALLOY,3,5)
    with place((0,-.031,.038)):
        for i in range(17):
            t=1.11*(1.-2.*i/16.)
            with place(O,roll(t)):
                major=i%4==0
                box((0,.081,0),(.005 if major else .002,.016 if major else .009,.003),
                    CABLE if i>13 else IRON,ENAMEL,0)
        button(O,.018,.008,IRON,ALLOY,10)
    for s in (-1,1):screw((s*.099,-.065,.031),.007,LIP)


def needle():
    polygon([(-.005,0,0),(0,.084,0),(.005,0,0)],Z,"211c19")
    button(O,.009,.005,CABLE,ENAMEL,8)


def sign(at,w,h=.136,tint=DARK):
    with place(at):
        face((0,0,-.017),(w,h,.034),tint,ENAMEL,h*.28,.009,3)
        bezel(O,w-.009,h-.011,h*.26,.006,BAND,ALLOY,3,4)
        for s in (-1,1):screw((s*(w*.5-.027),0,.001),.011,LIP)


def drive():
    # The original radial retainers and balance cables are fitted by
    # fittings.gd. Their hard points remain at z = .35, x = +/- .768.
    face((0,1.095,-.014),(1.842,2.184,.659),INK,ENAMEL,.198,.06,5)
    face((0,1.067,.302),(1.824,2.105,.079),STEEL,ALLOY,.184,.028,4)
    face((0,1.064,.331),(1.739,2.044,.039),TEAL,ENAMEL,.153,.015,4)
    bezel((0,1.074,.351),1.686,1.959,.14,.011,BRONZE,ALLOY,4)
    sign((0,1.99,.372),1.046,.122)
    sign((0,2.144,.451),.674,.156)
    # Rotor turns in the annulus between the fixed backplate and cross.
    with place((0,1.17,.347)):
        button(O,.649,.112,INK,ENAMEL,48)
        button((0,0,.103),.603,.048,IRON,ALLOY,48)
        button((0,0,.144),.584,.048,SEAL,ENAMEL,48)
        rim((0,0,.11),.622,.019,BRONZE,ALLOY,48,6)
        rim((0,0,.13),.647,.014,STEEL,ALLOY,48,6)
        rim((0,0,.19),.537,.034,STEEL,ALLOY,48,7)
        rim((0,0,.21),.491,.021,DARK,ENAMEL,48,6)
        button((0,0,.192),.152,.143,DARK,ENAMEL,32)
        rim((0,0,.331),.145,.012,CABLE,ENAMEL,32)
        for i in range(16):
            a=(i+.5)*tau/16
            screw((.681*cos(a),.681*sin(a),.019),.014,BRONZE)
    for side in (-1,1):
        x=side*.768
        line([(x,.128,.293),(x,.28,.50),(x,1.766,.50),(x,1.891,.431),
              (x,1.94,.269)],.047,"8a654e",ALLOY,.046,12)
        ferrule((x,1.178,.50),Y,.051,.206,TEAL,12)
        for y in (.3,1.07,1.281,1.743):
            ferrule((x,y,.50),Y,.057,.022,STEEL,10)
        # Chevron stamps on the top corners of the drive case.
        for y in (1.732,1.793):
            tube([(side*.404,y,.371),(side*.458,y-.057,.371),
                  (side*.512,y,.371)],.009,LIP,ALLOY,5)
        for y in (.462,1.861):
            screw((side*.682,y,.352),.024,IRON)
        face((side*.324,.192,.425),(.596,.35,.274),DARK,ENAMEL,.069,.021)
        grille((side*.324,.194,.565),.529,.261,5)
    face((0,1.825,.353),(.707,.152,.026),SEAL,ENAMEL,.032,.011)
    sign((0,.405,.369),.94,.081,INK)
    sign((0,.519,.352),.467,.145,INK)


def active_drive():
    # Only the energised inserts. Machine.drive_lamp drives their colour.
    with place((0,1.17,.57)):
        for i in range(12):
            points=[]
            for j in range(7):
                a=(i+.107+.786*j/6)*tau/12
                points.append((.497*cos(a),.497*sin(a),0))
            tube(points,.009,PAPER,ENAMEL,5)


def blades():
    """Slim stainless wear strips rotate with the existing 13 swept vanes."""
    for j in range(13):
        for t in (.065,.803):
            points=[]
            for i in range(8):
                u=i/7
                r=.145+.287*u
                a=tau*j/13+u*u*.34+u*.14+t*(.444-.102*u)
                z=sin(t*pi)*.013+t*.024-.004
                points.append((r*cos(a),r*sin(a),z+.005))
            tube(points,.0036 if t<.4 else .0051,STEEL if t<.4 else IRON,ALLOY,5)


def switchboard():
    face((0,1.083,.047),(1.102,2.154,.44),DARK,ENAMEL,.101,.047)
    face((0,1.076,.229),(1.071,2.085,.099),IRON,ALLOY,.084,.024)
    face((0,1.185,.266),(1.033,1.776,.041),PAPER,ENAMEL,.069,.014)
    bezel((0,1.185,.285),1.003,1.744,.059,.007,BRONZE,ALLOY,4,5)
    sign((0,2.129,.454),.65,.16)
    sign((0,1.783,.313),.637,.102)
    # Capacity bars stay in the original take-up frame. Their real width
    # also drives the three analogue indicators directly above them.
    face((0,1.554,.30),(.887,.346,.028),DARK,ENAMEL,.037,.01)
    bezel((0,1.554,.314),.862,.328,.029,.008,IRON)
    for i in range(3):
        y=1.665-i*.104
        face((.124,y,.318),(.507,.065,.012),SEAL,ENAMEL,.018,.005,2)
        for t in range(5):
            box((-.1+.1175*t,y-.035,.324),(.006,.012,.003),BAND,ALLOY,.001)
    for i in range(6):
        x=(i%3-1)*.277
        y=1.12 if i<3 else .74
        face((x,y,.311),(.254,.353,.058),INK,ENAMEL,.046,.018)
        bezel((x,y,.34),.238,.335,.034,.006,IRON,ALLOY,3,4)
        face((x,y+.119,.344),(.159,.066,.025),SEAL,ENAMEL,.024,.01,2)
        face((x,y-.117,.346),(.193,.068,.018),DARK,ENAMEL,.017,.007,2)
        screw((x+.092,y-.134,.349),.009,BRONZE)
        # The pivots of the actual switching keys remain untouched.
        button((x,y,.342),.088,.013,SEAL,ENAMEL,16)
        cyl((x-.097,y,.39),(x+.097,y,.39),.017,BAND,ALLOY,10)
        for s in (-1,1):
            face((x+s*.087,y,.383),(.027,.124,.075),STEEL,ALLOY,.011,.006,2)
            screw((x+s*.087,y,.422),.012,BAND)
    for s in (-1,1):
        # Three return cables branch around each side of the powered slot.
        for i in range(3):
            ax=s*(.096+.073*i)
            bx=s*(.247+.067*i)
            button((ax,.447,.281),.034,.066,IRON,ALLOY,10)
            button((bx,.089,.268),.031,.062,IRON,ALLOY,10)
            line([(ax,.447,.312),(ax,.447,.399),(bx,.309,.431),
                  (bx,.089,.402),(bx,.089,.318)],.016,
                 CABLE if i==1 else STEEL if i==0 else RUBBER,CORD,.063,8)
            ferrule((ax,.447,.349),Z,.025,.039,BAND,10)
            ferrule((bx,.089,.331),Z,.024,.022,STEEL,10)
        # Two narrow stepped shields keep the reader's face accessible.
        face((s*.395,.284,.278),(.121,.315,.029),INK,ENAMEL,.034,.013,2)
        for j in range(4):
            box((s*.395,.207+j*.056,.297),(.087,.025,.021),STEEL,ALLOY,.003)
    sign((0,.205,.281),.452,.154,SEAL)
    # Feet for the dial housings, below the raised status window.
    for s in (-1,1):
        screw((s*.45,1.992,.29),.017,IRON)
        ferrule((s*.246,2.126,.158),Y,.046,.104,BRONZE)


def core_body():
    face((0,1.059,-.091),(1.304,2.113,.241),INK,ENAMEL,.144,.047)
    with place((0,0,.36)):
        turn(O,[(.012,.523),(.024,.569),(.056,.584),(.109,.584),
                (.114,.571),(.366,.561),(.399,.532),(.434,.502),
                (.454,.503),(.475,.441)],TEAL,ENAMEL,40,sc=(1.,.784))
        turn(O,[(1.672,.438),(1.687,.527),(1.736,.552),
                (1.782,.564),(1.959,.562),(2.016,.553),(2.071,.459),
                (2.084,.39)],TEAL,ENAMEL,40,sc=(1.,.936))
        for y,r,h in ((.064,.596,.043),(.393,.559,.041),(.442,.521,.023),
                      (1.719,.565,.046),(2.016,.552,.028)):
            turn(O,[(y-h*.5,r-.007),(y-h*.35,r),(y+h*.35,r),
                    (y+h*.5,r-.009)],STEEL,ALLOY,38,sc=(1.,.784 if y<.3 else .94))
        for i in range(12):
            with place(O,yaw((i-5.5)*.235)):
                for y,r in ((.405,.554),(1.758,.561),(1.963,.56)):
                    screw((0,y,r),.012,BRONZE)
        # Pressure glass wraps around both live bearings. Its cylinder
        # stays outside the rotating rails and inside the corner stanchions.
        turn(O,[(.459,.49),(.523,.494),(1.617,.494),(1.709,.489)],
             "39706e",GLASS,36,False)
        for s in (-1,1):
            for d in (-1,1):
                x=s*.508
                z=d*.17
                cyl((x,.408,z),(x,1.743,z),.033,STEEL,ALLOY,10)
                for y in (.441,.517,1.592,1.673):
                    ferrule((x,y,z),Y,.056,.073,BRONZE if y in (.441,1.673) else IRON,12)
                ferrule((x,.97,z),Y,.041,.029,BAND,10)
        for s in (-1,1):
            x=.264*s
            line([(x,1.991,0),(x,2.349,0),(x,2.349,.882),
                  (x,2.509,.882)],.058,TEAL if s<0 else STEEL,ALLOY,.097,12)
            for y in (2.073,2.156):
                ferrule((x,y,0),Y,.083,.052,BRONZE if y<2.1 else IRON,12)
            ferrule((x,2.349,.116),Z,.091,.161,IRON,12)
            for z in (.049,.186,.679):
                ferrule((x,2.349,z),Z,.072,.034,BRONZE,12)
            ferrule((x,2.446,.882),Y,.095,.088,IRON,12)
            ferrule((x,2.448,.882),Y,.117,.034,STEEL,12)
            with place(O,yaw(.857*s)):
                sign((0,.202,.582),.245,.168,INK)
        turn(O,[(.46,.086),(.561,.077),(.77,.082),(1.013,.078),
                (1.264,.079),(1.525,.08),(1.694,.084)],STEEL,ALLOY,18)
        for i in range(8):
            ferrule((0,.59+.14*i,0),Y,.101,.039,BRONZE,14)
        for y in (.493,1.074,1.645):
            ferrule((0,y,0),Y,.128,.038,BRONZE,16)
    # A narrow flat sill for the powered reader interrupts the circular toe.
    face((0,.106,.765),(.465,.195,.121),INK,ENAMEL,.054,.017)
    sign((0,.101,.828),.434,.146)
    sign((0,.315,.894),1.099,.149)
    for x in (-.439,.439):
        line([(x,.318,.593),(x,.318,.803),(x*.871,.318,.871)],
             .025,IRON,ALLOY,.06,8)
    sign((0,1.861,.897),.638,.180)
    for s in (-1,1):
        with place((s*.374,1.868,.774),yaw(.772*s)):
            face((0,0,-.021),(.259,.197,.048),TEAL,ENAMEL,.041,.021,3)
        for y in (.306,.351):
            screw((s*.508,y,.893),.009,BRONZE)


def helix(r,dy):
    return [(r*cos(i*tau/24),.521+dy+i*.14/24,r*sin(i*tau/24)) for i in range(193)]


def windings(shield):
    # The violet core is a continuous helix, the shield uses an expanding
    # stack. The hardware is kept distinct from the live emitter surfaces.
    with place((0,0,.36)):
        if not shield:
            tube(helix(.279,-.011),.009,STEEL,ALLOY,5)
            for s in (-1,1):
                cyl((.31,1.08+s*.555,0),(.31,1.08+s*.611,0),.03,STEEL,ALLOY,10)
        for i in range(8):
            y=.59+i*.14
            r=.211+.163*sin(pi*i/7) if shield else .147
            with place((0,y,0)):
                if shield:
                    hoop((0,.012,0),r-.013,.006,STEEL,ALLOY,26,5)
                    for j in range(3):
                        with place(O,yaw(tau*j/3+i*.18)):
                            cyl((0,0,.086),(0,0,r),.009,STEEL,ALLOY,6)
                else:
                    hoop(O,r,.023,DARK,ALLOY,20,6)


def active_core(shield):
    """The mesh is assigned the original live circuit material in Godot."""
    with place((0,0,.36)):
        if not shield:tube(helix(.31,0),.015,PAPER,ENAMEL,7)
        for i in range(8):
            y=.59+i*.14
            if shield:
                r=.211+.163*sin(pi*i/7)
                hoop((0,y,0),r,.019,PAPER,ENAMEL,28,6)
            if i<7:
                cyl((0,y+.039,0),(0,y+.098,0),.092,PAPER,ENAMEL,14)
        for s in (-1,1):
            with place(O,yaw(.857*s)):
                for k in (-1,0,1):
                    face((k*.051,.199,.582),(.021,.094,.022),PAPER,ENAMEL,.01,.009,1)


def collector():
    # The moving pickup follows the machine's actual spin and fault state.
    for s in (-1,1):
        x=.432*s
        for y in (-.51,-.21,.087,.311,.512):
            ferrule((x,y,0),Y,.047,.034,BAND if abs(y)>.48 else IRON,10)
        for t in (-1,1):
            cyl((x+t*.017,-.539,.035),(x+t*.017,.569,.035),.005,STEEL,ALLOY,6)
        for y in (-.572,.572):
            cyl((x,y,0),(x*.52,y,0),.026,IRON,ALLOY,8)


def receiver():
    """The split chamber remains open at the front to the moving sample tray."""
    with place((1.07,0,0)):
        face((0,.851,.042),(.746,1.71,.418),STEEL,ALLOY,.102,.045,4)
        face((0,.852,.192),(.728,1.68,.137),"efe0bb",ENAMEL,.092,.028,4)
        bezel((0,.859,.258),.683,1.61,.073,.008,BRONZE,ALLOY,4)
        sign((0,1.59,.277),.614,.126)
        face((0,1.081,.247),(.628,.782,.066),INK,ENAMEL,.108,.026,4)
        bezel((0,1.081,.273),.607,.763,.103,.014,STEEL)
        face((0,1.076,.272),(.536,.672,.034),SEAL,ENAMEL,.081,.014,4)
        for s in (-1,1):
            x=s*.308
            line([(x,.743,.249),(x,.743,.451),(x,1.422,.451),
                  (x,1.422,.25)],.024,STEEL,ALLOY,.055,10)
            ferrule((x,1.378,.451),Y,.031,.046,BRONZE,10)
            ferrule((x,.809,.451),Y,.031,.046,BRONZE,10)
            lamp((x*.792,1.098,.298),.016,.372,"83e8dc")
        # A collar guides the blade. The live arm itself remains separate.
        rounded((0,1.486,.398),(.582,.069,.325),IRON,ALLOY,.06,.014,3)
        ferrule((0,1.421,.414),Y,.097,.161,STEEL,18)
        ferrule((0,1.367,.414),Y,.128,.038,IRON,18)
        face((0,.574,.258),(.522,.214,.045),INK,ENAMEL,.042,.019)
        bezel((0,.573,.277),.483,.189,.038,.006,BRONZE)
        grille((-.113,.234,.255),.308,.201,4)
        for s in (-1,1):
            for y in (.451,.673,1.502):
                screw((s*.303,y,.268),.013,IRON)
        # A little inspection card clipped under the lower catch.
        with place((.158,.263,.276),roll(.132)):
            face(O,(.157,.227,.018),PAPER,CANVAS,.012,.006,2)
            face((0,.101,.014),(.074,.041,.022),STEEL,ALLOY,.009,.006,2)
            for j in range(4):
                y=.046-.034*j
                box((.014,y,.012),(.096,.004,.002),IRON,ENAMEL,0)
                face((-.054,y,.011),(.017,.017,.004),INK,ENAMEL,.002,.001,1)
                box((-.054,y,.014),(.013,.013,.002),PAPER,ENAMEL,0)
                if j<2:
                    tube([(-.061,y,.017),(-.056,y-.006,.017),
                          (-.044,y+.01,.017)],.002,TEAL,ENAMEL,4)
            with place((.068,.007,.022),roll(-.08)):
                cyl((0,-.076,0),(0,.071,0),.008,BAND,ENAMEL,7)
                cyl((0,.065,0),(0,.081,0),.008,CABLE,ENAMEL,7)
        # Small cut-off lever outside the moving guillotine.
        button((.321,.667,.282),.039,.039,IRON)
        line([(.321,.667,.315),(.346,.667,.329),
              (.358,.774,.336)],.01,STEEL,ALLOY,.012,6)
        ferrule((.358,.791,.337),Y,.018,.076,CABLE,10)


def fuel():
    # Receiver, tanks and the board have their original distinct anchors.
    receiver()
    face((0,1.004,-.014),(1.407,2.008,.409),INK,ENAMEL,.174,.065,5)
    face((0,1.005,.163),(1.395,1.984,.074),STEEL,ALLOY,.16,.024,5)
    face((0,1.002,.186),(1.34,1.936,.051),TEAL,ENAMEL,.147,.018,5)
    bezel((0,1,.211),1.291,1.887,.131,.011,BRONZE,ALLOY,5)
    sign((0,1.883,.332),1.081,.121)
    sign((0,2.141,.451),.638,.154)
    face((0,1,.273),(.201,1.223,.141),SEAL,ENAMEL,.046,.019,3)
    bezel((0,1,.344),.184,1.182,.037,.01,STEEL)
    sign((0,.282,.222),.464,.144)
    for i in range(11):
        box((.057,.5+i*.10,.349),(.036 if i%5==0 else .019,.011,.005),LIP,ALLOY,.002)
    for s in (-1,1):
        x=s*.35
        # Enamel tank, spun ends and two steel retaining bands. Clamp
        # studs and the hose back to the level gauge are separate fittings.
        with place((x,1,.235)):
            turn(O,[(-.679,.075),(-.636,.092),(-.602,.166),(-.566,.204),
                    (-.498,.218),(-.428,.219),(-.298,.219),(-.19,.219),(.0,.219),
                    (.237,.219),(.327,.219),(.422,.219),(.493,.218),
                    (.543,.211),(.586,.179),(.625,.118),(.668,.083)],
                 "f0d8b2",ENAMEL,28)
            for edge in (-1,1):
                ferrule((0,edge*.668,0),Y,.093,.112,IRON)
                ferrule((0,edge*.39,0),Y,.231,.082,IRON,24)
                hoop((0,edge*.458,0),.22,.005,LIP,ALLOY,26,5)
                hoop((0,edge*.567,0),.204,.005,BAND,ALLOY,26,4)
            button((0,.091,.20),.098,.023,DARK,ENAMEL,24)
            rim((0,.091,.219),.094,.006,BAND,ALLOY,22,5)
            drop=[(0,.154,.224)]
            for j in range(11):
                a=(.82+1.36*j/10)*pi
                drop.append((.043*cos(a),.074+.043*sin(a),.224))
            polygon(drop,Z,PAPER)
            for j in range(3):
                hoop((0,-.14+.041*j,0),.219,.008,
                     TEAL if j!=1 else BAND,ENAMEL,28,4)
        # Ceiling intake with a sweeping copper elbow, then return pipe.
        line([(x,1.71,.235),(x,2.347,.235),(x,2.347,.522)],
             .043,CABLE if s<0 else STEEL,ALLOY,.084,10)
        ferrule((x,2.349,.441),Z,.083,.171,IRON,12)
        for z in (.374,.496):
            ferrule((x,2.349,z),Z,.088,.026,BRONZE,12)
        line([(x,.312,.235),(x,.108,.235),(0,.108,.235)],
             .042,STEEL,ALLOY,.076,10)
        line([(x,.19,.243),(s*.601,.19,.243),(s*.601,1.748,.243),
              (x,1.748,.243)],.028,BRONZE,ALLOY,.103,10)
        for y in (.383,.922,1.576):
            ferrule((s*.601,y,.243),Y,.039,.072,STEEL,10)
        for y in (.195,2.048,2.144):
            ferrule((x,y,.235),Y,.061,.066,IRON,10)
        for y in (.259,1.855):
            screw((s*.592,y,.227),.014,STEEL)
        # Red stop-valve handles clear of the live faces and reader throat.
        button((x,.271,.359),.039,.055,STEEL,ALLOY,10)
        face((x+s*.071,.271,.407),(.149,.037,.034),CABLE,ENAMEL,.018,.01,3)
        screw((x,.271,.421),.018,LIP)
    face((0,.106,.245),(.237,.131,.101),DARK,ENAMEL,.024,.009)
    # The illuminated reaction beads travel along Chamber.PIPE. Glass and
    # clamps bracket the path without replacing those independent beads.
    tube([(1.07,1.70,.12),(1.07,1.78,.56),(.35,1.78,.56),(.35,1.78,.26)],
         .039,"39706e",GLASS,10)
    for x in (.35,1.07):
        ferrule((x,1.78,.519),Z,.048,.051,IRON,10)
        ferrule((x,1.78,.361),Z,.049,.041,BRONZE,10)
        ferrule((x+(.054 if x<.6 else -.054),1.78,.56),X,.047,.053,BRONZE,10)


def tray():
    """Moves with the existing drawer, leaving the loading pan clear."""
    for s in (-1,1):
        face((s*.252,.008,.201),(.106,.072,.045),IRON,ALLOY,.016,.009,2)
        screw((s*.252,.008,.226),.014,STEEL)
        box((s*.294,.032,-.013),(.028,.028,.318),BRONZE,ALLOY,.006)
    line([(-.151,.009,.183),(-.151,.009,.249),(.151,.009,.249),
          (.151,.009,.183)],.011,BRONZE,ALLOY,.022,7)
    hoop((0,.065,.01),.181,.007,STEEL,ALLOY,24,5)
