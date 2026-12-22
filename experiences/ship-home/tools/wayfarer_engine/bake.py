# SPDX-License-Identifier: GPL-3.0-or-later
"""Emit each moving part with its local origin and independent occlusion."""
import sys

from foundry import part
import kite
import buggy
import hangar
import shell
import plant
import locker
import workshop
import probes


def build(out):
    for key, method in (
        ("_kite", kite.build),
        ("_buggy", buggy.build),
        ("_rail", buggy.rail),
        ("_wheel", buggy.wheel),
        ("_sled", hangar.sled),
        ("_saddle", hangar.jets),
        ("_guides", hangar.guides),
        ("_door", hangar.door),
        ("_reel", hangar.reel),
        ("_plate", hangar.plate),
        ("_socket", hangar.socket),
        ("_bollard", hangar.bollard),
        ("_collars", hangar.lift_collar),
        ("_handrails", hangar.deck_handles),
        ("_hoist", hangar.hoist),
        ("_tread", hangar.tread),
        ("_port", shell.porthole),
        ("panels", shell.wall),
        ("ceiling", shell.ceiling),
        ("mains", shell.mains),
        ("_drive", plant.drive),
        ("_drive_lamp", plant.active_drive),
        ("_blade_rims", plant.blades),
        ("_bus", plant.switchboard),
        ("_core", plant.core_body),
        ("_collector", plant.collector),
        ("_shield", lambda: plant.windings(True)),
        ("_shift", lambda: plant.windings(False)),
        ("_shield_lamp", lambda: plant.active_core(True)),
        ("_shift_lamp", lambda: plant.active_core(False)),
        ("_dial", plant.dial),
        ("_needle", plant.needle),
        ("_manifold", plant.fuel),
        ("_tray", plant.tray),
        ("_hold", locker.rack),
        ("_fields", locker.fields),
        ("_sockets", locker.sockets),
        ("workshop", workshop.workshop),
        ("_upper_sill", hangar.upper_sill),
        ("_upper_tread", hangar.upper_tread),
        ("probe_rig", probes.rig),
    ):
        with part(out, "wayfarer_engine/" + key):
            method()
    for index, width, height, tint in locker.inventory_specs():
        with part(out, f"wayfarer_engine/_case{index:02}"):
            locker.case(index, width, height, tint)
    for name in locker.MODULES:
        with part(out, "wayfarer_engine/_" + name):
            locker.module(name)


if __name__ == "__main__":
    build(sys.argv[1])
