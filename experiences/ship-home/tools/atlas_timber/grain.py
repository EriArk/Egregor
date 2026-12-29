#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Weave a periodic field of cambium, old branch sockets and lenticels."""
from pathlib import Path
import os
import subprocess
import tempfile

import numpy as np
from scipy.ndimage import map_coordinates

WIDTH, HEIGHT = 256, 512
Y, X = np.mgrid[:HEIGHT, :WIDTH] + .5


def smooth(a, b, v):
    f = np.clip((v - a) / (b - a), 0., 1.)
    return f * f * (3. - 2. * f)


def arc(p, radius):
    return (p + radius * .5) % radius - radius * .5


def weave():
    rng = np.random.default_rng(43291)

    def field(xn, yn):
        knots = rng.uniform(-1., 1., (yn, xn))
        return map_coordinates(knots, [Y * yn / HEIGHT, X * xn / WIDTH],
                               order=3, mode='grid-wrap')

    # A rib is deflected around dormant buds. Each side rejoins the
    # original grain above the socket. Wrap in both directions.
    flecks = field(61, 120)
    pith = field(13, 8)
    cut = field(46, 15)
    flow = X + 6.8 * field(5, 5) + 2.6 * field(11, 12) + .95 * cut + .23 * flecks
    rings = np.zeros_like(X)
    shadow = np.zeros_like(X)
    for x, y, width, height, lean in [
            (21, 44, 5, 11, -.17), (136, 121, 8, 12, .16),
            (57, 234, 11, 18, .14), (191, 312, 6, 19, -.1),
            (103, 438, 4, 9, .27), (250, 395, 9, 13, .21)]:
        dy = arc(Y - y, HEIGHT)
        dx = arc(X - x - lean * dy, WIDTH)
        t = np.hypot(dx / width, dy / height)
        flow -= .96 * dx * np.exp(-.51 * t * t)
        r = t + .087 * flecks + .26 * cut
        ridge = np.cos(11. * r) * (1. - smooth(.77, 1.68, r))
        rings += .19 * ridge
        shadow += 1. - smooth(.18, .72, r)
    ridge = flow * 14 / WIDTH + .08 * pith
    split = np.abs(arc(ridge, 1.))
    pocket = .13 + .72 * smooth(-.7, .34, cut)
    scale = .82 + .38 * field(19, 21)
    fracture = (1. - smooth(.014, .145, split * scale)) * pocket
    # The fine cuts end part-way across a scale of outer bark.
    splinter = np.abs(arc(flow * 38 / WIDTH + .11 * cut + .14 * pith, 1.))
    flake = (1. - smooth(.012, .17, splinter)) * smooth(-.24, .46, field(27, 18))
    tooth = field(132, 113)
    plate = np.sin(ridge * np.pi * 2.)
    relief = .57 + .109 * pith + .064 * plate + .083 * field(31, 9)
    relief += rings - .36 * shadow - .46 * fracture - .21 * flake
    relief += .072 * flecks + .039 * tooth
    slope = .5 + 1.5 * (np.roll(relief, -1, axis=1) - np.roll(relief, 1, axis=1))
    # Short horizontal scars remain distinct from the longitudinal cuts.
    pores = np.zeros_like(X)
    for _ in range(125):
        x, y = rng.uniform((0., 0.), (WIDTH, HEIGHT))
        dx, dy = arc(X - x, WIDTH), arc(Y - y, HEIGHT)
        rad = rng.uniform(1., 5.)
        d = (dx / rad) ** 2 + ((dy + .13 * dx + .046 * dx * dx) / 1.2) ** 2
        pores += (1. - smooth(.04, 1.1, d)) * rng.uniform(.54, 1.)
    pigment = .29 + .22 * field(8, 15) + .18 * cut + .09 * tooth + pores
    lanes = np.stack([relief, slope, pigment], axis=-1)
    return np.uint8(np.rint(np.clip(lanes, 0., 1.) * 255.))


def main():
    import argparse
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("output", type=Path, help="New output folder")
    args = cli.parse_args()
    dst = args.output.resolve()
    dst.mkdir(parents=True, exist_ok=False)
    data = weave()
    assert data.shape == (HEIGHT, WIDTH, 3)
    pack(data, dst, "bast")


def pack(data, dst, key):
    with tempfile.TemporaryDirectory(prefix="annual-rings-") as tmp:
        stage = Path(tmp)
        (stage / "project.godot").write_text("config_version=5\n[threading]\nworker_pool/max_threads=1\n")
        (stage / "pack.gd").write_bytes(Path(__file__).with_name("pack.gd").read_bytes())
        (stage / "relief.rgb").write_bytes(data.tobytes())
        env = dict(os.environ, HOME=tmp, XDG_DATA_HOME=tmp, XDG_CONFIG_HOME=tmp, XDG_CACHE_HOME=tmp)
        subprocess.run([os.environ.get("GODOT", "godot"), "--headless", "--audio-driver",
                        "Dummy", "--path", tmp, "--script", "res://pack.gd", "--",
                        str(dst / f"{key}.res"), key], env=env, check=True)


if __name__ == "__main__":
    main()
