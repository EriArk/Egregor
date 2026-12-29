# SPDX-License-Identifier: GPL-3.0-or-later
"""Orchard pavilion. Swept eaves, carved cedar finials and trailing flowers."""
from market import *


def tier(p, r, w, h, crest, lod, tile):
    # Gently turned corners in plan. Both sides slope from the ridge,
    # then open out into an upturned, gilded drip edge.
    n=[10,6,4][lod]
    with place(p):
        for side in SIDES:
            rows=[]
            for i in range(n+1):
                v=2.*i/n-1.
                row=[]
                for k in range(4):
                    u=k/3.
                    y=h*(1.-u)**1.92+.083*u+crest*(abs(v)**3)*(.25+.86*u)
                    row.append((r*v*(.72+.28*u),y,w*side*u))
                if lod==2:
                    row=[row[0],row[2],row[3]]
                rows.append(row)
            for i,row in enumerate(rows):
                if lod<2:
                    tube(row,.044 if i in [0,n] else .029,GOLD if i in [0,n] else LAGOON,ALLOY,5)
                if i:
                    for k in range(len(row)-1):
                        tone=tile if i%3 else shade(tile,.83)
                        panel4([rows[i-1][k],rows[i-1][k+1],row[k+1],row[k]],Y,tone,ENAMEL)
            edge=[row[-1] for row in rows]
            tube(edge,.069,CEDAR,WOOD,6 if not lod else 4)
            if lod<2:
                tube([madd(v,Y,.05) for v in edge],.039,GOLD,ALLOY,4)
                for i in range(1,n,2):
                    a=edge[i]
                    post(madd(a,Y,-.151),madd(a,Z,-.359*side),.068,CHALK)
                    post(madd(a,Y,-.149),madd(madd(a,Y,-.147),Z,-.67*side),.078,GOLD)
                for q in [edge[0],edge[-1]]:
                    bud=madd(q,Y,.126)
                    jewel(bud,.069,.321,LAMP,5)
            # Vertical pierced end on each side of the ridge.
            for s in [0,-1]:
                row=rows[s]
                for a,b in zip(row,row[1:]):
                    lower=lambda q:(r*.662*(-1 if s==0 else 1),-.119,q[2]*.76)
                    panel4([a,b,lower(b),lower(a)],scale(X,-1 if s==0 else 1),
                           RUSK if lod else TEAK,WOOD)
        tube([row[0] for row in rows],.081,GOLD,ALLOY,6 if not lod else 4)


def hanging_bed(p,lod):
    with place(p):
        jar(O,.247,.232,LAGOON,lod)
        for d in [-1.,1.]:
            coir([(d*.197,.028,0.),(d*.264,.301,.0),(.0,.73,.0)],.012,CHALK,4)
        bouquet((.0,.219,.0),.81,lod,True,.39)


def build(lod):
    frame(lod,RUSK,False)
    # Three graduated pavilions. Both arm roofs end underneath the
    # central cap. The narrow lantern gallery carries the upper roof.
    box((0,2.522,0),(3.27,.508,1.84),CEDAR,WOOD,0)
    tier((.0,2.692,0),2.389,1.235,.82,.392,lod,"215f62")
    box((0,3.566,0),(2.51,.75,1.286),SALT,HULL,0)
    tier((0,3.858,0),1.922,1.098,1.032,.271,lod,"2a8874")
    box((0,2.515,.945),(2.962,.192,.083),GOLD,ALLOY,0)
    for s in SIDES:
        tier((s*3.325,2.336,0),1.812,1.252,.874,.243,lod,"346c89")
        box((s*3.317,2.271,0),(2.631,.243,1.99),RUSK,WOOD,0)
        if lod<2:
            box((0,3.618,s*.648),(2.422,.314,.066),LAMP,LIT,0)
            for j in range(8):
                box(((j-3.5)*.289,3.606,s*.69),(.06,.492,.084),TEAK,WOOD,0)
            for i in range(3):
                x=s*(2.43+.877*i)
                hanging_bed((x,1.639,.845),lod)
                for j in range(3 if not lod else 1):
                    z=.237+.314*j
                    jar((x,TOP,z),.149,.29,WINE, lod)
                    bouquet((x,TOP+.28,z),.91,lod,True)
            if not lod:
                for j in range(6):
                    p=(s*(2.46+.355*j),1.435,-.249)
                    jar(p,.17,.264,["f69448",GARNET,LAGOON][j%3],lod)
                    bouquet(madd(p,Y,.252),.68,lod,False)
                for z in [-.804,.804]:
                    post((s*1.39,2.242,z),(s*1.459,2.813,z),.086,CHALK)
                    post((s*1.39,2.432,z),(s*2.065,2.921,z),.101,TEAK)
    if lod<2:
        # A short upper garland leaves room for the service flags below it.
        for d in SIDES:
            post((d*1.38,2.34,.802),(d*1.891,2.653,1.196),.067,COPPER,ALLOY)
        bunting((-1.849,2.634,1.182),(1.849,2.634,1.182),.077,9,.143,lod,True)
        # Pairs of glazed globes terminate the ridge.
        for d in SIDES:
            post((d*1.089,4.736,0.),(d*1.089,5.223,.0),.073,BRONZE,ALLOY)
            ell((d*1.089,5.111,.0),(.152,.191,.155),GOLD,ALLOY,8,4)
    turn((0,4.87,0),[(-.08,.174),(.17,.18),(.367,.052)],GOLD,ALLOY,8)
    jewel((0,5.338,0),.17,.533,LAMP,7)
