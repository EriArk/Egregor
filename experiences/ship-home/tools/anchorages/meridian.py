# SPDX-License-Identifier: GPL-3.0-or-later
"""Prism Anchorage. An armillary transmitter faces the old inclined bearing hoop."""
from joinery import *


def meridian():
    # Exactly the existing 16 m navigation hoop, now sprung between the two
    # relay columns. Preserve the bore for pilots looking back through it.
    with place((0,6.9,-22),pitch(1.28)):
        band(16,0,.882,1.003,NAVY,ALLOY,96)
        for s in SIDES:
            band(16,s*.508,.967,.088,GOLD,ALLOY,96)
            band(16,s*.559,.543,.128,GLAZE,COAT,96)
            band(16,s*.63,.132,.07,PRISM,LIGHT,96)
            band(16+s*.742,0,.134,.21,COPPER,ALLOY,96)
        for i in range(48):
            with place(O,yaw(i*tau/48)):
                # Vernier marks, hollow diamonds and luminous transfer nodes.
                major=i%4==0
                box((0,0,16),(.163 if not major else .541,1.41,1.671),GOLD if major else STEEL,ALLOY,.048)
                if major:
                    for face in SIDES:
                        box((0,face*.722,16),(.452,.088,1.387),ICE,LIGHT)
                    with place((0,0,16),pitch(pi*.5)):
                        for s in SIDES:
                            beam((s*.938,0,0),(0,1.757,0),.21,.214,GOLD,ALLOY,.043)
                            beam((s*.938,0,0),(0,-1.757,0),.21,.214,COPPER,ALLOY,.043)
                        jewel(O,.697,2.706,ICE if i%12 else LAMP)
                else:
                    for s in SIDES:
                        box((0,s*.723,16),(.136,.05,.832),OPAL,LIT,0)
    for s in SIDES:
        # The suspension meets the ring at +/-60 degrees and returns to a
        # load-bearing shoe below each column's observation band.
        x=s*13.8564
        y=6.9-8*sin(1.28)
        z=-22+8*cos(1.28)
        truss((x,y,z),(s*14,-3.53,2),1.614,.158,10)
        pipe([(x-.469,y,z),(x-.469,y-.331,z+2),(x-.469,-3.07,-3.91),
              (x-.469,-3.53,2)],.133,GOLD)
        for i in range(6):
            with place(mix((x,y,z),(s*14,-3.53,2),.089+i*.138)):
                box((0,0,0),(.74,1.948,.236),GLAZE,COAT,.044)
                box((0,.996,0),(.537,.108,.166),ICE,LIGHT)


def astrolabe(p, r):
    # Inner ellipse and off-axis circles are fixed to the polar shaft.
    with place(p):
        for i,angle in enumerate((.34,-.34,1.37)):
            with place(O,roll(angle)):
                band(r*(1.-i*.091),0,r*.052,r*.052,GOLD if i!=1 else COPPER,ALLOY,36)
                if i==0:
                    for j in range(12):
                        with place(O,yaw(j*tau/12)):
                            box((0,0,r),(r*.045,r*.134,r*.067),ICE if j%3 else LAMP,LIGHT,.012)
        jewel(O,r*.382,1.859*r,PRISM,8)
        for s in SIDES:
            cyl((0,s*r*.899,0),(0,s*r*1.153,0),r*.048,GOLD,ALLOY,10)
            turn((0,s*r*.878,0),[(-r*.033,.116*r),(r*.033,.116*r)],GOLD,ALLOY,12)


