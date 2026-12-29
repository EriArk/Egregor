# SPDX-License-Identifier: GPL-3.0-or-later
"""Cross sections of the twelve shops. The working wings recede behind the
fixed counters. A raised attic is closed over the existing flight ceiling.
"""
from dataclasses import dataclass
from bisect import bisect
from framing import *
import lofts
import foundries
import gardens
import studies_hall

TRADES = ("fishery","nursery","mine","council","exchange","lodge",
          "range","loom","research","homes","glass","coolant")


def mirror(half):
    return [(-x,y) for x,y in reversed(half[1:])]+half


def arch(y, rise, n):
    return [(-WIDTH*cos(i*pi/n), y+rise*sin(i*pi/n)) for i in range(n+1)]


def section(craft):
    if craft=="fishery":
        return arch(2.829,2.313,18)
    if craft=="nursery":
        # Tall ridge vents over two broken slopes of glazed sash.
        return mirror([(0,5.92),(.847,5.45),(.91,4.88),(2.528,4.01),(WIDTH,3.126)])
    if craft=="mine":
        return mirror([(0,5.681),(.982,5.681),(1.02,4.727),(2.813,4.727),(WIDTH,3.374)])
    if craft=="council":
        return mirror([(0,5.91),(1.334,5.727),(2.558,5.133),(3.351,4.236),(WIDTH,3.117)])
    if craft=="exchange":
        # Saw-tooth monitors. The steep faces all borrow northern light.
        return [(-WIDTH,3.224),(-1.66,5.134),(-1.534,3.671),
                (.844,5.324),(.967,3.581),(3.416,5.187),(WIDTH,3.153)]
    if craft=="lodge":
        return mirror([(0,6.037),(.618,5.641),(2.553,4.279),(WIDTH,2.977)])
    if craft=="range":
        return mirror([(0,5.088),(2.471,4.556),(WIDTH,3.088)])
    if craft=="loom":
        return mirror([(0,5.736),(.644,4.97),(1.173,4.721),(1.593,4.738),
                       (2.082,4.902),(2.42,4.229),(3.024,3.542),(WIDTH,3.296)])
    if craft=="research":
        return [(-WIDTH,3.33),(-3.137,4.323),(-2.34,4.819),
                (-1.684,4.819),(-1.589,5.537),(1.41,5.537),(WIDTH,3.336)]
    if craft=="homes":
        return arch(2.824,1.586,16)
    if craft=="glass":
        return mirror([(0,6.171),(.91,5.421),(1.926,5.647),(2.742,4.023),
                       (3.413,4.263),(WIDTH,3.027)])
    if craft=="coolant":
        return mirror([(0,4.168),(.468,4.671),(1.156,5.113),(1.832,5.226),
                       (2.478,5.016),(3.147,4.633),(3.546,3.991),(WIDTH,3.213)])
    raise KeyError(craft)


# Back corners of a recess and the two return walls in plan. Depth is
# additional space behind the furniture, never borrowed from the visitor.
BAYS = {
    "bow":[(.00,.0),(.14,.43),(.37,.737),(.63,.737),(.86,.43),(1.,0.)],
    "alcove":[(.00,.0),(.064,.873),(.94,.873),(1.,0.)],
    "splay":[(.00,.0),(.333,.49),(.817,.979),(1.,0.)],
    "chamfer":[(.00,.0),(.24,.615),(.83,.615),(1.,0.)],
    "aisle":[(.00,.0),(.093,1.421),(.741,1.421),(.92,1.186),(1.,0.)],
    "shallow":[(.00,.0),(.53,.321),(1.,0.)]
}


@dataclass(frozen=True)
class Frame:
    left: str
    right: str
    post: str
    cladding: str
    bay: str
    light: str
    glazed: bool = False
    metal: bool = False


STOCK = {
    "fishery":Frame("bow","chamfer",PINE,"286275","186473","a5f3ef",True),
    "nursery":Frame("splay","bow","317968","a0e2c9",SAGE,"d8ffce",True),
    "mine":Frame("alcove","aisle",GUN,"794541","593e38","ffac57",False,True),
    "council":Frame("chamfer","bow",LACQUER,BALTIC,"704139","fbe0a0"),
    "exchange":Frame("aisle","splay",LAGOON,"a15f39",COCOA,"f9eecc",True,True),
    "lodge":Frame("shallow","chamfer",DARK,"98552e","774534","d8e9cb",True),
    "range":Frame("bow","alcove",OAK,"c68948","864929","ffdea0"),
    "loom":Frame("chamfer","splay",WINE,BERRY,"ab524a","ffe0b0"),
    "research":Frame("splay","aisle",LAPIS,"b6cfd6","569da2","bdf7ff",True,True),
    "homes":Frame("alcove","shallow","914321","e09165","ad5438","ffe1a5"),
    "glass":Frame("bow","bow","603e84",LILAC,LAPIS,"edccff",True,True),
    "coolant":Frame("aisle","alcove",STEEL,"2a5e79","1c5f6a","93f3fc",False,True)
}


