# SPDX-License-Identifier: GPL-3.0-or-later
"""The inlaid service floor and a wraparound map for the planet and its moons."""
import math as m
from random import Random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import map_coordinates


def mosaic(path):
    # The drawing coordinates are the same x,z metres as scene.gd.
    rng = Random(747502)
    n = 2048
    scale = n/22
    image = Image.new("RGB", (n, n), "#233443")
    d = ImageDraw.Draw(image)
    sh = Image.new("L", (n, n), 255)
    shadow = ImageDraw.Draw(sh)

    def point(x, y):
        return round(n/2+x*n/21.2), round(n/2+y*scale)

    def box(x, y, w, h):
        return (*point(x-w/2, y-h/2), *point(x+w/2, y+h/2))

    def line(p, c, w):
        d.line([point(*a) for a in p], c, max(1, round(w*scale)), "curve")

    def disk(x, y, r, c, w=0):
        if w:
            d.ellipse(box(x,y,2*r,2*r), None, c, max(1,round(w*scale)))
        else:
            d.ellipse(box(x,y,2*r,2*r), c)

    def polygon(p, color):
        d.polygon([point(*a) for a in p], color)

    for i in range(-6, 7):
        for j in range(-8, 9):
            x = 1.72*i
            z = 1.38*j-.23
            ind = rng.choice(["#637988","#667889","#707f8a","#637888"])
            if abs(i) in (3,4):
                ind = rng.choice(["#a36950", "#ad7253", "#a66b49"])
            if abs(i)>4 or abs(j)>6:
                ind = rng.choice(["#38616c", "#3d6168", "#3f5d6a"])
            d.rounded_rectangle(box(x,z,1.704,1.361), 7, ind, "#334459", 2)
            d.rounded_rectangle(box(x,z,1.64,1.29), 6, None, "#b89978", 1)
            for side in (-1,1):
                for k in (-1,1):
                    disk(x+side*.74,z+k*.55,.035,"#343645")
                    disk(x+side*.74,z+k*.55-.009,.019,"#c5b499")
            if abs(i)==4:
                line([(x-.61,z+.27),(x-.61,z+.47),(x-.1,z+.47)],"#f4c27e",.025)
    brass, ink, pearl, sea = "#dfa365", "#203449", "#ffe5a5", "#328087"
    for side in (-1,1):
        for x in (.99, 1.12, 8.46, 9.91):
            line([(side*x,-11),(side*x,11)], ink, .092)
            line([(side*x,-11),(side*x,11)], brass, .048)
        for z in (-9.81,8.96):
            line([(0,z),(side*10.34,z)], ink,.132)
            line([(0,z),(side*10.34,z)], pearl,.03)
        for j in range(-6,7):
            z = j*1.38-.23
            disk(side*1.056,z,.112,ink)
            disk(side*1.056,z,.072,brass)
            disk(side*1.056,z,.033,pearl)
        for z in (-9.45,8.4):
            for j in range(12):
                x = side*(j*.6+1.62)
                polygon([(x,z-.147),(x+.29,z),(x,z+.147),(x-.29,z)],brass)
                disk(x,z,.082,ink)
    # Inlaid meridian with repair spur and five pearl survey marks.
    for pts in [[(-4.9,-.45),(-2.35,-.45),(0,1.41),(2.35,-.45),(4.9,-.45)],
                [(0,-8.45),(0,7.1)]]:
        for c,w in [(ink,.21),(brass,.135),(ink,.083),("#67c6be",.039)]:
            line(pts,c,w)
    for r,c,w in [(2.79,ink,.063),(2.694,brass,.035),(2.57,ink,0),(2.46,sea,0),
                  (2.34,brass,.056),(2.15,ink,0),(2.1,brass,.022),(1.49,sea,0)]:
        disk(0,1.41,r,c,w)
    for i in range(80):
        a=i*m.tau/80
        def ray(r,offset=0):
            return r*m.cos(a+offset), 1.41+r*m.sin(a+offset)
        line([ray(2.43),ray(2.20 if i%5==0 else 2.30)],pearl if i%5==0 else ink,.03)
        if i%5==0:
            tip=2.04 if i%10==0 else 1.45
            for j,c in [(1,pearl),(-1,brass)]:
                polygon([ray(.2),ray(.83,.19*j),ray(tip)], c)
        if i%16==0:
            x,z=ray(2.581)
            disk(x,z,.124,ink)
            disk(x,z,.080,pearl)
    for r,c in [(.66,ink),(.59,brass),(.54,sea),(.43,ink)]:
        disk(0,1.41,r,c)
    line([(.128*m.sin(i*.31),1.05+.72*i/20) for i in range(21)],pearl,.072)
    for x,z,a in [(0,7,m.pi),(-5.2,-.45,-1.12),(5.2,-.45,1.12),(0,-8.45,0)]:
        for r,c in [(.96,ink),(.91,brass),(.873,sea),(.694,ink),(.625,"#425469")]:
            disk(x,z,r,c)
        for j in range(32):
            t=j*m.tau/32
            disk(x+.78*m.sin(t),z-.78*m.cos(t),.046 if j%2 else .029,pearl)
        for j,c in [(-1,brass),(1,pearl)]:
            polygon([(x+p*m.cos(a)+v*m.sin(a),z+p*m.sin(a)-v*m.cos(a))
                     for p,v in [(0,-.06),(.38*j,-.25),(0,.45)]],c)
    for sign in (-1,1):
        for x,z,r in [(5.68,-6.62,1.),(9.43,4.81,.88),(3.,8.34,1.),(8.76,-8.94,1.)]:
            shadow.ellipse(box(x*sign,z,2*r,1.77*r),77)
        shadow.ellipse(box(7.71*sign,-1.62,4.22,5.41),54)
        shadow.rectangle(box(10.45*sign,0,.71,22),119)
        shadow.rectangle(box(0,10.78*sign,21.2,.64),112)
        shadow.rectangle(box(6.67*sign,8.39,7.28,.59),103)
    shadow.ellipse(box(6.91,-1.274,.96,.70),28)
    for x,z in [(6.91,-1.129),(6.91,-1.438)]:
        shadow.ellipse(box(x,z,.41,.23),3)
    flat = image.resize((1024,1024),Image.Resampling.LANCZOS)
    shade = sh.resize((1024,1024))
    value = np.asarray(flat,dtype=np.float32)
    value *= np.stack([np.asarray(shade.filter(ImageFilter.GaussianBlur(r)),dtype=np.float32)
                       for r in [3.,11.,35.]]).mean(axis=0)[:,:,None]/255
    # Tight contact at the boots sits on top of the soft roof shadow.
    occlusion = Image.new("L", (n,n),255)
    shoe = ImageDraw.Draw(occlusion)
    for x,z in [(6.97,-1.239),(6.87,-1.471)]:
        shoe.ellipse(box(x,z,.34,.169),92)
    value *= np.asarray(occlusion.resize(flat.size).filter(ImageFilter.GaussianBlur(2.)), dtype=np.float32)[:,:,None]/255.
    np.clip(value+.5,0,255).astype('u1').tofile(path/"mosaic.rgb")


