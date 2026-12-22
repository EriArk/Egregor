#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Author the permanent pieces of the pad, passenger terminal and freight siding."""
import sys

sys.dont_write_bytecode = True

from foundry import part
from outer.apron import apron, cold_frame
from outer.portal import portal
from outer.pilot_house import pilot_house
from outer.observatory import field, telescope_fork, telescope_tube
from outer.watch import watch, watch_shell
from outer.siding import siding


def build(out):
    with part(out, "outer/apron"):
        apron()
    with part(out, "outer/keel"):
        cold_frame()
    with part(out, "outer/portal"):
        portal()
    with part(out, "outer/house"):
        pilot_house()
        watch_shell()
    with part(out, "outer/watch"):
        watch()
    with part(out, "outer/siding"):
        siding()
    with part(out, "outer/_tube"):
        telescope_tube()
    with part(out, "outer/_fork"):
        telescope_fork()
    for i in range(3):
        with part(out, f"outer/_field{i}"):
            field(i)


if __name__ == "__main__":
    build(sys.argv[1])
