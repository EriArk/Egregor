# SPDX-License-Identifier: GPL-3.0-or-later
"""Three aqueduct levels on the end wall, open catchment at their feet."""
from atelier import *

TIER=[(-9.74,.705),(-11.19,2.124),(-12.76,3.922),(-13.80,5.93)]


def masonry():
    # The upstream face is stepped. Water is retained in shallow races at
    # each step before it reaches one of the two projecting copper lips.
    for j,(z,h) in enumerate(TIER):
        depth=16.07+z
        width=8.772+.193*j
        timber((0,(h-.131)*.5,z-depth*.5),(width*2,h+.131,depth),SHALE,STONE)
        for i in range(9):
            x=(i-4)*width*.22
            tone=shade(ASH,.69+.31*abs(sin(x*.81+j)))
            timber((x,h-.37,z+.026),(width*.22-.032,.652,.122),tone,STONE)
        for s in SIDES:
            for a,b in ((0,1.779),(3.127,width)):
                x=s*(a+b)*.5
                timber((x,h+.027,z-.007),(b-a,.174,.386),BONE,STONE,.033)
                timber((x,h-.137,z+.156),(b-a,.084,.05),GOLD,ALLOY)
                timber((x,h-.309,z+.113),(b-a,.223,.074),PATINA,ENAMEL)
        for i in (-2,2):
            x=i*2.477
            if j>0:
                for k in range(6):
                    timber((x+(k-2.5)*.461,h-.63,z+.146),(.23,.841,.121),CEDAR,WOOD)
    # Brass, cedar and glazed tiles around the collecting pool.
    timber((0,.314,-8.683),(15.22,.628,.349),TILE,ENAMEL)
    timber((0,.618,-8.681),(15.208,.171,.344),BONE,STONE,.026)
    timber((0,.472,-8.537),(15.163,.072,.077),PIPE,ALLOY)
    for i in range(13):
        x=(i-6)*1.138
        timber((x,.251,-8.524),(1.012,.348,.056),TILE,COAT)
        if i%2==0:
            timber((x,.243,-8.476),(.602,.052,.032),GOLD,ALLOY)
    for s in SIDES:
        timber((s*7.356,.35,-9.31),(.511,.698,1.264),SHALE,STONE)
        # Two tall rear trestles tie into the trough caps themselves.
        for j,x in enumerate((1.447,7.343)):
            y=2.034 if j else 2.098
            z=-10.376
            body=s*x
            turn((body,.684,z),[(0,.635),(1.148,.487),(1.252,.544),(y-.656,.544)],ASH,STONE,8)
            p=(body,y,z)
            turn(p,[(0,.477),(.394,.422),(.627,.297),(3.056,.296),(3.289,.437)],CEDAR,WOOD,8)
            for h in (.416,2.913,3.266):
                stripe(madd(p,Y,h),.356 if h<3 else .461,.157,GOLD,ALLOY,8)
            rod((body,4.458,z),(body+.94*(1 if not j else -1)*s,5.662,z),.173,PIPE)
        # Rear retaining cliff and the branch that carries the pressure feed.
        for i in range(4):
            p=(s*(9.84+i*.421),-.4,-11.279-.91*i)
            h=4.154+.733*i+cos(i*1.72)
            turn(p,[(0,2.),(h*.739,1.833),(h,.979)],shade(SHALE,.93+.074*i),STONE,6,True,(.81,.98))
        pipe([(8.046*s,.917,-7.893),(8.046*s,.917,-9.552),(8.046*s,1.224,-9.86),
              (8.046*s,4.156,-9.86),(8.046*s,4.606,-10.261),(8.046*s,4.606,-12.7)],.116,PIPE,8,(2,4))


def channels():
    for s in SIDES:
        x=s*2.453
        for i,((z,h),(up,rise)) in enumerate(zip(TIER,TIER[1:])):
            depth=z-up+.542
            timber((x,h-.034,up+depth*.5),(1.352,.141,depth),PATINA,ENAMEL)
            for d in SIDES:
                u=x+d*.612
                timber((u,h+.133,up+depth*.5),(.122,.293,depth),PIPE,ALLOY)
                timber((u,h+.291,up+depth*.5),(.13,.064,depth),GOLD,ALLOY)
                rod((u,h-.423,z),(u,h,z+.32),.073,PIPE)
                # Spill mouth of the race directly above this channel.
                timber((u,rise-.221,up+.113),(.164,.531,.288),CEDAR,WOOD)
            timber((x,rise-.174,up+.244),(1.351,.324,.527),PIPE,ALLOY,.039)
            timber((x,rise-.099,up+.506),(1.219,.136,.052),INK,ENAMEL)
        timber((x,5.977,-13.689),(1.363,.225,.695),PATINA,ENAMEL)
        for d in SIDES:
            timber((x+.588*d,6.115,-13.678),(.12,.199,.76),GOLD,ALLOY)
        # Under pressure the high line fills the upper reservoirs.
        pipe([(x,6.083,-14.547),(x,6.42,-14.547),(x,6.699,-14.371),(x,6.789,-14.12),
              (x,6.789,-13.856),(x,6.605,-13.61),(x,6.107,-13.61)],.227,PIPE,9,(1,5,6))
        # A short brass spout above the low bed returns into the basin.
        timber((x,.712,-9.57),(1.328,.17,.589),PIPE,ALLOY)
        timber((x,.735,-9.264),(1.167,.109,.044),INK,ENAMEL)


