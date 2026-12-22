# SPDX-License-Identifier: GPL-3.0-or-later
"""Wayfarer joinery. Metres in deck coordinates, +Z towards the stern."""
from math import atan2, radians, copysign, exp, acos
from foundry import *  # noqa: F403

DEEP, SEAL, INK = '17303a', '101820', '242f33'
PETROL, TEAL, SEA = '18505a', '256467', '54847c'
EDGE, NICKEL, COPPER = 'c59b64', 'aab8b9', 'a76747'
WOODGRAIN, BURL = '85543c', '5c3528'
CHALK, IVORY, CANE = 'd3cbbc', 'f5edda', 'b79b77'
WARM, MILK, CYAN = 'ffd698', 'fff6dd', '7fe7d5'
HIDE, TAN = '703e2e', 'a15f3e'


def face(p, size, c, mat=ENAMEL, r=.033, bevel=.004, n=4):
    with place(p, pitch(pi/2)):
        rounded(O, (size[0], size[2], size[1]), c, mat, r, bevel, n)


def outline(w, h, r, z=0., n=6):
    """Closed rounded rectangle, in XY. Starts on right edge."""
    x, y = w*.5-r, h*.5-r
    return [(a*x+r*cos(t), b*y+r*sin(t), z)
            for k, (a,b) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1)))
            for t in ((k+i/n)*pi*.5 for i in range(n+1))]


def bead(p, w, h, r, wire, c, mat=ALLOY, n=5):
    with place(p):
        rim = outline(w,h,r,0.,n)
        tube(rim+[rim[0]],wire,c,mat,6,closed=True)


def stud(x,y,z,r=.011,c=NICKEL,slot=True):
    with place((x,y,z), pitch(pi/2)):
        turn(O,[(0,r),(.24*r,.92*r),(.40*r,.73*r)],c,ALLOY,8)
        if slot:
            with place((0,.39*r,0),yaw(rr(-.85,.85))):
                box(O,(r*.9,r*.056,r*.18),SEAL,PLAIN,0)


def bezel(p, w, h, r, c, mat=ENAMEL):
    with place(p):
        face(O,(w,h,.041),SEAL,ENAMEL,r,.006)
        face((0,0,.018),(w-.011,h-.011,.041),c,mat,r-.005,.008)
        bead((0,0,.038),w-.046,h-.046,r-.021,.005,EDGE)


def grille(p,w,h,rows,colour=DEEP):
    """Thin louvres sunk into a brushed recess."""
    with place(p):
        face(O,(w,h,.023),SEAL,PLAIN,min(h*.31,.037))
        bead((0,0,.012),w,h,min(h*.31,.037),.006,NICKEL)
        for i in range(rows):
            y=h*.39*(1-2*i/max(1,rows-1))
            with place((0,y,.016),pitch(-.37)):
                box(O,(w-.042,.36*h/rows,.021),colour,ENAMEL,.003)
                box((0,.08*h/rows,.009),(w-.06,.09*h/rows,.004),NICKEL,ALLOY,0)


def lamp(p, w=.18,h=.24):
    """Oval bulkhead light behind curved safety bars, local +Z into the cabin."""
    with place(p):
        face((0,0,.016),(w*1.21,h*1.23,.055),INK,ENAMEL,w*.49)
        face((0,0,.048),(w*1.08,h*1.1,.038),COPPER,ALLOY,w*.46)
        face((0,0,.067),(w,h,.033),SEAL,ENAMEL,w*.43)
        ell((0,0,.077),(w*.403,h*.44,w*.38),WARM,LIGHT,20,12)
        for i in (-.56,0,.56):
            tube([(w*.474*cos(t),i*h*.42,.074+w*(.32 if i else .425)*sin(t))
                  for t in (pi*j/12 for j in range(13))],.005,EDGE,N=6)
        tube([(0,h*.47*cos(t),.078+w*.401*sin(t)) for t in (pi*j/14 for j in range(15))],.005,EDGE)
        for s in [-1,1]:
            stud(0,s*h*.548,.046,.011)


