# SPDX-License-Identifier: GPL-3.0-or-later
extends "../studio.gd"
## Preserve the two public platform references used by EVA, the mission
## pointer and shore recovery. The old lift drive never advances C6 cars.
const Hoists := preload("lifts.gd")
var _pair: Hoists
var _upper_car: AnimatableBody3D
var _outer_car: AnimatableBody3D


func mount_lifts(pair: Hoists) -> void:
	_upper_car = lift
	_outer_car = exit_lift
	_pair = pair
	lift = pair.bridge.platform
	exit_lift = pair.dock.platform
	dock_gate.platform = exit_lift


func restore_lifts() -> void:
	lift = _upper_car
	exit_lift = _outer_car
	dock_gate.platform = exit_lift
	_pair = null
	_upper_car = null
	_outer_car = null


func set_exit_height(height: float) -> void:
	if not _pair:
		super.set_exit_height(height)
	elif not _pair.active:
		# Re-entry and shore restoration ask for a stop, not a running
		# animation. The two interior floor heights differ by 95 cm.
		var car := _pair.dock
		if is_equal_approx(height, car.lower):
			car.pose(1.)
		elif is_equal_approx(height, Art.LOWER_Y) or is_equal_approx(height, car.upper):
			car.pose(0.)
