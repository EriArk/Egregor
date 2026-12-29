# SPDX-License-Identifier: GPL-3.0-or-later
"""Dome of the league, optic attic and specimen lights of the surveyors."""
from framing import *


def books(s,x1,x2,z,start,rows):
    h=.359
    for u in (x1,x2):
        board((s*u,start+h*rows*.5,z),(.096,h*rows+.096,.396),DARK,WOOD,.014)
    for i in range(rows+1):
        y=start+h*i
        board((s*(x1+x2)*.5,y,z),(x2-x1,.061,.412),TEAK,WOOD,.009)
        board((s*(x1+x2)*.5,y,z+.216),(x2-x1,.017,.02),BRASS,ALLOY,0)
        if i==rows:
            break
        count=round((x2-x1)/.117)
        for j in range(count):
            step=(x2-x1-.11)/count
            x=s*(x1+.055+(j+.5)*step)
            v=rr(.212,.287)
            tone=choose([LAPIS,WINE,TEAL,BERRY,SLATE,BALTIC,'a66d42'])
            board((x,y+.032+v*.5,z+.031),(step-.009,v,.301),tone,CANVAS,0)
            board((x,y+.054+v*.59,z+.183),(step-.024,.023,.014),GOLD,ALLOY,0)


def observatory(room):
    for s in SIDES:
        books(s,1.286,3.568,-3.891,2.522,3)
        for j in range(3):
            x=s*(1.307+j*.588)
            strip((x,3.587,-3.821),(x,room.height(x)-.043,-3.821),.112,.119,OAK)
        strip((s*1.24,2.632,-3.681),(s*1.24,4.497,-3.681),.092,.104,BRASS,ALLOY)
    # A suspended armillary is tangent to four ribs. Open rings frame the
    # night glass. The smaller mechanical orrery remains on its own bench.
    with place((0,4.711,-.094)):
        for h,r in ((0,2.192),(.174,2.294)):
            turn((0,h,0),[(-.049,r),(.049,r)],LACQUER,WOOD,36,False)
        for h in (.0,.198):
            hoop((0,h,0),2.312 if h else 2.206,.044,GOLD,ALLOY,40,6)
        for i in range(24):
            with place(O,yaw(i*tau/24)):
                board((0,.094,2.291),(.087,.329,.151),BRASS,ALLOY,.016)
                if i%3==0:
                    top=room.height(2.272*sin(i*tau/24))-4.711
                    strip((0,.168,2.272),(0,top,2.272),.043,.043,BRASS,ALLOY)
                    jewel((0,-.106,2.271),.091,.261,HONEY)
        for k in range(3):
            with place(O,yaw(.815*k)), place(B=pitch(.413+.196*k)):
                hoop(O,.628+.379*k,.027,GOLD,ALLOY,32,5)
                r=.628+.379*k
                cyl((-r,0,0),(r,0,0),.014,BRASS,ALLOY,6)
                a=.18+1.584*k
                ell((cos(a)*r,0,sin(a)*r),
                    (.124,.124,.124),[AQUA,HONEY,ROSE][k],LIT,10,5)
        strip((0,0,0),(0,1.198,0),.048,.045,BRASS,ALLOY)
        for i in range(4):
            with place(B=yaw(i*pi/2)):
                strip(O,(0,.004,2.206),.066,.066,BRASS,ALLOY)
        ell(O,(.347,.347,.347),HONEY,SKYLIGHT,16,9)
    for z in (-1.106,2.197):
        for s in SIDES:
            pts=[(x*s,y-.207,z) for x,y in room.profile if x>=0]
            bow(pts,.144,.161,PINE)
            for x,y,_ in pts[:-1]:
                star((x,y,z+.116),.111)
        for s in SIDES:
            strip((s*3.521,2.744,z),(s*3.16,3.827,z),.178,.156,OAK)