def interpolate(points,x):
    i = min(len(points)-1,max(1,bisect(points,(x,100.))))
    a,b=points[i-1],points[i]
    return a[1]+(b[1]-a[1])*(x-a[0])/(b[0]-a[0])


class Hall:
    def __init__(self,trade):
        self.trade = trade
        self.frame = STOCK[trade]
        self.profile = section(trade)
        self.post = self.frame.post
        self.mat = ALLOY if self.frame.metal else WOOD
        self.side = {}
        for s,name in [(-1,self.frame.left),(1,self.frame.right)]:
            self.side[s] = [(BAY+(WIDTH-BAY)*x,BACK-d) for x,d in BAYS[name]]
        self.runs = sorted({round(x,7) for x,y in self.profile}
                          |{round(s*x,7) for s in SIDES for x,z in self.side[s]})

    def height(self,x):
        return interpolate(self.profile,x)

    def rear(self,x):
        if abs(x)<=BAY:
            return BACK
        return interpolate(self.side[-1 if x<0 else 1],abs(x))

    def panel(self,index,x,z):
        """Material at a cross-section panel, split at the actual skylights."""
        kind = self.trade
        frame = self.frame
        alt = index%2
        if kind=="nursery":
            if abs(x)<.847:
                return "ffedc1",SKYLIGHT
            return ("d6f8e5" if alt else "acdfdf"),SKYLIGHT
        if kind=="glass":
            return ["9ce5e0","b792ed","ffb375","9dbef5","edaccb"][index%5],SKYLIGHT
        if kind=="loom":
            return [ROSE,BERRY,WINE,"df814a","fed391"][(index+int(z+6))%5],CANVAS
        if kind=="council":
            if abs(x)<1.33 and -2.92<z<2.25:
                return "527eaa",SKYLIGHT
            return ("303f72" if alt else "24345d"),CANVAS
        if kind=="exchange":
            if x< -1.534 and x> -1.66 or .844<x<.967 or x>3.416:
                return frame.light,SKYLIGHT
        if kind=="mine" and .982<abs(x)<1.02:
            return "ffbd72",SKYLIGHT
        if kind=="research" and -1.59<x<1.4:
            return "e2f7fe",SKYLIGHT
        if kind=="lodge" and abs(x)<.618:
            return "ffdca2",SKYLIGHT
        if kind=="fishery" and abs(x)<.68:
            return "bdeffc",SKYLIGHT
        if kind=="coolant" and 1.15<abs(x)<1.84:
            return "a8f0ef",SKYLIGHT
        if kind=="homes":
            return ("e6af77" if alt else "d18b62"),POT
        return shade(frame.cladding,.85 if alt else 1.),(ALLOY if frame.metal else WOOD)

    def ceiling(self):
        # Cut the roof along the same returns as the tall gable. Height
        # follows a continuous profile, including the steep sawtooth panes.
        trusses = [-4.111,-2.738,-1.106,.513,2.197,3.894]
        for a,b in zip(self.runs,self.runs[1:]):
            h,k = self.height(a),self.height(b)
            za,zb = self.rear(a),self.rear(b)
            n = (k-h,a-b,0.)
            index = bisect(self.profile,((a+b)*.5,100.))
            for z in trusses+[4.25]:
                col,mat = self.panel(index,(a+b)*.5,(z+za)*.5)
                leaf_face([(a,h,za),(b,k,zb),(b,k,z),(a,h,z)],n,col,mat)
                za=zb=z
        for z in trusses:
            light = z in (-2.738,.513)
            points = [(x,y-.063,z) for x,y in self.profile]
            w = .091 if light else .167
            bow(points,w,w,self.post,self.mat)
            if not light:
                line=[(x,y-.067,z+.084) for x,y in self.profile]
                pipework(line,.019,GOLD if self.trade!="coolant" else ICE,ALLOY,5)
        for i,(x,y) in enumerate(self.profile[1:-1]):
            if len(self.profile)>=14 and i%2==0:
                continue
            start = self.rear(x)
            beam((x,y-.044,start),(x,y-.044,4.21),.098,.118,
                 self.post,self.mat,.007)
        # Keep the old lamp suspension anchors and globes. Extend the stems
        # from the existing finials until they meet the new roof.
        for z,start in ((-1.51,3.721),(1.164,3.683)):
            top = self.height(0.)
            cyl((0,start,z),(0,top,z),.033,BRASS,ALLOY,8)
            cuff((0,top-.085,z),.114,.169,self.post,self.mat,10)
            for s in SIDES:
                beam((0,start+.037,z),(s*.649,self.height(.649*s)-.044,z),
                     .042,.055,BRASS,ALLOY,0)
        for s in SIDES:
            y = self.height(s*WIDTH)
            high = y>3.56 and self.frame.glazed
            board((s*3.751,(2.704+y)*.5,0),(.08,y-2.66,8.473),
                  self.frame.light if high else self.frame.bay,SKYLIGHT if high else WOOD,0)
            for z in (-3.716,-1.106,2.197,3.871):
                board((s*3.601,(2.729+y)*.5,z),(.185,y-2.66,.191),self.post,self.mat,.018)
                board((s*3.585,2.75,z),(.236,.114,.239),GOLD,ALLOY,.012)
            for h in (y-.071,2.82):
                board((s*3.635,h,0),(.223,.177,8.466),self.post,self.mat,.012)
        # A tall attic over the original porch. Never cover the door, the
        # hanging apron, the exit pictogram or the street-side glazing.
        for (a,h),(b,k) in zip(self.profile,self.profile[1:]):
            leaf_face([(a,2.73,4.221),(b,2.73,4.221),(b,k,4.221),(a,h,4.221)],
                      (0,0,-1),self.frame.bay,WOOD)
        for s in SIDES:
            beam((0,3.872,4.108),(s*3.699,2.749,4.108),.114,.148,TEAK,WOOD,.009)
        for i in range(-5,6):
            x=i*.589
            low = 3.862-abs(x)*.303
            high = self.height(x)
            if high-low>.11:
                board((x,(high+low)*.5,4.15),(.108,high-low,.141),self.post,self.mat,.008)

    def bays(self):
        # An arcade outside the staff tread. The window still belongs to
        # the original mill. The flank returns can now be up to 1.42 m deep.
        for a,b in zip(self.runs,self.runs[1:]):
            za,zb = self.rear(a),self.rear(b)
            ya,yb = self.height(a),self.height(b)
            n=(za-zb,0,b-a)
            wing = abs((a+b)*.5)>BAY
            if wing:
                leaf_face([(a,-.007,za),(b,-.007,zb),(b,-.007,-4.166),(a,-.007,-4.166)],
                          Y,self.frame.bay,WOOD)
            high = self.frame.glazed and wing
            bottom = 1.26 if high else 2.475
            finish = self.mat if wing else PLAIN
            main = self.frame.bay if wing else shade(CREAM,.946)
            leaf_face([(a,-.04,za),(b,-.04,zb),(b,bottom,zb),(a,bottom,za)],n,main,finish)
            glass = high or (self.trade in ("range","homes","coolant") and wing)
            lit = WHITE if high else self.frame.light
            leaf_face([(a,bottom,za),(b,bottom,zb),(b,yb,zb),(a,ya,za)],n,
                      lit if glass else main, (GLASS if high else SKYLIGHT) if glass else finish)
            if wing:
                for h in (bottom,2.787):
                    strip((a,h,za),(b,h,zb),.082,.076,self.post,self.mat)
                strip((a,ya-.076,za),(b,yb-.076,zb),.109,.109,self.post,self.mat)
        for s in SIDES:
            for x,z in self.side[s]:
                top = self.height(x*s)
                board((s*x,top*.5,z+.028),(.133,top,.167),self.post,self.mat,.009)
                for y in (1.311,2.773):
                    board((s*x,y,z+.029),(.146,.093,.194),BRASS,ALLOY,.006)
            # Side panel for the established village pennant and wall light.
            board((s*3.64,2.479,-1.786),(.14,.167,.837),self.post,self.mat,.016)
            board((s*3.588,2.482,-1.786),(.074,.027,.736),GOLD,ALLOY,0)
        # Preserve the worker's compass and sight line. Change the silhouette
        # of the masonry holding the frame, rather than its optical surface.
        board((0,.443,-4.178),(2.44,.898,.108),self.post,self.mat,.014)
        for i in range(7):
            board(((i-3)*.354,.451,-4.101),(.306,.791,.064),WHITE,LOCAL,.012)
        for y in (.12,.818):
            board((0,y,-4.092),(2.487,.074,.107),BRASS,ALLOY,.01)
        x = -.004
        z = -4.026
        path = arc((x,2.09,z),1.174,1.188,24)
        bow(path,.108,.144,self.post,self.mat)
        for s in SIDES:
            strip((s*1.174,.812,z),(s*1.174,2.106,z),.115,.143,self.post,self.mat)
        for i in range(7):
            a = pi*i/6
            peg((1.174*cos(a),2.09+1.188*sin(a),z+.081),.045,GOLD)
        for s in SIDES:
            beam((s*.719,3.096,-4.061),(s*.377,self.height(s*.377)-.035,-4.061),
                 .082,.112,self.post,self.mat,.007)
        if self.trade not in ("mine","homes","exchange","coolant"):
            with place((0,3.82,-4.051)):
                disc(O,.418,self.post,self.mat,.09,24)
                disc((0,0,.019),.36,self.frame.light,SKYLIGHT,.051,24)
                with place((0,0,.026),pitch(pi*.5)):
                    hoop(O,.363,.027,GOLD,ALLOY,24,5)
                windrose((0,0,.061),.29)

    def build(self):
        self.ceiling()
        self.bays()
        builders = {
            "fishery":lofts.boatshed, "range":lofts.hayloft, "loom":lofts.dyeworks,
            "mine":foundries.furnace, "exchange":foundries.dispatch, "coolant":foundries.chiller,
            "nursery":gardens.glasshouse, "lodge":gardens.lodge, "homes":gardens.bakery,
            "council":studies_hall.observatory, "glass":studies_hall.crystal,
            "research":studies_hall.laboratory
        }
        builders[self.trade](self)


def build(trade):
    Hall(trade).build()
