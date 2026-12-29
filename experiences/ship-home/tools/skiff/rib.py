# SPDX-License-Identifier: GPL-3.0-or-later
"""Small craft on the Pier 03 forge. Stations run from bow to stern in metres."""
from array import array
from math import cos, sin, pi, tau, copysign
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "pier03" / "wharf"))
import forge as f

# Native vertex alpha stores finish in the low nibble, mechanism in the high.
IRON, BRASS, ENAMEL, GLASS, CERAMIC, STRIPE, LIGHT, LOUNGE = range(8)
DRIVE, BRAKE, SIGNAL, RUBBER, PAD, DEEP, PANE, FOIL = range(8, 16)
DOORS, BRIDGE, TOE, PORT, UPPER, STARBOARD, RUNNING, WORKLIGHT = (k*16 for k in range(1,9))
TURN, TURBINE, SAIL, PROBE, BEACON, SHUTTER = (k*16 for k in range(9,15))
CANOPY, EXHAUST, TRIM_JET, BRAKE_JET = range(240,244)

INK, SEAM, GUN, STEEL, SILVER, SALT = "101928","243147","354861","677d90","9fb9be","ffe8c3"
COPPER, BELL, BRONZE, AMBER = "ce7144","ffc26b","9d5437","ffae42"
WHITE, AQUA, TEAL, BLUE, JADE = "fff5de","86fff1","0b7784","2875ad","14a894"
RED, SCARLET, OCHRE, MOSS = "b53228","ff5237","fa9526","68c673"
VIOLET, LILAC, DEEPSEA, PORTGLASS = "554486","bab5ff","155878","153353"
SIDES = (-1,1)
REVERSE = (0,0,-1)


def ring(center, axis, radius, tube, tone, coat=BRASS, n=20, cuts=5):
    with f.place(center,f.basis(axis)):
        f.hoop(f.O,radius,tube,tone,coat,n,cuts)


def lathe(center, axis, profile, tone, coat=IRON, n=20, caps=True, squash=1.):
    with f.place(center,f.basis(axis)):
        f.turn(f.O,profile,tone,coat,n,caps,sc=(1.,squash))


def disc(center, axis, r, depth, color, coat=IRON, n=14):
    f.cyl(center,f.madd(center,axis,depth),r,color,coat,n)


def studs(center, axis, radius, size, count, tone=BELL, coat=BRASS, phase=.0):
    with f.place(center,f.basis(axis)):
        for j in range(count):
            a = tau*j/count + phase
            p = (radius*cos(a),0,radius*sin(a))
            disc(p,f.Y,size,size*.41,tone,coat,6)


def rail(points, r, color=BELL, coat=BRASS, n=6, closed=False):
    if closed:
        points = list(points)+[points[0]]
    f.tube(points,r,color,coat,n,closed=closed)


def rounded(power,x):
    return copysign(abs(x)**power,x)


def section(frame,n,phase=0.):
    z,w,y,h,power = frame
    return [(w*rounded(power,cos(tau*j/n+phase)),
             y+h*rounded(power,sin(tau*j/n+phase)),z) for j in range(n)]


def loft(frames, tones, coat=ENAMEL, n=24, cap=True, phase=0., hard=False):
    """Sheer line, cambers and section exponents can change independently.
    Each paint break has a hard colour seam, with continuous skin normals.
    """
    pts = [section(row,n,phase) for row in frames]
    normals = []
    for i,row in enumerate(pts):
        fore,aft = pts[max(0,i-1)],pts[min(i+1,len(pts)-1)]
        normals.append([f.norm(f.cross(f.sub(row[(j+1)%n],row[j-1]),f.sub(aft[j],fore[j])))
                        for j in range(n)])
    if isinstance(tones,str):
        tones = [tones]*(len(frames)-1)
    assert len(tones)==len(frames)-1
    for k,tone in enumerate(tones):
        surface, paint = (coat,tone) if isinstance(tone,str) else tone
        m = f.meshes[surface]
        if hard:
            for j in range(n):
                a,b = pts[k][j-1],pts[k][j]
                d,c = pts[k+1][j-1],pts[k+1][j]
                normal = f.norm(f.cross(f.sub(b,a),f.sub(d,a)))
                m.quad(*(m.vertex(p,normal,paint,p[2],v) for p,v in ((a,0),(b,1),(c,1),(d,0))))
            continue
        bands=[]
        for i in (k,k+1):
            row = [m.vertex(p,normals[i][j],paint,p[2],j/n) for j,p in enumerate(pts[i])]
            bands.append(row+[row[0]])
        m.connect(*bands)
    if cap:
        m = f.meshes[IRON]
        for i,axis in ((0,REVERSE),(-1,f.Z)):
            mid = m.vertex((0.,frames[i][2],frames[i][0]),axis,SEAM,.5,.5)
            ring = [m.vertex(p,axis,SEAM,p[0],p[1]) for p in pts[i]]
            for j in range(n):
                m.tri(mid,ring[j-1],ring[j])


