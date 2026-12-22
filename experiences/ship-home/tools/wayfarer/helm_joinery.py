# SPDX-License-Identifier: GPL-3.0-or-later
"""Seat wells, sill, chart pockets and the built-in back of the bridge."""
from joinery import *
from inlay import Belt, link, line, fillet

RUBBER, STEEL = '1b2021', '617583'


def bridge_deck():
    # The captain's sliding mount sits 100 mm above the deck; its receiver
    # is fixed, so even at full stroke there is no light below the pedestal.
    with place((0,0,-4.12)):
        rounded((0,.028,.255),(.99,.057,1.292),INK,ENAMEL,.265,.02,7)
        rounded((0,.071,.282),(.92,.073,1.152),PETROL,ENAMEL,.219,.021,7)
        cord((0,.068,.282),.92,1.153,.22,.007,EDGE)
        for s in (-1,1):
            for z in (-.13,.71):
                with place((s*.38,.104,z),pitch(-pi/2)):stud(0,0,0,.017,EDGE)
        # Central tread and the two footwells are free of the pilot's hands.
        rounded((0,.046,-.352),(.903,.094,.576),DEEP,ENAMEL,.124,.019)
        for s in [-1,1]:
            x=s*.151
            rounded((x,.098,-.261),(.252,.038,.426),RUBBER,PLAIN,.072,.011)
            for i in range(6):
                rounded((x,.119,-.413+i*.052),(.173,.008,.021),NICKEL,ALLOY,.01,.003,2)
            face((s*.265,.152,.051),(.196,.235,.184),TEAL,ENAMEL,.04,.027)
            with place((s*.131,.124,-.205),pitch(.53)):
                face(O,(.122,.113,.076),INK,ENAMEL,.035)
            for dx in [-.041,.041]:
                beam((x+dx,.103,-.133),(x+dx,.198,-.031),.022,.021,NICKEL,ALLOY)
    # Slim covers follow the two actual crew seat pivots up through the floor.
    for s in (-1,1):
        with place((s*1.31,0,-2.96),yaw(s*.23)):
            rounded((0,.012,.328),(.922,.026,1.111),SEAL,PLAIN,.151,.009)
            rounded((0,.021,.328),(.897,.025,1.084),WOODGRAIN,WOOD,.136,.007)
            cord((0,.031,.328),.868,1.058,.127,.005,EDGE)
            for j in range(-2,3):
                rounded((j*.157,.032,.326),(.154,.006,.874),BURL,WOOD,.023,.003)
            for v in [-1,1]:
                x=v*.249
                rounded((x,.032,.337),(.098,.009,.836),INK,PLAIN,.048,.004)
                cord((x,.037,.337),.099,.84,.048,.0035,NICKEL)
                rounded((x,.039,.333),(.046,.008,.721),DEEP,ENAMEL,.022,.003)
                for z in [.008,.648]:
                    rounded((x,.043,z),(.022,.006,.054),WARM,LIT,.01,.002)
                    with place((v*.39,.032,z),pitch(-pi/2)):stud(0,0,0,.011,EDGE)


