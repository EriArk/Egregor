# SPDX-License-Identifier: GPL-3.0-or-later
"""Fabricate the fixed masonry, moving parts and three interchangeable roofs."""
from functools import partial
import argparse
from bronze import Part
import walks
import arcade
import dial
import skyworks
import raceway


def stock():
    return {
        "court":walks.court,
        "bridge":walks.high_walk,
        "gate":walks.gate,
        "bay":arcade.pier,
        "orchid":partial(arcade.crown,0),
        "vane":partial(arcade.crown,1),
        "wave":partial(arcade.crown,2),
        "pendant":arcade.pendant,
        "bed":dial.bed,
        "wheel":dial.rim_wheel,
        "dial":dial.dial,
        "hand":dial.indicator,
        "fork":dial.notch,
        "pinion":dial.pinion,
        "crank":dial.handle,
        "carriage":dial.carriage,
        "shoe":dial.shoe,
        "brake":dial.brake,
        "gauge":dial.gauge,
        "shutter":dial.shutter,
        "supports":skyworks.supports,
        "outer":partial(skyworks.ring_frame,skyworks.MAJOR,True),
        "inner":partial(skyworks.ring_frame,skyworks.MINOR,False),
        "blue":partial(skyworks.satellite,True),
        "red":partial(skyworks.satellite,False),
        "sun":skyworks.sun,
        "rose":skyworks.rose,
        "corona":skyworks.flare,
        "weir":raceway.weir,
        "sluice":raceway.sluice,
        "paddle":raceway.paddle,
        "pool":raceway.pool,
        "fall":raceway.fall,
    }


if __name__=="__main__":
    cli=argparse.ArgumentParser()
    cli.add_argument("folder")
    cli.add_argument("keys",nargs="*")
    args=cli.parse_args()
    kit=stock()
    keys=set(args.keys or kit.keys())
    if keys-set(kit):
        cli.error("Unknown parts "+str(sorted(keys-set(kit))))
    mount={"court","bridge","gate","bed","supports","weir"}
    if keys & mount:
        keys.update(mount)
    for name,pour in kit.items():
        if name in keys:
            with Part(args.folder,name) as part:
                if name=="court":
                    pour(part)
                else:
                    pour()