def frame_band(frame,thick,tone=BELL,coat=BRASS,n=24,phase=.0):
    rail(section(frame,n,phase),thick,tone,coat,6,True)


def shield(points, color, coat=ENAMEL, thickness=(0,.04,0), edge=STEEL, edge_coat=IRON):
    """Two skins over a boxed edge. Convex points in perimeter order."""
    n = f.norm(f.cross(f.sub(points[1],points[0]),f.sub(points[2],points[1])))
    if f.dot(n,thickness)<0:
        n = f.scale(n,-1.)
    m = f.meshes[coat]
    top = [f.add(p,thickness) for p in points]
    for row,normal in ((points,f.scale(n,-1.)),(top,n)):
        v = [m.vertex(p,normal,color,p[0]+p[1],p[2]) for p in row]
        for j in range(2,len(v)):
            m.tri(v[0],v[j-1],v[j])
    m = f.meshes[edge_coat]
    for j in range(len(points)):
        normal = f.norm(f.cross(f.sub(points[j],points[j-1]),n))
        if f.dot(normal,f.sub(points[j],points[j-2]))<0:
            normal = f.scale(normal,-1)
        quad = [points[j-1],points[j],top[j],top[j-1]]
        m.quad(*(m.vertex(p,normal,edge,p[0],p[2]) for p in quad))


def portlight(p,axis,r,lit=True,frame=BRONZE,group=0,sides=14):
    # Gasket in a rolled bronze rim. A light well sits behind the brass.
    lathe(p,axis,[(-.055,r*.94),(.005,r),(.054,r*.87),(.059,r*.76),(.035,r*.72)],
          frame,group+BRASS,sides)
    # Convex cap with pane-local coordinates, oriented to the cabin floor.
    # The rim sinks into the coaming. The middle catches the visiting light.
    m = f.meshes[group+PANE]
    color = AMBER if lit else "327ea2"
    mid = m.vertex(f.madd(p,axis,.047+.077*r),axis,color,0.,0.)
    tangent = f.norm(f.cross(axis,f.Y))
    edge = []
    for j in range(sides):
        a = j*tau/sides
        u,v = cos(a),sin(a)
        radial = f.add(f.scale(tangent,u),f.scale(f.Y,v))
        pos = f.madd(f.madd(p,axis,.044),radial,.756*r)
        edge.append(m.vertex(pos,f.norm(f.madd(axis,radial,.247)),color,u,v))
    for j in range(sides):
        m.tri(mid,edge[j-1],edge[j])
    ring(f.madd(p,axis,.047),axis,r*.786,.012,SALT,group+CERAMIC,sides,4)


def weld(directory,name,recipe,*args):
    """One indexed native surface per role. Use independent seeded UVs."""
    f.rand.seed("skiff78:"+name)
    pieces = [f.Mesh() for _ in range(16*16)]
    with f.batch(pieces):
        recipe(*args)
    body, veil = f.Mesh(), f.Mesh()
    for tag,m in enumerate(pieces):
        if not m.idx:
            continue
        out = veil if tag>=CANOPY else body
        base = len(out.pos)//3
        out.idx.extend(i+base for i in m.idx)
        out.pos.extend(m.pos)
        for i in range(len(m.pos)//3):
            x,y,z = m.pos[3*i:3*i+3]
            n = f.norm(m.nrm[3*i:3*i+3])
            if f.dot(n,n)<.98:
                raise ValueError((name,tag,"bad normal",(x,y,z)))
            if abs(x)>4.501 or abs(y)>3.001 or abs(z)>6.501:
                raise ValueError((name,tag,"outside pads",(x,y,z)))
            out.nrm.extend(n)
            out.uv.extend(m.uv[2*i:2*i+2])
            if tag//16==TURBINE//16:
                # The engine plane, perpendicular to the +Z exhaust.
                out.uv[-2:] = array("f", (0.,-.16))
            out.col.extend(m.col[4*i:4*i+3])
            out.col.append(tag/255.)
    f.save(directory/(name+".bin"), [[body]])
    if veil.idx:
        f.save(directory/(name+"_glass.bin"), [[veil]])
