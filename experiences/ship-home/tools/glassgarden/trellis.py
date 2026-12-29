# SPDX-License-Identifier: GPL-3.0-or-later
"""Three regional structures built around the same tubs and service ledge."""
from ware import *


def low_wall():
    # Everything at the back is behind the swept worker, including the
    # overhang of the ledge. The two tubs flank the worker aisle.
    f.box((0,.515,-1.971),(4.932,1.03,.572),WALNUT,WOOD,.062)
    f.box((0,1.03,-1.974),(4.976,.103,.688),OAK,WOOD,.038)
    f.box((0,1.054,-1.636),(4.934,.025,.024),BIRCH,WOOD,.009)
    for x in (-1.983,-.982,.0,.982,1.983):
        f.box((x,.497,-1.69),(.898,.847,.063),BARK,WOOD,.024)
        f.box((x,.891,-1.651),(.433,.068,.037),GOLD,BRASS,.017)
    for s in SIDES:
        with f.place((s*2.06,0.,-1.312)):
            f.turn(f.O,[(0.,.293),(.066,.306),(.11,.267),(.318,.335),
                        (.704,.358),(.902,.403),(.98,.383)],"a8cdc0",PAINT,16)
            f.turn(f.O,[(.956,.372),(1.025,.324),(1.047,.213)],WALNUT,LOAM,16)
            for y,r in ((.163,.291),(.776,.386),(.942,.399)):
                f.hoop((0,y,0),r,.03,HONEY,BRASS,16,5)
            for j in range(8):
                a=j*tau/8
                wire([(.273*cos(a),.136,.273*sin(a)),(.348*cos(a),.321,.348*sin(a)),
                      (.375*cos(a),.759,.375*sin(a))],.022,BIRCH,WOOD,5)
        # Rear mullions carry the crown. Their feet are tied back to the
        # cabinet and the support immediately behind the counter.
        x=2.346*s
        f.box((x,1.501,-2.15),(.186,3.002,.32),BARK,WOOD,.045)
        for y in (1.211,2.451,2.849):
            f.box((x,y,-2.144),(.211,.092,.348),BRONZE,BRASS,.018)
        f.beam((x,2.564,-2.2),(s*1.871,1.07,-1.81),.087,.115,COPPER,BRASS)
        f.box((x,.363,-.727),(.182,.726,.596),OAK,WOOD,.038)


def panel(points,c,m=STONE):
    # A stained wooden or glass panel in the continuous rebated frame.
    mesh=f.meshes[m]
    normal=f.Z
    idx=[mesh.vertex(p,normal,c,p[0],p[1]) for p in points]
    for j in range(2,len(idx)):
        mesh.tri(idx[0],idx[j-1],idx[j])


def screen(cols,depth=-2.236):
    for i,((x,y),(xx,yy)) in enumerate(zip(cols,cols[1:])):
        panel([(x,1.021,depth),(xx,1.021,depth),(xx,yy,depth),(x,y,depth)],
              ("2b534d","305f59","395e57","21474a")[i%4])
        f.box(((x+xx)*.5,1.181,-2.197),(xx-x,.163,.071),INK,IRON,.016)
        f.box(((x+xx)*.5,1.101,-2.148),(xx-x,.039,.025),HONEY,BRASS,.011)


def terrace():
    # Laminated espalier over a scalloped harvest window.
    cols=[(i*.472,3.14-.635*(i/5.)**2) for i in range(-5,6)]
    screen(cols)
    for i,(x,y) in enumerate(cols):
        f.box((x,(1.+y)*.5,-2.195),(.063,y-1.,.098),BIRCH,WOOD,.019)
        f.beam((x,1.235,-2.165),(x*.68,y-.151,-2.195),.041,.052,HONEY,BRASS)
        if i<10:
            xx,yy=cols[i+1]
            wire([(x,y-.251,-2.128),(x+.088,y-.089,-2.128),
                  (x+.237,(y+yy)*.5-.038,-2.128),(xx-.088,yy-.089,-2.128),
                  (xx,yy-.251,-2.128)],.026,BIRCH,WOOD,5,2)
    for r,c,k in ((.117,BARK,.0),(.033,HONEY,.124)):
        wire([(x,y+k,-2.184) for x,y in cols],r,c,WOOD if k==0. else BRASS,8,2)
    for s in SIDES:
        f.beam((s*2.347,1.917,-2.061),(s*1.688,2.768,-2.061),.173,.141,OAK,WOOD,.034)


def estuary():
    # Bent boat ribs over waxed reed screens. The lashings are real cuffs.
    cols=[(i*.393,2.851+.254*cos(.743*i)) for i in range(-6,7)]
    screen(cols)
    for j,(x,y) in enumerate(cols):
        top=(x,y,-2.23)
        foot=(x*.909,1.037,-1.989)
        f.cyl(top,foot,.043,HONEY,WOOD,7)
        for t in (.094,.172,.689):
            p=f.mix(foot,top,t)
            pin(p,f.norm(f.sub(top,foot)),.052,.055,CREAM,CLOTH,7)
        if j<12:
            xx,yy=cols[j+1]
            wire([top,(x+.173,y-.064,-2.048),(xx,yy,-2.23)],.022,CREAM,CLOTH,5,3)
    wire([(x,y,-2.191) for x,y in cols],.09,OAK,WOOD,8,3)
    for y in (1.274,1.451,2.217,2.369):
        wire([(x,y+.097*sin(x*2.7),-2.061) for x,_ in cols],
             .026,BIRCH,WOOD,5,2)
    for s in SIDES:
        wire([(2.416*s,1.186,-2.12),(2.363*s,2.473,-1.991),
              (1.777*s,2.97,-2.041),(.416*s,3.243,-2.185),
              (0.,3.275,-2.181)],.077,COPPER,BRASS,8,3)