def crown():
    # A glazed compass vault. The central window is the roof of the real hall.
    span=2.949
    def arc(a,z,dy=0.):
        return (span*sin(a),3.248+1.746*cos(a)+dy,z)
    for k in range(4):
        z=13+k*1.93
        for j in range(12):
            a=(j-6)*pi/12
            b=(j-5)*pi/12
            m=meshes[GLASS]
            c=PRISM if (k+j)%3 else ICE
            n=norm((sin((a+b)*.5)*.59,cos((a+b)*.5),0))
            m.quad(*[m.vertex(arc(t,q),n,c,t*2,q) for t,q in ((a,z),(b,z),(b,z+1.93),(a,z+1.93))])
            beam(arc(a,z),arc(a,z+1.93),.08,.09,GOLD,ALLOY,.016)
            if j in (1,10):
                for u in range(3):
                    with place(arc((a+b)*.5,z+.341+u*.641,-.09),roll(-a)):
                        box(O,(.226,.204,.343),LAMP,LIT,.031)
        for x in (-span,span):
            box((x,3.29,z+.965),(.227,.29,1.927),NAVY,ALLOY)
    for j in range(5):
        z=13+j*1.93
        for h,r,c,m in ((.0,.107,GLAZE,COAT),(.108,.032,GOLD,ALLOY),(-.105,.028,LAMP,LIGHT)):
            tube([arc(i*pi/12,z,h) for i in range(-6,7)],r,c,m,8)
        for s in SIDES:
            pipe([(s*3.937,1.457,z),(s*3.907,2.206,z),(s*3.716,2.687,z),
                  (s*3.397,2.951,z),(s*2.886,3.266,z),(s*2.733,3.854,z)],.073)
    # Sealed glazed tympanums turn the curved roof down onto each bulkhead.
    for s,z in ((-1,13),(1,20.72)):
        mesh=meshes[GLASS]
        for j in range(12):
            normal=(0,0,s)
            mesh.tri(*[mesh.vertex(v,normal,PRISM,v[0],v[1]) for v in
                       [(0,3.242,z),arc((j-6)*pi/12,z),arc((j-5)*pi/12,z)]])
        for i in range(-5,6):
            beam((0,3.262,z),arc(i*pi/12,z),.056,.058,GOLD,ALLOY,.013)
        with place((0,3.826,z),yaw(pi if s<0 else 0)):
            for face in SIDES:
                with place((0,0,face*.163),yaw(pi if face<0 else 0)):
                    disc(O,.504,NAVY,ENAMEL,.17,24)
                    with place(O,pitch(pi*.5)):band(.497,0,.051,.106,GOLD,ALLOY,28)
                    spoke((0,0,.016),.474,LAMP,PRISM)
    # Mast under the transmitting crystal, with the coils and their return.
    with place((0,3.112,23.577)):
        turn(O,[(0,2.803),(.266,2.686),(.624,2.549),(.857,2.03),(.971,1.997),
                (1.23,1.871),(1.473,1.524)],GLAZE,COAT,32)
        for y,r in ((.228,2.674),(.672,2.438),(1.23,1.893)):
            band(r,y,.148,.153,GOLD,ALLOY,32)
        turn(O,[(1.327,1.367),(1.607,1.206),(2.139,.476),(2.818,.272)],STEEL,ALLOY,24)
        for i in range(8):
            with place(O,yaw(i*tau/8)):
                beam((0,.374,2.487),(0,1.451,1.4),.218,.199,PEARL,ENAMEL,.042)
                beam((0,1.437,1.404),(0,2.38,.469),.118,.096,GOLD,ALLOY)
        astrolabe((0,5.221,0),2.338)
        with place((0,5.221,0),pitch(pi*.5)):
            band(2.816,0,.221,.184,GOLD,ALLOY,40)
        # Spindle seats at the rim. The braces grow from the aft casing.
        for s in SIDES:
            beam((s*1.861,.389,0),(s*2.81,5.221,0),.247,.266,COPPER,ALLOY,.041)
            jewel((s*2.798,5.221,0),.253,.969,ICE)
        cyl((0,7.66,0),(0,9.075,0),.071,GOLD,ALLOY)
        jewel((0,8.881,0),.154,.612,LAMP)
    with place((0,3.256,8.415),yaw(pi)):
        disc(O,.568,BRONZE,ALLOY,.361,32)
        disc((0,0,.028),.492,NAVY,ENAMEL,.082,32)
        spoke((0,0,.045),.477,IVORY,PRISM)


def relays():
    for s in SIDES:
        with place((s*14,0,2)):
            turn(O,[(-9.385,.726),(-8.535,1.412),(-7.982,1.649),(-6.077,2.371),
                    (-4.574,2.839),(-3.951,2.886),(-3.517,3.399),(1.741,3.399),
                    (2.348,3.739),(2.741,3.877),(3.604,3.863),(3.795,3.412),
                    (4.059,3.266),(4.45,2.364),(4.675,1.98)],GLAZE,COAT,32)
            for y,r in ((-8.772,1.271),(-6.064,2.379),(-4.23,2.899),(-3.58,3.316),
                        (-.186,3.437),(2.418,3.861),(3.756,3.738),(4.485,2.42)):
                band(r,y,.277,.206,GOLD,ALLOY,32)
            for y,r,c in ((-8.333,1.577,ICE),(-3.187,3.405,PRISM),(2.23,3.72,ICE),(3.189,3.936,LAMP)):
                turn(O,[(y-.127,r),(y+.127,r)],c,LIGHT,32,False)
            for i in range(12):
                with place(O,yaw(i*tau/12)):
                    panel((0,-1.748,3.372),(1.534,2.295,.277),STEEL,ALLOY,.134,.048)
                    for j in range(4):
                        box((0,-1.768+(j-1.5)*.39,3.496),(1.227,.257,.139),INK,ENAMEL,.036)
                    panel((0,.849,3.38),(1.458,1.343,.207),PEARL,ENAMEL,.193,.041)
                    panel((0,.841,3.491),(1.108,.993,.093),NAVY,ENAMEL,.129)
                    for j in range(3):
                        box(((j-1)*.274,.829,3.541),(.13,.69-.138*abs(j-1),.034),GOLD,ALLOY,.011)
                    box((0,3.069,3.867),(.214,1.134,.295),BRONZE,ALLOY,.048)
                    beam((0,-7.941,1.631),(0,-4.289,2.994),.178,.194,COPPER,ALLOY,.047)
                    beam((0,3.85,3.516),(0,4.92,1.732),.161,.173,COPPER,ALLOY)
            turn(O,[(4.52,2.131),(4.77,1.936),(5.012,1.347)],STEEL,ALLOY,24)
            band(1.487,5.017,.27,.164,GOLD,ALLOY,24)
            jewel((0,6.735,0),1.176,3.754,ICE if s<0 else PRISM,8)
            for i in range(6):
                with place(O,yaw(i*tau/6)):
                    tube([(0,4.782,1.779),(0,5.366,1.317),(0,7.064,1.296),
                          (0,7.516,1.128),(0,8.581,.147)],.079,GOLD,ALLOY,8)
            band(1.32,6.303,.105,.149,GOLD,ALLOY,24)
            turn(O,[(8.514,.292),(8.886,.127),(9.607,.023)],GOLD,ALLOY,12)
