#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Lantern arrivals, berth 01. Moving leaves use their own local coordinates."""
import sys
from foundry import part
from hall import collar, deck, dispatch, waiting, workroom


def bake(out):
    with part(out, "hall/shell"):
        deck.floor()
        deck.ceiling()
        deck.sidewalls()
    with part(out, "hall/airlock"):
        collar.collar()
    with part(out, "hall/_leaf"):
        collar.leaf()
    with part(out, "hall/dispatch"):
        dispatch.booth()
        dispatch.junction()
    with part(out, "hall/warehouse"):
        dispatch.warehouse()
        workroom.machines()
    with part(out, "hall/seating"):
        waiting.bench()
        waiting.suitcase()
        waiting.tree()


if __name__ == "__main__":
    bake(sys.argv[1])
