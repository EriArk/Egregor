# SPDX-License-Identifier: GPL-3.0-or-later
"""A municipal drying roof, two suspension bridges carrying fruit baskets
and a high articulated rain catcher. Three district traditions on common feet."""
from atelier import *
from grove import vine


def eaves(style,library):
    # Local +Z faces the public walk. Boards continue up through the
    # two outer bents. The cloth edge stays above the observation shot.
    rib=[]
    for i in range(13):
        u=i/6.-1.
        x=3.61*u
        if style=="pavilion":
            y=4.87+.387*abs(u)**3
            h=3.718+.492*abs(u)**3
        elif style=="sail":
            y=5.589-1.061*abs(sin(pi*u))-.114*abs(u)
            h=3.769+.397*abs(u)**2
        else:
            y=3.956+1.339*sqrt(max(0.,1.-u*u))
            h=y-.106
        z=1.519
        if style=="vault":
            path=[(x,h-.13,-1.381),(x,y,.13),(x,h,z)]
        else:
            path=[(x,h-.054,-1.226),(x,y-.07,-.383),
                  (x,y,.0),(x,h+(y-h)*.247,.796),(x,h,z)]
        if not i%2 or style=="vault":
            tube(path,.064 if i in (0,12) else .036,GOLD,ALLOY,5)
        rib.append(path)
        if not i:
            continue
        old=rib[-2]
        for k in range(1,len(path)):
            white=style=="sail" and (i+int(library))%4 in [1,2]
            tint=(BONE if white else shade(WHITE,.99-.1*(i%3)))
            plane([old[k-1],old[k],path[k],path[k-1]],Y,tint,CANVAS if white else COAT)
        for j in [0,-1]:
            a,b=old[j],path[j]
            if style=="vault":
                fill=TILE if j==0 else OAK
                plane([a,b,(b[0],3.584,b[2]),(a[0],3.584,a[2])],scale(Z,j*-2-1),fill,WOOD)
            elif j<0:
                plane([a,b,madd(b,Y,-.258),madd(a,Y,-.258)],Z,
                      BONE if i%2 else PIPE,WEAVE)
    for j in (0,-1):
        tube([row[j] for row in rib],.092,PIPE,ALLOY,6)
    if style!="vault":
        tube([row[2] for row in rib],.069,GOLD,ALLOY,6)
    for s in SIDES:
        pt=rib[0 if s<0 else -1]
        x=pt[0][0]
        for a,b in zip(pt,pt[1:]):
            plane([a,b,(x,3.517,b[2]),(x,3.517,a[2])],scale(X,s),CEDAR,WOOD)
        rod((s*3.209,3.597,.15),(x,pt[-1][1],.15),.171,OAK,WOOD)
        sphere8(madd(pt[-1],Y,.113),.127,.317,LAMP,LIT)
        # Cuttings hang from the return pipe under the eaves. Leave
        # the three sample tubes, dial and pressure face fully exposed.
        vine((s*2.341,3.49,.925),.312,3,1)
        vine((s*2.917,3.49,.925),.451 if library else .533,3,2)
    if style=="vault":
        disc((0,4.302,1.592),.622,PATINA,ENAMEL,.122,16)
        rim_z((0,4.302,1.611),.599,.06,.056)
        crown((0,4.302,1.692),1.153)
    else:
        with place((0,3.881,1.617)):
            disc(O,.426,PATINA,ENAMEL,.118,12)
            rim_z((0,0,.022),.426,.049,.04,GOLD,ALLOY,12)
            crown((0,0,.072),.918)