def crystal(room):
    # Folded stained-glass hood over the grinding wheels. Each fin tapers
    # into a polished drop and has a real leading and trailing face.
    hues=['ffb796','bd93ed','82e1e8','b8edc6','ffdb7c']
    for s in SIDES:
        for z in (-1.106,2.197):
            for j in range(9):
                x=s*(1.275+.272*j)
                top=room.height(x)-.113
                tip=3.271+.172*sin(1.693*j)-.063*(j-4)
                low=tip+.423
                col=hues[(j+s)%len(hues)]
                with place((x,0,z)):
                    left,right=(-.117,low,0),(.117,low,0)
                    tip0=(0,tip,0)
                    ridge=(0,low,.124)
                    apex=(0,top+.059,0)
                    leaf_face([apex,left,ridge],(-.651,.123,.755),col,SKYLIGHT)
                    leaf_face([apex,ridge,right],(.71,.131,.69),shade(col,.693),SKYLIGHT)
                    leaf_face([left,ridge,tip0],(-.58,-.3,.71),shade(col,.88),SKYLIGHT)
                    leaf_face([tip0,ridge,right],(.578,-.3,.72),col,SKYLIGHT)
                    pipework([tip0,left,apex,right,tip0],.014,GOLD,ALLOY,4)
                    jewel(tip0,.059,.146,FOAM)
        # The two crown windows meet at a polished central keystone.
        c=(2.371*s,3.401,-3.932)
        with place(c):
            for i in range(10):
                with place(B=roll(tau*i/10)):
                    leaf_face([(0,.108,0),(-.244,.648,0),(0,1.012,0),(.244,.648,0)],
                              Z,hues[i%5],SKYLIGHT)
                    pipework([(0,.123,.004),(-.244,.648,.004),(0,1.012,.004),(.244,.648,.004),
                              (0,.123,.004)],.028,BRASS,ALLOY,5)
            disc((0,0,.021),.163,BRASS,ALLOY,.107,12)
            jewel((0,0,.079),.112,.38,ICE)
        with place(c):
            with place(B=pitch(pi/2)):
                hoop(O,1.012,.047,GOLD,ALLOY,30,6)
            for v in SIDES:
                strip((v*.871,.513,0),(v*.871,room.height(2.371*s+v*.871)-3.431,0),
                      .078,.071,BRASS,ALLOY)


def laboratory(room):
    # Daylight boxes track the visible specimen bench. Twin apertures sit on
    # an overhead carriage, with the lens axis outside the automatic drive.
    for s in SIDES:
        x=2.351*s
        for h in (2.838,3.416):
            board((x,h,-3.891),(2.267,.146,.627),NICKEL,ALLOY,.033)
            board((x,h,-3.569),(2.219,.051,.039),LAPIS,ENAMEL,.009)
        for k in range(6):
            u=x+(k-2.5)*.332
            turn((u,2.911,-3.831),[(0,.114),(.042,.127),(.369,.127),(.448,.069)],
                 [ICE,MINT,'efb385','c09feb'][k%4],SKYLIGHT,9)
            cuff((u,3.319,-3.831),.134,.067,BRASS,ALLOY,9)
            cuff((u,3.03,-3.831),.131,.074,CREAM,CANVAS,9)
        for j in SIDES:
            u=x+j*1.024
            strip((u,2.713,-3.588),(u,room.height(u)-.026,-3.588),.089,.074,LAPIS,ENAMEL)
            strip((u,3.419,-3.579),(x+j*.49,3.993,-2.805),.056,.078,NICKEL,ALLOY)
        z=-2.809
        board((x,4.016,z),(1.109,.162,.288),LAPIS,ENAMEL,.041)
        with place((x,3.176,z)):
            turn(O,[(0,.594),(.194,.464),(.309,.228),(.63,.202),(.783,.307),
                    (.916,.307)],STEEL,ALLOY,16)
            for h,r in [(.019,.604),(.28,.309),(.678,.248)]:
                cuff((0,h,0),r,.089,GOLD,ALLOY,16)
            cuff((0,-.051,0),.533,.077,ICE,LIT,18)
            for i in range(3):
                cuff((0,.359+i*.092,0),.232,.031,LAPIS,ALLOY,14)
    for z in (-1.106,2.197):
        for s in SIDES:
            x=s*2.482
            pipework([(s*3.563,2.781,z),(x,3.614,z),(s*1.29,4.386,z),
                      (s*1.29,room.height(s*1.29),z)],.108,FOAM,ENAMEL,10)
            pipework([(s*3.563,2.779,z+.109),(x,3.614,z+.109),(s*1.29,4.386,z+.109)],
                     .026,ICE,LIT)
            peg((x,3.614,z+.15),.174,LAPIS)
            peg((x,3.614,z+.179),.087,CREAM,LIT)
