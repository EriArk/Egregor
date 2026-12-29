# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline garden castings. Optional section or part names after output path."""
import sys
from ware import Path, pack, BIOMES, STYLES


def pieces(section):
    if section=="plants":
        from espalier import grove, cutting, seedling
        for kind in BIOMES:
            yield "grove_"+kind,grove,kind
            yield "parent_"+kind,cutting,kind
            yield "start_"+kind,seedling,kind
    elif section=="shop":
        from cabinet import bench, sachet
        from trellis import frame, ornament
        yield "bench",bench
        for style in STYLES:
            yield "frame_"+style,frame,style
            yield "packet_"+style,sachet,style
        for craft in ("press","wick","filter"):
            yield "wall_"+craft,ornament,craft
    elif section=="dew":
        from cloche import engine, glass, drops
        yield "engine",engine
        yield "bell_glass",glass
        yield "rain_glass",drops


if __name__=="__main__":
    destination=Path(sys.argv[1])
    requested=set(sys.argv[2:])
    groups=("plants","shop","dew")
    for section in groups:
        if requested and requested.issubset(groups) and section not in requested:
            continue
        for key,build,*args in pieces(section):
            if not requested or section in requested or key in requested:
                print("FORM",key,flush=True)
                pack(destination,key,build,*args)