def branch(s,style):
    # Copper spandrels curve in over the suspended harvest. Apertures
    # leave the side trees and the twin drops distinct from the headwall.
    path=[]
    for j in range(17):
        t=j/16
        x=s*(1.447+5.896*t)
        y=5.334+sin(pi*t)**(.61 if style=="vault" else 1.38)*1.678
        if style=="pavilion":
            y+=.39*t
        if style=="sail":
            y+=.804*t-.523*sin(2*t*pi)
        path.append((x,y,-10.376))
    if style!="vault":
        rod((7.343*s,5.254,-10.376),path[-1],.312,CEDAR,WOOD)
    tube(path,.216,OAK,WOOD,7)
    tube([madd(p,Z,.205) for p in path],.056,GOLD,ALLOY,5)
    for j in range(1,len(path)):
        a,b=path[j-1],path[j]
        p=madd(a,Z,-1.116)
        q=madd(b,Z,-1.116)
        plane([madd(a,Y,.18),madd(b,Y,.18),q,p],Y,BONE if j%3 else PIPE,CANVAS)
        if not j%2:
            rod(a,q,.087,PIPE)
    # Chain and cradle. No unsupported plants behind the grill.
    for k in (5,11):
        x,y,z=path[k]
        base=(x,y-1.143,z+.274)
        rod((x,y,z),(x,y,z+.274),.081,PIPE)
        vase(base,.39,.414,TILE,7)
        for d in SIDES:
            tube([(x,y,z+.274),(x+.415*d,y-.784,z+.274),
                  (x+.293*d,y-1.073,z+.274)],.021,GOLD,ALLOY,4)
        # Pendant stems are planted on the rim of the cup.
        for i in range(5):
            a=i*2.41
            u=madd(base,Y,.351)
            tip=add(u,(.321*cos(a),.294*cos(2*a),.427*sin(a)))
            with sprout(u,CANOPY):
                sphere8(tip,.244,.363,WHITE,CANOPY,bend=(.11*cos(a),0,.12*sin(a)))
            if i%2==0:
                with sprout(u,PETALS):
                    sphere8(madd(tip,Y,-.272),.154,.405,WHITE,PETALS,bend=(0,.0,.087))


def catcher(style):
    # Three silhouettes from the same stone end wall. A flaring chalice,
    # vaulted fan or forked sail intercepts rain above the high reservoir.
    for s in SIDES:
        x=s*2.49
        turn((x,5.928,-14.82),[(0,.344),(2.089,.176),(2.369,.367)],PIPE,ALLOY,8)
        rod((x,7.123,-14.82),(x*.59,8.387,-14.61),.156,GOLD)
    timber((0,8.218,-14.785),(5.68,.289,.997),CEDAR,WOOD)
    a=2.98 if style=="pavilion" else 3.66
    rows=[]
    for i in range(17):
        u=i/8.-1.
        x=a*u
        if style=="vault":
            h=8.518+1.823*sqrt(max(0.,1.-u*u))
        elif style=="sail":
            h=8.551+1.793*abs(u)**2-.44*u
        else:
            h=8.928+.641*abs(u)**3
        y=8.427+.81*abs(u)**2
        path=[(x*.889,h,-15.951),(x*.97,.5*(h+y)+.12,-14.48),(x,y,-13.327)]
        rows.append(path)
        if i%2==0:
            tube(path,.074,GOLD,ALLOY,5)
            rod((x*.544,8.188,-14.654),path[1],.12,PIPE)
        if not i:
            continue
        old=rows[-2]
        for j in (1,2):
            plane([old[j-1],old[j],path[j],path[j-1]],Y,WHITE if i%2 else BONE,COAT if i%2 else CANVAS)
    for k in (0,-1):
        tube([row[k] for row in rows],.091,PIPE,ALLOY,6)
    for row in (rows[0],rows[-1]):
        belfry(madd(row[-1],Y,.031),.294)
        rod(row[-1],madd(row[-1],Y,-.857),.036,GOLD)
        sphere8(madd(row[-1],Y,-.976),.136,.316,MINT,MAIN)
    with place((0,8.532,-13.193)):
        disc(O,.736,PATINA,COAT,.241,18)
        rim_z(O,.684,.11,.07,GOLD,ALLOY,18)
        crown((0,0,.161),1.58)


def build(style):
    for p,a,archive in ((RECORDS,1,True),(SERVICE,-1,False)):
        with place(p,yaw(a*pi*.5)):
            eaves(style,archive)
        branch(a,style)
    catcher(style)
