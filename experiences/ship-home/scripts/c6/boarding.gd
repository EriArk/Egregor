# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Adapter for the home's existing station / interact / physics dispatch.
## The owner supplies berth and guest checks and handles the outside switch.
signal outside_changed(on_quay: bool)
const Lifts := preload("lifts.gd")
var lifts: Lifts
var walker: ShipWalker


func _init(room: Node3D, captain: ShipWalker) -> void:
	lifts = Lifts.new(room)
	walker = captain


func station() -> String:
	if lifts.active or not walker.can_explore() or not walker.is_on_floor() \
			or walker.gear_open or walker.pad_overlay or walker.require_neutral \
			or walker.parkour.mode != "" or walker.helm_transfer.active or walker.transfer.active:
		return ""
	var feet := lifts.dock.to_local(walker.global_position)
	if lifts.action(lifts.dock, feet) != &"":
		return "dock_lift"
	return "lift" if lifts.action(lifts.bridge, feet) != &"" else ""


func interact(others: PackedVector3Array, berthed := false) -> bool:
	var id := station()
	if id.is_empty():
		return false
	var car := lifts.dock if id == "dock_lift" else lifts.bridge
	if not lifts.begin(car, walker, others, berthed):
		return false
	if lifts.rider:
		walker.stationary = true
		if walker.motion:
			walker.motion.pose_at_rest()
	return true


func advance(dt: float, others: PackedVector3Array, berthed := false) -> bool:
	var car := lifts.car
	var occupied := lifts.rider != null
	if not lifts.advance(dt, others, berthed):
		return false
	if occupied and is_instance_valid(walker):
		if car.outer and car.phase != lifts.origin:
			outside_changed.emit(car.phase == 1.)
		walker.require_neutral = true
		walker.stationary = false
	return true
