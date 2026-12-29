# SPDX-License-Identifier: GPL-3.0-or-later
"""Original 3.2 m tide mark. python3 -B tools/atlas_strand/sediment.py NEW.rgb
Run pack.gd with the absolute path of NEW.rgb and the output .res path.
Three *linear* channels. Red is raked sand, green the signed response
of embedded material (including contact), blue the worn stone mask.
"""
from pathlib import Path
import math
import sys
import numpy as np
from scipy.ndimage import gaussian_filter

SIDE = 512
rand = np.random.default_rng(6713050)
y, x = np.indices((SIDE, SIDE))
uniform = rand.uniform


def field(sigma):
    plane = gaussian_filter(rand.normal(size=x.shape), sigma, mode="wrap")
    return plane / plane.std()


def ease(lo, hi, z):
    t = np.clip((z - lo) / (hi - lo), 0., 1.)
    return t * t * (3 - 2 * t)


# Unsynchronised fans of tidal ripples merge and split in the shallows.
# Fade off before the crests pinch each other at a reversal.
fine = field(.67)
broken = field(16)
lee = field(34)
s = 2 * math.pi / SIDE
axis = s * (x * 5 + y * 27) + 1.6 * lee + .49 * broken + .05 * field(3)
combs = np.sin(axis + .54 * np.sin(axis))
ripples = -.08 * combs * ease(-.87, .48, broken + .3 * lee)
sand = .5 + ripples + .083 * fine + .044 * field(2) + .023 * field(10)
tile = np.zeros_like(sand)
tone = np.zeros_like(sand)
bed = field(18) + .41 * field(7)


def leave_chip(a, b, radius, twist, pale):
    # Distance to a warped superellipse. A rounded upper face and crescent of
    # displaced sand sit on opposite sides; there is no polygonal cell wall.
    half = math.ceil(1.67 * radius + 1.)
    i = np.arange(a - half, a + half + 1)
    j = np.arange(b - half, b + half + 1)
    cut = np.ix_(j % SIDE, i % SIDE)
    dx, dy = np.meshgrid(i - a + uniform(-.5, .5), j - b + uniform(-.5, .5))
    co, si = math.cos(twist), math.sin(twist)
    u = (co * dx + si * dy) / radius
    v = (-si * dx + co * dy) / (radius * uniform(.43, .84))
    e = uniform(1.7, 2.83)
    arg = np.arctan2(v, u)
    r = np.power(abs(u)**e + abs(v)**e, 1 / e)
    r *= 1 + .085 * np.sin(arg * 3 + twist) + .06 * np.cos(arg * 5. - .7)
    r += .024 * fine[cut]
    width = min(.39, .08 + .52 / radius)
    mask = 1 - ease(1. - width, 1. + width, r)
    shade = (dx * -.56 + dy * -.62) / radius
    # Hard pale flakes of nacre versus worn slate. Variable wash makes each
    # stone partly buried. A broad contact pool survives the first mip.
    if pale:
        stripe = .09 * np.cos(13 * r + .7 * u)
        light = .25 + stripe + .16 * shade
    else:
        light = uniform(-.16, .11) + .21 * shade + .083 * (1 - r)
    ao = (1 - ease(.82, 1.53 + width, r)) * (.21 - .083 * shade)
    current = tone[cut]
    life = uniform(.65, 1.)
    tone[cut] = current + life * (mask * (light - current) - (1 - mask) * ao)
    tile[cut] = np.maximum(tile[cut], mask * life)


# Shingle in small seams. Long axes tend to follow an old wave front.
for _ in range(2230):
    a, b = rand.integers(0, SIDE, 2)
    if bed[b, a] + uniform(-.9, 1.3) < -.28:
        continue
    radius = 1.18 + uniform()**2.57 * 9.8
    leave_chip(a, b, radius, .39 * broken[b, a] + uniform(-1., 1.), uniform() < .14)

# Shorter, less regular tails behind stones as the wash recedes.
for _ in range(3600):
    a, b = rand.integers(0, SIDE, 2)
    if bed[b, a] < .33 or tile[b, a] > .2:
        continue
    leave_chip(a, b, uniform(.71, 2.3), uniform(-3., 3.), uniform() < .22)

rgb = np.stack((sand, tone + .5, tile), axis=-1)
assert np.isfinite(rgb).all() and .12 < tile.mean() < .49
with Path(sys.argv[1]).open("xb") as out:
    out.write(np.uint8(np.clip(rgb * 255 + .5, 0, 255)).tobytes())
print("Tide mark", SIDE, "mean", rgb.mean(axis=(0, 1)), "sd", rgb.std(axis=(0, 1)))
