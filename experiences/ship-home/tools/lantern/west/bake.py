#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake the connected Lantern observation wing in station-local metres."""
import sys
from foundry import part

from west.shell import shell, raise_canopy, transom
from west.interior import interior
from west.workshop import workshop
from west.lounge import lounge
from west.kitchen import kitchen
from west.booths import office, garden
from west.auditorium import auditorium
from west.recital import recital


def bake(out):
    for build in (shell, interior, lounge, workshop, kitchen, office, garden, auditorium, recital):
        with part(out, 'west/'+build.__name__):
            build()
            if build in (shell,interior):
                raise_canopy()
            if build is shell:
                transom()


if __name__ == '__main__':
    bake(sys.argv[1])