def bypass():
    # Matches the raised outlet on the eastern pump. The low side remains
    # separate from the great gravity falls when the relief supply arrives.
    pipe([(8.199,3.713,-3.461),(8.199,4.319,-3.461),(8.199,4.551,-3.699),
          (8.199,4.551,-6.97),(8.199,4.228,-7.436),(8.199,2.012,-7.436),
          (8.199,1.786,-7.721),(8.199,1.786,-8.585),(7.857,1.786,-9.131),
          (6.569,1.786,-9.131),(6.315,1.526,-9.131),(6.315,1.312,-9.131)],
         .137,PIPE,7,(1,3,6,8,11))
    for z in (-4.68,-6.774):
        rod((8.199,4.551,z),(8.199,.849,z),.132,CEDAR,WOOD)
        rod((8.199,3.72,z),(8.199,4.551,z-.479),.102,GOLD)
        with place((8.2,4.551,z),pitch(pi*.5)):
            stripe(O,.192,.139,GOLD,ALLOY,8)
    stripe((6.315,1.447,-9.131),.149,.119,MINT,BYPASS,8)


def pool():
    # Low pooled water is restricted to the far side of the stone lip.
    cols,rows=31,4
    m=meshes[POOL]
    last=[]
    for i in range(cols+1):
        a=i/cols
        row=[]
        for j in range(rows+1):
            b=j/rows
            p=(-7.186+14.372*a,.596,-9.808+1.034*b)
            row.append(m.vertex(p,Y,WATER,a,b))
        if last:
            m.connect(last,row)
        last=row


def cascade(x,top,at,surface,r,width):
    # Accelerating sheets, narrow side braids and a line of white spray.
    # The bottom terraces use the same lip and discharge into the pool.
    for j in range(5):
        dx=(j-2)*.182*width
        w=width*(.083 if j in (0,4) else .109)
        side=.124+.047*cos(j*3.57)
        m=meshes[RIVER]
        last=[]
        for k in range(6):
            t=k*.2
            p=(x+dx+dx*.141*t,top+(surface-top)*t*t,at+side*t)
            row=[]
            for b in (-1,0,1):
                q=add(p,(b*w*(1.+.22*t),0,.029*(1.-abs(b))))
                n=norm((b*.28,side,2.*(top-surface)*t))
                row.append(m.vertex(q,n,MINT if j==0 else WATER,(j+b*.5)/5.,t))
            if k:
                m.connect(last,row)
            last=row
    for k in range(8):
        t=(k+.5)/8
        radius=(.128+.046*sin(k*2.2))*width
        sphere8((x+(t-.5)*width,surface+.059,at+.123+.045*cos(k*2.1)),radius,radius*.58,
                CLEAR,SPRAY,n=4)
        if k%2==0:
            with data(k*.425,r):
                sphere8((x+(t-.5)*width,surface+.121,at+.165),.041,.069,CREAM,GLINT,n=4)


def main():
    for s in SIDES:
        x=s*2.453
        for j,((z,h),(up,rise)) in enumerate(zip(TIER,TIER[1:])):
            plane([(x-.547,h+.199,up),(x-.547,h+.199,z+.541),
                   (x+.547,h+.199,z+.541),(x+.547,h+.199,up)],Y,WATER,RIVER)
            # Stream begins on the upper lip, above the trough deck.
            cascade(x,rise+.198,up+.536,h+.188,.31,1.064)
        cascade(x,.903,-9.206,.531,.26,1.04)
        plane([(x-.523,6.128,-14.),(x-.523,6.128,-13.259),
               (x+.523,6.128,-13.259),(x+.523,6.128,-14.)],Y,WATER,RIVER)


def relief():
    cascade(6.315,1.358,-9.131,.383,.27,.291)


def build():
    masonry()
    channels()
    bypass()
    pool()
