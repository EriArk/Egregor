# SPDX-License-Identifier: GPL-3.0-or-later
"""Pier 03 harvest, Y up. Radii and sockets are local to the caller's forge
frame. The grower owns the finish, transform, and (in the garden) sprout.
No random draws: repeated fruit must not change the grain of nearby objects.
"""
from dataclasses import dataclass
from math import cos, pi, sin, tau

import forge as f


@dataclass(frozen=True)
class Profile:
    # From the blossom scar to the stalk. Poles can be recessed into the
    # shoulders. Keep only the named rings for clusters seen across a room.
    foot: float
    rings: tuple
    stalk: float
    coarse: tuple
    lean: float = 0.
    ribs: int = 0
    cleft: float = 0.


PEAR = Profile(-.87, ((-.96,.42),(-.81,.78),(-.54,.96),(-.26,1.),(.04,.86),
                     (.39,.60),(.69,.43),(.94,.32),(1.,.19)), .94, (1,3,6), .19, 3)
APPLE = Profile(-.82, ((-.97,.42),(-.85,.68),(-.55,.88),(-.15,.98),(.26,1.),
                      (.61,.95),(.88,.78),(.99,.49),(.88,.24)), .66, (1,4,7), -.08, 5)
CITRUS = Profile(-.94, ((-.99,.31),(-.79,.68),(-.39,.94),(.05,1.),(.54,.86),
                       (.88,.57),(.97,.28)), .83, (1,3,5), .05, 4)
PLUM = Profile(-1., ((-.89,.56),(-.65,.85),(-.27,1.),(.14,.99),(.61,.83),
                    (.87,.62),(.98,.31)), .84, (1,3,5), -.11, cleft=.112)
APRICOT = Profile(-1., ((-.84,.56),(-.52,.86),(-.15,1.),(.34,.96),(.7,.82),
                       (.96,.55),(.94,.26)), .71, (1,3,5), .08, cleft=.15)
FIG = Profile(-.92, ((-.99,.34),(-.81,.76),(-.54,.96),(-.19,1.),(.22,.87),
                    (.59,.55),(.81,.32),(1.,.19)), 1.04, (1,3,6), .24, 6)
GLASS = Profile(-1., ((-.68,.71),(-.27,.95),(.31,1.),(.76,.69),(.94,.32)),
                .91, (0,2,4))
CHERRY = Profile(-1., ((-.74,.67),(-.28,.96),(.14,1.),(.66,.87),(.98,.49)),
                 .61, (0,2,4), .08, cleft=.084)
CURRANT = Profile(-1., ((-.68,.76),(.02,1.),(.73,.72)), .91, (0,1,2))
HIP = Profile(-.98, ((-.66,.81),(-.17,1.),(.37,.92),(.77,.58),(.89,.43)),
              .86, (0,1,3), -.13, 4)
DROP = Profile(-1., ((-.71,.75),(-.38,1.),(.07,.95),(.47,.68),(.86,.32)),
               1., (1,3), .24)
POD = Profile(-1., ((-.74,.52),(-.28,.87),(.27,1.),(.72,.63)), 1., (0,2,3), .66, 3)
HUSK = Profile(-1., ((-.43,.84),(.41,1.)), .98, (0,1), -.93)


@dataclass
class Skin:
    foot: tuple
    stalk: tuple
    rings: list  # Actual coordinates for piping, pips and other inlays.


def body(form, p, radii, color, mat, sides, *, compact=False, phase=0., blush=None, cut=()):
    """Closed sculpt with two exact attachment points. A cut keeps the back
    hemisphere and turns the outline into a thin rind and rings of flesh.
    """
    rx, h, rz = radii
    mesh = f.meshes[mat]
    rings = [form.rings[j] for j in form.coarse] if compact else form.rings
    line = [(form.foot,0.), *rings, (form.stalk,0.)]
    base = f.rgb(color) if isinstance(color, str) else color
    cheek = f.rgb(blush) if blush else base
    # Offset alternate courses on small fruit so the silhouette has more
    # than five or six directions. Keep the crystal facets and cut edge true.
    twist = .38 if compact and not cut and form is not GLASS else 0.
    rows, colors = [], []
    for i,(y,r) in enumerate(line):
        row, paint = [], []
        # Weight towards the lower cheek, with a bent neck above it.
        offset = form.lean*(.25*(1.+y)**2-.2)
        spin = twist*((len(line)-1)*.5-i+.37*sin(phase))
        for j in range(1 if not r else sides+int(bool(cut))):
            a = pi+pi*j/sides if cut else tau*(j+spin)/sides
            rib = cos(form.ribs*a+.48*y+phase) if form.ribs else 0.
            seam = max(0.,sin(a+.12*y))**24 * form.cleft
            width = r*(1.+.041*rib+.025*sin(2.*a+phase)-seam)
            lift = .031*r*rib*(1. if y>0 else -1.)
            row.append(f.add(p,(rx*(offset+width*cos(a)),h*(y+lift),rz*width*sin(a))))
            warm = max(0.,cos(a-1.11+phase*.36))**2 * r
            tone = .92+.15*y+.048*rib+.033*sin(3.*a+phase)-1.56*seam
            if not r:
                tone = .56 if i==0 else .62
            paint.append(f.shade(f.mix(base,cheek,warm*.74),tone))
        rows.append(row)
        colors.append(paint)

    # Shared poles, no zero-area cap rings. Compute normals after bending
    # and flattening so that light follows the shoulder into the hollow.
    last = []
    for i,row in enumerate(rows):
        ring = []
        for j,q in enumerate(row):
            if len(row)==1:
                normal = f.Y if i else f.scale(f.Y,-1.)
            else:
                before, after = rows[i-1], rows[i+1]
                up = f.sub(after[j%len(after)],before[j%len(before)])
                side = f.sub(row[min(j+1,sides)] if cut else row[(j+1)%sides],
                             row[max(0,j-1)] if cut else row[j-1])
                normal = f.norm(f.cross(up,side))
            ring.append(mesh.vertex(q,normal,colors[i][j],j/sides,i/(len(rows)-1)))
        if len(row)>1 and not cut:
            ring.append(ring[0])
        if last:
            if len(last)==1 or len(ring)==1:
                pole, rim = (last[0],ring) if len(last)==1 else (ring[0],last)
                for j in range(sides):
                    mesh.tri(pole,rim[j],rim[j+1])
            else:
                mesh.connect(last,ring)
        last = ring
    if cut:
        rim = [row[0] for row in rows]+[row[-1] for row in rows[-2:0:-1]]
        last = []
        for scale,ink in cut:
            ring = []
            for j,q in enumerate(rim):
                point = f.madd(f.mix(p,q,scale),f.Z,(1.-scale)*.18*rz)
                ring.append(mesh.vertex(point,f.Z,f.shade(ink,1.+.12*(q[1]-p[1])/h),
                                        j/len(rim),scale))
            ring.append(ring[0])
            if last:
                mesh.connect(last,ring)
            last = ring
        center = mesh.vertex(f.madd(p,f.Z,.18*rz),f.Z,cut[-1][1],.5,0.)
        for j in range(len(rim)):
            mesh.tri(center,last[j],last[j+1])
    return Skin(rows[0][0],rows[-1][0],rows[1:-1])