def basin():
    # Glazed fan of condenser vanes. The lower end is hidden behind the ledge.
    screen([(s*.793,2.686) for s in range(-3,4)])
    hub=(0.,1.074,-2.117)
    for i in range(12):
        a=tau*i/24.
        b=tau*(i+1)/24.
        p=(2.32*cos(a),1.074+2.183*sin(a),-2.117)
        q=(2.32*cos(b),1.074+2.183*sin(b),-2.117)
        panel([hub,p,q],("267577","2c747e","3b6688","305282")[i%4],GEM)
        wire([hub,p],.031,GOLD if i%2 else COPPER,BRASS)
    for r,tone in ((.417,COPPER),(.767,SALT),(1.,GOLD)):
        pts=[(2.32*r*cos(i*pi/20),1.074+2.183*r*sin(i*pi/20),-2.097)
             for i in range(21)]
        wire(pts,.067 if r==1. else .036,tone,BRASS,7)
    for s in SIDES:
        f.box((s*1.864,2.345,-2.17),(.996,.739,.114),LAGOON,GLAZE,.053)
        pin((s*1.998,2.336,-2.125),f.Z,.274,.061,BRONZE,BRASS,12)
        pin((s*1.998,2.336,-2.074),f.Z,.218,.041,ICE,WATER,12)
        collar((s*1.998,2.336,-2.034),f.Z,.233,.029,HONEY,BRASS,14)


def lamp(x):
    # Two warm downlights hung from curved, wall-mounted arms.
    z=-.977
    sign=1 if x>0 else -1
    wire([(sign*2.335,2.54,-2.13),(sign*2.334,2.754,-1.654),
          (x,2.612,-1.098),(x,2.369,z),(x,2.114,z)],.045,BRONZE,BRASS,7,3)
    with f.place((x,2.022,z)):
        f.turn(f.O,[(-.083,.213),(-.044,.219),(.061,.118),(.111,.053),
                    (.183,.058)],SALT,PAINT,14)
        f.hoop((0,-.071,0),.213,.014,GOLD,BRASS,14,5)
        f.ell((0,-.081,0),(.132,.13,.132),"ffd382",LIGHT,12,5)
        for j in range(4):
            with f.place(f.O,f.yaw(j*pi/2.)):
                wire([(.176,-.061,0),(.16,-.179,0),(.051,-.207,0)],.012,HONEY,BRASS,5)


def frame(style):
    low_wall()
    {"terrace":terrace,"estuary":estuary,"basin":basin}[style]()
    for s in SIDES:
        lamp(s*2.201)


def ornament(mode):
    # A removable instrument bolted to the back shelf at y=1.082.
    f.rounded((0,.043,0),(.658,.088,.435),LAGOON,GLAZE,.117,.021,2)
    if mode=="press":
        for s in SIDES:
            pin((s*.233,.061,0),f.Y,.036,.67,COPPER,BRASS,8)
        for i in range(6):
            f.box((0,.126+.063*i,0),(.526,.054,.348),
                  CREAM if i%2 else OAK,CLOTH if i%2 else WOOD,.013)
        f.box((0,.662,0),(.609,.085,.204),BARK,WOOD,.029)
        pin((0,.421,0),f.Y,.057,.355,GOLD,BRASS,10)
        f.hoop((0,.769,0),.169,.031,BRONZE,BRASS,14)
        f.cyl((-.168,.769,0),(.168,.769,0),.022,GOLD,BRASS,7)
    elif mode=="wick":
        # Wrapped cuttings in three lengths under a sloped drying rail.
        for s in SIDES:
            f.beam((s*.26,.04,0),(s*.288,.721,.02),.058,.058,OAK,WOOD)
        wire([(-.311,.688,.019),(0,.808,.0),(.311,.688,.019)],.026,BIRCH,WOOD)
        for j in range(3):
            x=(j-1)*.183
            top=.811-.071*abs(j-1)
            wire([(x,top,.0),(x,.497,.012),(x,.147,.083)],.026,CREAM,CLOTH)
            for i in range(4):
                p=(x+.037*cos(i*pi/2),.396+.091*cos(i),.047+.04*sin(i*pi/2))
                droplet(p,(.054,.185,.046),[BIRCH,HONEY,LIME][j],CLOTH,0,7)
            f.hoop((x,.552,.01),.057,.019,COPPER,BRASS,10,4)
    else:
        for s in SIDES:
            with f.place((.151*s,0,0)):
                f.turn(f.O,[(.076,.119),(.172,.126),(.54,.125),(.624,.092),
                            (.666,.062)],"30958f",WATER,12)
                for y in (.171,.541):
                    f.hoop((0,y,0),.127,.018,CREAM,GLAZE,12,5)
                pin((0,.621,0),f.Y,.071,.063,COPPER,BRASS,8)
        wire([(-.151,.67,0),(-.136,.761,0),(.151,.749,0),(.151,.67,0)],.021,GOLD,BRASS,6,2)