def cord(p,w,h,r,t,c,mat=ALLOY,n=5):
    """Piping on a horizontal pad, /w/ along X and /h/ fore and aft."""
    with place(p,pitch(pi/2)):
        bead(O,w,h,r,t,c,mat,n)


def detail_strip(path,tone,wire=.0013,period=.014,ratio=.62):
    """Raised thread. The return stitch is hidden within the upholstery."""
    carry=0
    for a,b in zip(path,path[1:]):
        span=length(sub(b,a))
        if span<.00001:continue
        t=carry
        while t<span:
            c,d=t/span,min(1.,(t+period*ratio)/span)
            cyl(mix(a,b,c),mix(a,b,d),wire,tone,CORD,4)
            t+=period
        carry=t-span


def stitch(p,w,h,r,c,t=.00145,step=.015):
    rim=outline(w,h,r,0.,9)
    with place(p):
        detail_strip(rim+[rim[0]],c,t,step)


def pad(p,d,c,texture=FLOOR,soft=.5,width=14,rows=16):
    """Crowned leather or cloth cushion. Rounded corners, compressed
    side seam and some looseness in the cover near the rolled edge."""
    rx,ry,rz=scale(d,.5)
    m=meshes[texture]
    def signed(a,ex):
        return copysign(abs(a)**ex,a)
    def shape(a,b):
        r=signed(cos(b),.46)
        rib=.972+.029*smooth(0,.16,abs(b))
        x=rx*signed(cos(a),.49)*r*rib
        y=ry*signed(sin(b),.54)
        z=rz*signed(sin(a),.49)*r*rib
        wrinkled=exp(-8.*(b-.37)**2.)
        y+=ry*soft*wrinkled*(.062*sin(31*a)+.047*sin(47*a+sin(6*b)))
        return (x,y,z)
    with place(p):
        last=[]
        for j in range(rows+1):
            b=pi*(j/rows-.5)
            line=[]
            for k in range(width*4+1):
                a=tau*k/(4*width)
                x,y,z=shape(a,b)
                if 0<j<rows:
                    dx=sub(shape(a+.02,b),shape(a-.02,b))
                    dy=sub(shape(a,b+.022),shape(a,b-.022))
                    normal=norm(cross(dy,dx))
                else:normal=(0,copysign(1,b),0)
                crease=.81+.19*smooth(0,.2,abs(b))
                line.append(m.vertex((x,y,z),normal,shade(c,crease),x+y*.39,z+y*.61))
            if last:m.connect(last,line)
            last=line
        return [shape(tau*k/(4*width),.16) for k in range(width*4+1)]


def badge(p,w,h,c=EDGE):
    """Wayfarer's open compass rose on the rear hub."""
    with place(p):
        for x,y in ((0,1),(0,-1),(1,0),(-1,0)):
            tube([(x*w*.12-y*w*.08,y*h*.12+x*h*.08,0),
                  (x*w*.47,y*h*.47,0),
                  (x*w*.12+y*w*.08,y*h*.12-x*h*.08,0)],min(h,w)*.024,c,ALLOY,5)
        with place(O,pitch(pi/2)):
            hoop(O,w*.319,w*.019,c,ALLOY,28)
            cyl(O,(0,.004,0),w*.086,c,ALLOY,16)


def facing(w,h,r,z,c,mat=ENAMEL,m=18,n=18):
    """Front insert rasterized as short quads rather than a sparse fan.
    This gives the ray baker real samples near both rounded jambs."""
    v=meshes[mat]
    last=[]
    for j in range(m+1):
        y=h*(j/m-.5)
        cap=max(0.,abs(y)-h*.5+r)
        extent=w*.5-r+sqrt(max(0.,r*r-cap*cap))
        line=[v.vertex((x,y,z),Z,c,x*.81,y*1.46)
              for x in (extent*(2*k/n-1) for k in range(n+1))]
        if last:v.connect(last,line)
        last=line