def sill():
    # A continuous inner wall under the curved dashboard, with a recessed
    # leg space and a coffer for the retractable screens out of the sightline.
    points=[(x,0,-4.993+.120*x*x) for x in (2.547-i*5.094/64 for i in range(65))]
    wall=Belt(points)
    wall.lining(.0,PETROL,.009,.761)
    wall.toe()
    wall.rubrail(.397,.106,.018,BURL)
    wall.rod(.356,.024,.004,NICKEL)
    wall.rod(.645,.014,.023,DEEP,ENAMEL)
    for s in [-1,1]:
        # The kick plates clear both retractable display cassettes.
        with place((s*.212,.389,-4.918),yaw(-.112*s)):
            face((0,0,-.019),(.404,.598,.125),INK,ENAMEL,.084,.014)
            bead((0,.0,.045),.359,.548,.069,.005,EDGE)
            for i in range(-2,3):
                face((i*.057,-.0,.051),(.029,.251,.019),RUBBER,PLAIN,.013)
            for x in [-.128,.128]:
                for y in [-.223,.223]:stud(x,y,.047,.011,EDGE)
        # Sweep a solid padded window rest around each outboard shoulder.
        path=link(fillet((2.31,-3.977),(2.673,-3.861),(2.831,-4.425),(3.182,-4.195)),
                  fillet((3.182,-4.195),(3.72,-3.904),(4.226,-3.547),(4.498,-3.363)))
        if s>0:path.reverse()
        bank=Belt([(s*p[0],0,p[2]) for p in path])
        bank.lining(-.014,DEEP,.037,.551)
        bank.toe()
        bank.rubrail(.469,.065,.029,WOODGRAIN)
        bank.rubrail(.515,.076,.027,PETROL,ENAMEL,.293)
        bank.rod(.528,.029,.0055,EDGE)
        bank.rod(.449,.039,.0055,WARM,LIT)
        bank.rod(.159,.016,.007,COPPER)
        for i in [3,15,28]:bank.seam(i,.024,.485)
        # Small hard points where curve meets window post. A narrow, low
        # return closes the gunwale without encroaching on the panorama.
        with place((s*3.747,.31,-3.845),yaw(-s*.583)):
            face(O,(.773,.213,.084),PETROL,ENAMEL,.046,.013)
            bead((0,0,.042),.738,.187,.04,.004,EDGE)
            for x in (-.316,.316):stud(x,0,.043,.012)
            for i in range(3):
                face((0,(i-1)*.031,.041),(.429,.013,.009),INK,PLAIN,.006,.002)
        # Each avionics cassette has its own curved backbone running to
        # the swept fascia. Countertop and data bus turn the same corner.
        with place((s*1.23,0,-3.46),yaw(-s*.28)):
            rounded((0,.284,-.601),(.636,.56,.805),PETROL,ENAMEL,.118,.04,7)
            rounded((0,.323,-.449),(.689,.519,.438),TEAL,ENAMEL,.094,.022,7)
            rounded((0,.59,-.531),(.695,.076,.676),WOODGRAIN,WOOD,.072,.016,7)
            rounded((0,.627,-.563),(.657,.048,.771),DEEP,ENAMEL,.068,.013)
            for sign in [-1,1]:
                x=sign*.317
                for y in (.082,.584):
                    cyl((x,y,-.938),(x,y,-.183),.009,EDGE,N=8)
            # Switch surfaces integrated into the horizontal palm rest.
            with place((0,.653,-.45),pitch(-pi/2+.104)):
                face(O,(.502,.162,.045),PETROL,ENAMEL,.053)
                bead((0,0,.021),.466,.133,.043,.004,EDGE)
                for j in range(-2,3):
                    x=j*.077
                    face((x,.007,.031),(.066,.073,.023),NICKEL,ALLOY,.014,.006,3)
                    face((x,.014,.044),(.058,.074,.018),TAN if j==-2 else CHALK,ENAMEL,.012,.006,3)
                    for k in (-.009,.009):box((x,k+.002,.054),(.037,.003,.002),INK,PLAIN,0)
        # A last return between the fascia end and the padded window rest.
        with place((s*2.377,.521,-3.908),yaw(-s*.722)):
            face((0,-.132,-.098),(.226,.745,.32),TEAL,ENAMEL,.079,.049,7)
            face((0,-.113,.044),(.148,.493,.078),PETROL,ENAMEL,.055,.027)
            for y in [-.303,.071]:stud(0,y,.084,.014,EDGE)


def post():
    """Crew display and palm rest. The existing live face stays in front."""
    with place((0,.86,-.43),pitch(-.34)):
        face((0,0,-.033),(.801,.458,.109),DEEP,ENAMEL,.093,.026,7)
        face((0,0,.005),(.768,.429,.076),TEAL,ENAMEL,.081,.015)
        bead((0,0,.042),.718,.383,.055,.007,EDGE)
        for i in [-1,1]:
            for j in [-1,1]:stud(i*.354,j*.146,.045,.008,EDGE)
            with place((i*.198,-.209,-.026)):
                cyl((-.049,0,0),(.049,0,0),.046,EDGE,N=18)
                beam((0,.023,0),(0,-.132,.039),.067,.083,STEEL,ALLOY)
    rounded((0,.696,-.132),(.711,.059,.309),BURL,WOOD,.087,.019,8)
    rounded((0,.727,-.128),(.684,.039,.284),PETROL,ENAMEL,.087,.014,6)
    cord((0,.741,-.128),.662,.26,.074,.005,EDGE)
    for i in range(6):
        x=(i-2.5)*.097
        rounded((x,.743,-.073),(.073,.019,.101),SEAL,ENAMEL,.019)
        rounded((x,.754,-.073),(.066,.026,.09),IVORY if i%3 else COPPER,ENAMEL,.011,.005)
        for k in [-1,0,1]:box((x+k*.012,.767,-.041),(.004,.002,.016),INK,PLAIN,0)
    for x in [-.219,.219]:
        rounded((x,.749,-.181),(.128,.006,.018),WARM,LIT,.009,.002)
        tube([(x,.694,-.051),(x,.673,-.101),(x,.512,-.146)],.02,DEEP,ENAMEL,10)
