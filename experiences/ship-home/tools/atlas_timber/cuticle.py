#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake periodic fruit pigment, bloom and lenticel coverage, with no photography."""
from pathlib import Path
import argparse

import numpy as np
from scipy.ndimage import map_coordinates
from grain import arc, smooth, pack

SIZE = 192


def cuticle():
    rng = np.random.default_rng(90_417)
    y, x = np.mgrid[:SIZE, :SIZE] + .5

    def field(nx, ny, across=x):
        knots = rng.uniform(-1., 1., (ny, nx))
        return map_coordinates(knots, [y * ny / SIZE, across * nx / SIZE],
                               order=3, mode="grid-wrap")

    # Ripening fronts follow the growth axis. Shorter striations are
    # embedded within them. They fade to their mean in the mip chain.
    warp = x + 3.3 * field(4, 3) + 1.1 * field(11, 7)
    red = .54 + .29 * field(6, 4) + .19 * field(17, 6, warp) + .08 * field(37, 8, warp)
    wax = .51 + .19 * field(10, 10) + .12 * field(23, 17) + .08 * field(65, 48)
    pores = np.zeros_like(x)
    # Redistribute the pinholes over small cells instead of a random
    # point cloud. Each pale pore sits in a diffuse amber halo.
    for row, col in np.ndindex((14, 14)):
        if rng.random() < .26:
            continue
        cx, cy = (np.array([col, row]) + rng.uniform(.06, .94, 2)) * (SIZE / 14.)
        a, b = arc(x - cx, SIZE), arc(y - cy, SIZE)
        radius = rng.uniform(.66, 1.38)
        d = np.hypot(a, b * rng.uniform(.75, 1.16)) / radius
        amount = (1. - smooth(.18, 1.37, d)) * rng.uniform(.61, 1.)
        pores = np.maximum(pores, amount)
        wax -= .2 * (1. - smooth(.82, 2.54, d))
    data = np.stack((red, wax, pores), axis=-1)
    assert .003 < np.mean(pores) < .04
    return np.uint8(np.rint(np.clip(data, 0., 1.) * 255.))


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("output", type=Path, help="New output folder")
    dst = cli.parse_args().output.resolve()
    dst.mkdir(parents=True, exist_ok=False)
    pixels = cuticle()
    assert pixels.shape == (SIZE, SIZE, 3)
    pack(pixels, dst, "cuticle")


if __name__ == "__main__":
    main()
