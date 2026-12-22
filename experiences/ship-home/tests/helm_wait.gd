# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The walk-up action owns the next two seconds of simulated time. Quick
## station travel, saves and direct scene fixtures are deliberately immediate.
static func settle(w:ShipWalker)->void:
 for i in ceili(Engine.physics_ticks_per_second*2.8):
  if not w.helm_transfer.active:return
  await w.get_tree().physics_frame
 push_error("Timed out waiting for the pilot to reach the helm or the aisle")
 w.get_tree().quit(1)
