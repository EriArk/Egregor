# SPDX-License-Identifier: GPL-3.0-or-later
"""Small salt-tolerant plants in metres. +Z looks inland. Echo Orchard's
indexed mesh tools supply the same normals and winding as the canopy."""
from math import atan2, cos, sin, pi, tau
from forge import (Y, Z, O, add, sub, norm, cross, scale, mix, madd, shade,
                   meshes, tube, ell, turn)

# Alpha is a motion and finish index. All surfaces are opaque.
SILT, BARK, STEM, LEAF, WAX, BUD, HUSK, SUTURE, KERNEL, PUFF = range(10)
POD = (0, .318, 0)
BONE, SUN, AQUA = "fff0c6", "ffc94b", "94ffe5"


def direction(a):
    return (cos(a), 0, sin(a))


def stem(p, a, length, y):
    return madd(madd(p, direction(a), length), Y, y)


def point(p, radius, height, c, slot, bend=O, sides=5):
    """Faceted vesicle with angled shoulders at the attachment."""
    m = meshes[slot]
    upper = m.vertex(add(madd(p,Y,height),bend), Y, shade(c,1.19), .5, 1.)
    lower = m.vertex(sub(madd(p,Y,-height),bend), scale(Y,-1), shade(c,.62), .5, 0.)
    row = []
    for i in range(sides):
        q = direction(i*tau/sides)
        row.append(m.vertex(madd(p,q,radius),norm(madd(q,Y,.16)),c,i/sides,.51))
    for i in range(sides):
        m.tri(upper,row[i-1],row[i])
        m.tri(lower,row[i],row[i-1])


def bead(p, radius, height, c, slot, bend=O, sides=5, shoulder=.46):
    """Two offset latitude rings, from a round pearl to a rush spike."""
    m = meshes[slot]
    axis = add(scale(Y,height),bend)
    tip = m.vertex(add(p,axis),Y,shade(c,1.24),0,0)
    heel = m.vertex(sub(p,axis),scale(Y,-1),shade(c,.49),0,0)
    low, high = [], []
    for i in range(sides):
        a = tau*i/sides
        for row,sign,angle in [(low,-1,a),(high,1,a+pi/sides)]:
            side = direction(angle)
            point = madd(madd(p,axis,sign*shoulder),side,radius*.935)
            normal = norm(madd(side,Y,sign*.61))
            ink = shade(c,(.747 if sign<0 else 1.05)+.084*cos(2*angle))
            row.append(m.vertex(point,normal,ink,0,0))
    for i in range(sides):
        j = (i+1)%sides
        m.tri(heel,low[i],low[j])
        m.tri(low[i],high[i],low[j])
        m.tri(high[i],low[j],high[j])
        m.tri(tip,high[i],high[j])


def ribbon(path, widths, hue, side, slot=LEAF, fold=.27, twist=.25):
    """Each two-sided blade has an articulated centre rib, darker heel
    and pale cut edge. Width is measured on one side of the midrib."""
    m = meshes[slot]
    prev = []
    for i, (p,r) in enumerate(zip(path,widths)):
        u = i/(len(path)-1)
        v = norm(sub(path[min(i+1,len(path)-1)],path[max(i-1,0)]))
        axis = norm(madd(side,Y,twist*(2*u-1)))
        front = norm(cross(v,axis))
        if front[1] < 0:
            front = scale(front,-1)
        row = []
        for j in (-1,0,1):
            at = madd(p,axis,j*r)
            if j:
                at = madd(at,front,-r*fold)
            ink = shade(hue,(.63+.51*u)*(1.15 if j==0 else .99 if j==1 else .79))
            row.append(m.vertex(at,norm(madd(front,axis,j*fold)),ink,(1+j)*.5,u))
        if prev:
            m.connect(prev,row)
        prev = row


def frond(p, a, reach, height, arch, width, ink, slot=LEAF,
          profile=(.17,.78,1.,.61,.016), curve=.12):
    """A crook with a broad knee, bending in the local tidal current."""
    side = direction(a+pi*.5)
    path = []
    for i in range(len(profile)):
        t = i/(len(profile)-1)
        tip = stem(p,a,reach*t,height*t+arch*sin(t*pi))
        path.append(madd(tip,side,curve*reach*sin(t*pi)))
    ribbon(path,[width*w for w in profile],ink,side,slot,twist=curve*1.6)
    return path