def estuary(path):
    """Low tide contours, wind and broken cloud. All three fields wrap at longitude zero."""
    rng = np.random.default_rng(750827)
    v,u = np.mgrid[0:384,0:768].astype('f4')/np.array([384.,768.],dtype='f4')[:,None,None]

    def field(f, a=v, b=u, stretch=1):
        g=rng.normal(size=(f*stretch, 2*f)).astype('f4')
        return map_coordinates(g,[a*g.shape[0],b*g.shape[1]],order=3,mode='grid-wrap')

    a = v+.029*field(6)
    b = u+.018*field(7)
    h = sum(gain*field(f,a,b) for f,gain in [(4,.78),(9,.51),(17,.26),(35,.17),(72,.096),(155,.06)])
    land = .46+.20*h+.053*np.sin(42*h)
    curl = .035*field(7)+.046*np.sin(v*28)
    cloud = field(6,v+curl,u,3)*.68+field(16,v+curl,u,3)*.41+field(38,a,u,2)*.34+field(103)*.175
    glint = np.clip(.56+field(123)*.12+np.gradient(h,axis=1)*.31-np.gradient(h,axis=0)*.23,0,1)
    plate = np.stack([land,.38+.295*cloud,glint],axis=2)
    np.clip(plate*255+.5,0,255).astype('u1').tofile(path/"estuary.rgb")
