# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Existing freight scenarios start after the captain has fitted the starter
## compression board. The full walk-up and physical interaction are in cargo_slot.gd.
static func fit(home) -> void:
 var slots=home.flight.avionics.world.devices
 if slots.online():return
 var error:String=slots.exchange(home,slots.CARGO,slots.MATRIX)
 if error!="":push_error("Could not prepare cargo: "+error)