def sand(bark, slough, small):
    """A dark damp root mat with the cord ends planted under the plane."""
    n = 9 if small else 12
    m = meshes[SILT]
    centre = m.vertex((0,.018,0),Y,shade(bark,.58),.5,.5)
    edge, lip = [], []
    for i in range(n):
        a = i*tau/n
        width = (.142 if small else .174)+.039*cos(i*2.612)
        p = stem(O,a,width,.012+.006*sin(i*3.7))
        q = stem(O,a+.038,width+.045,-.009)
        edge.append(m.vertex(p,Y,shade(bark,.78+.201*sin(i*1.349)),p[0]+.5,p[2]+.5))
        lip.append(m.vertex(q,Y,shade(bark,1.18+.26*cos(i*1.31)),q[0]+.5,q[2]+.5))
    for i in range(n):
        m.tri(centre,edge[i],edge[i-1])
        m.quad(edge[i],lip[i],lip[i-1],edge[i-1])
    for i in range(3 if small else 5):
        a = 2.4*i+.196
        p = stem(O,a,.102,.043)
        q = stem(p,a+.86,.086,-.018)
        tip = stem(q,a-.05,.064 if small else .098,-.047)
        tube([(0,.003,0),p,q,tip],[.033,.023,.014,.007],shade(bark,1.32),BARK,3)
        if i in (0,2):
            tube([p,stem(p,a-.81,.141,-.064)],[.014,.004],slough,BARK,3)


def coil(husk, pith):
    """A flattened paired whorl with a rolled, two-colour raised suture.
    Both faces are readable, from the water and from the dry shoulder."""
    ell(POD,(.109,.103,.058),husk,HUSK,12,5,.34)
    # Corrugated growth lines between turns of the suture.
    shell = meshes[HUSK]
    for i in range(len(shell.pos)//3):
        x,y,z = sub(shell.pos[i*3:i*3+3],POD)
        rib = cos(11*atan2(y,x)+2.2*abs(z)/.058)
        for k in range(3):
            j = i*4+k
            shell.col[j] = min(1.,shell.col[j]*(1.+.116*rib))
    for side in (-1,1):
        face = scale(Z,side)
        m = meshes[SUTURE]
        last = []
        for i in range(23):
            t = i/22
            a = side*(pi*.13+t*tau*1.39)
            radial = (cos(a),sin(a),0)
            r = .012+.086*t**1.13
            q = madd(POD,radial,r)
            thick = (.007+.008*t)*(1.-.82*max(0.,(t-.92)/.08))
            row = []
            for edge in (-1,0,1):
                rim = madd(q,radial,edge*thick)
                x,y,_ = sub(rim,POD)
                f = max(0.,1.-(x/.109)**2-(y/.103)**2)**.5
                v = madd(rim,face,.058*f+(.012 if edge==0 else .004))
                normal = norm(madd(face,radial,.72*edge+t*.51))
                tint = (pith,BONE,shade(husk,.676))[edge+1]
                row.append(m.vertex(v,normal,tint,t,.5+.5*edge))
            if last:
                m.connect(last,row)
            last = row
        bead(madd(POD,face,.069),.019,.018,AQUA,KERNEL)
    # Scalloped oxidised rim, broken by a small luminous seam at the lip.
    for j in range(5):
        a = j*1.002+.181
        q = add(POD,(.103*cos(a),.097*sin(a),.0))
        point(q,.019,.017,pith if j in (1,4) else husk,HUSK,sides=4)


def fruit(bark, leaf, husk, pith):
    tube([(0,-.024,0),(.027,.077,-.015),(-.013,.142,.004),(0,.221,0)],
         [.034,.024,.018,.022],bark,BARK,6)
    # The cup stays on the stem when the whorl has been picked.
    turn((0,.19,0),[(0,.018),(.018,.046),(.032,.057)],leaf,STEM,7)
    for i in range(3):
        a = i*tau/3-.429
        frond((0,.204,0),a,.098,.059,.016,.028,leaf,WAX,(.42,1.,.038))
    coil(husk,pith)
    # Each loose tuft has a rigid seed and two folded flights. All
    # vertices of one seed receive one UV phase, also used by the shader.
    m = meshes[PUFF]
    for i in range(3):
        start = len(m.uv)
        point(POD,.008,.014,SUN,PUFF,sides=4)
        for side in (-1,1):
            a = .341 if side>0 else pi+.341
            root = m.vertex(POD,Y,SUN,.0,.0)
            tip = m.vertex(stem(POD,a,.029,.022),Y,BONE,.0,1.)
            for sign in (-1,1):
                v = stem(stem(POD,a,.017,.008),a+sign*pi*.5,.008,0.)
                m.tri(root,m.vertex(v,Y,BONE,.0,.5),tip)
        for k in range(start,len(m.uv),2):
            m.uv[k] = (i+.5)/3.


def floodwood(wood, fresh, dark, bud):
    """Interlaced remnants of a wave-bent root fan. One split cambium
    strip and two branchlets return through the soil on either side."""
    tube([(-.237,.0,-.016),(-.091,.043,.011),(.094,.037,-.024),(.226,.012,.033)],
         [.017,.045,.033,.021],wood,BARK,5)
    tube([(-.15,.057,.016),(-.091,.082,.011),(.091,.066,-.024)],.009,fresh,BARK,4)
    for i in range(3):
        a = (i*.113-.117,.042,.006)
        s = 1 if i%2 else -1
        q = madd(a,Z,s*.119)
        tip = (a[0]+.064,-.019,s*.214)
        tube([a,q,tip],[.022,.016,.008],dark,BARK,4)
    point((.161,.057,.01),.029,.043,bud,WAX,sides=4)
