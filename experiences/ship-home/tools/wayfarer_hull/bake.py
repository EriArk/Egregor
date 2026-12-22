# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake in native coordinates. Nose -Z, stern +Z, +Y up."""

import sys

import bridge
import engines
import lock
import pilot
import shell
from common import save_collision, scatter_cards, write_optics, write_surfaces
from foundry import part


def main(target, boundary, optics):
    with open(optics, "wb") as tracing:
        for label, module in [("shell", shell), ("canopy", bridge), ("nacelles", engines)]:
            with part(target, "wayfarer_hull/" + label):
                module.build()
                write_surfaces(tracing)
        with part(target, "wayfarer_hull/tunnel"):
            lock.fascia()
            lock.tunnel()
            write_surfaces(tracing)
        write_optics(tracing)
    with part(target, "wayfarer_hull/_optics"):
        scatter_cards()
    with part(target, "wayfarer_hull/_reply"):
        shell.reply()
    with part(target, "wayfarer_hull/_emitter"):
        shell.emitter()
    with part(target, "wayfarer_hull/_bulkhead"):
        lock.bulkhead()
    for s, name in [(-1, "port"), (1, "starboard")]:
        with part(target, "wayfarer_hull/_" + name):
            lock.door(s)
    for i in range(3):
        with part(target, "wayfarer_hull/_leaf" + str(i)):
            lock.ramp(i)
    with part(target, "wayfarer_hull/_pilot"):
        pilot.build()
    save_collision(boundary)


if __name__ == "__main__":
    main(*sys.argv[1:])