def twig(start, bend, end, radius, color, mat, *, compact=False):
    """Bent stem. A distant twig tapers into both sockets in six faces."""
    mesh = f.meshes[mat]
    x, axis, z = f.basis(f.sub(end,start))
    if not compact:
        # The last ring is the cut end of a picked stalk. The first ring
        # is buried in the fruit or the parent stem.
        last = []
        for p,d,r,t in ((start,f.sub(bend,start),1.20,0.),(bend,axis,1.,.5),
                        (end,f.sub(end,bend),.67,1.)):
            axis = f.norm(d)
            z = f.norm(f.cross(x,axis))
            x = f.cross(axis,z)
            ring = []
            for j in range(5):
                a = tau*j/5.
                n = f.add(f.scale(x,cos(a)),f.scale(z,sin(a)))
                ring.append(mesh.vertex(f.madd(p,n,radius*r),n,
                                        f.shade(color,.72+.33*t),j/5,t))
            ring.append(ring[0])
            if last:
                mesh.connect(last,ring)
            last = ring
        cut = mesh.vertex(end,axis,f.shade(color,1.32),.5,1.)
        for j in range(5):
            mesh.tri(cut,last[j],last[j+1])
        return
    root = mesh.vertex(start,f.scale(axis,-1.),f.shade(color,.66),0.,0.)
    tip = mesh.vertex(end,axis,color,0.,1.)
    ring = []
    for j in range(3):
        a = tau*j/3
        n = f.add(f.scale(x,cos(a)),f.scale(z,sin(a)))
        ring.append(mesh.vertex(f.madd(bend,n,radius),n,color,j/3,.5))
    for j in range(3):
        mesh.tri(root,ring[j-1],ring[j])
        mesh.tri(tip,ring[j],ring[j-1])


def blade(root, tip, width, color, mat):
    """Short fruit leaf with a bright folded spine and a drooping point."""
    mesh = f.meshes[mat]
    along = f.norm(f.sub(tip,root))
    across = f.norm(f.cross(along,f.Y))
    up = f.cross(across,along)
    last = []
    for t,w,bend in ((0.,0.,0.),(.28,.86,.57),(.56,1.,.72),(.81,.54,.41),(1.,0.,0.)):
        mid = f.madd(f.mix(root,tip,t),up,bend*width)
        mid = f.madd(mid,across,.26*width*w)
        row = []
        for side in ((-1,0,1) if w else (0,)):
            q = f.madd(mid,across,width*side*w)
            q = f.madd(q,up,-width*w*abs(side)*(.34+.27*side*(t-.31)))
            n = f.norm(f.add(f.madd(up,across,.42*side),f.scale(along,t-.53)))
            ink = f.shade(color,(1.15-.23*abs(side)+.09*side)*(.72+.37*t))
            row.append(mesh.vertex(q,n,ink,.5+.5*side,t))
        if last:
            mesh.connect(last if len(last)>1 else last*3,row if w else row*3)
        last = row


def calyx(root, radius, lift, color, mat, lobes=5):
    """Folded sepals grow from one socket. Negative lift hugs the fruit."""
    mesh = f.meshes[mat]
    for j in range(lobes):
        a = tau*j/lobes
        d = (cos(a),0.,sin(a))
        side = f.cross(f.Y,d)
        mid = f.madd(f.madd(root,d,.42*radius),f.Y,.44*lift+.16*radius)
        tip = f.madd(f.madd(root,d,radius*(1.-.1*(j%2))),f.Y,lift)
        n = f.norm(f.madd(f.Y,d,-lift/radius))
        mesh.quad(*[mesh.vertex(pos,n,f.shade(color,tone),u,v) for pos,tone,u,v in (
            (root,.58,.5,0.),(f.madd(mid,side,.21*radius),.98,0.,.45),
            (tip,1.14,.5,1.),(f.madd(mid,side,-.21*radius),.83,1.,.45))])
