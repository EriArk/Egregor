#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Local movable launch; pier approach modules stay in station coordinates."""
import sys
from foundry import part
from willow.coasting import fuselage, hatch, thrusters
from willow.saloon import bridge, lining, pilothouse, suite
from willow.pier import pier


def build(out):
    with part(out,"willow/pier"):
        pier()
    with part(out,"willow/_launch"):
        fuselage()
        hatch()
        thrusters()
        lining()
        suite()
        pilothouse()
    with part(out,"willow/_bridge"):
        bridge()


if __name__=="__main__":
    build(sys.argv[1])
