# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The utility's only clock and power values come from the resident city.
## This presentation owns no switch logic, charge, production or input.
const Terrace = preload("terrace.gd")
const Renewables = preload("renewables.gd")
const Reserve = preload("reserve.gd")
const Waterworks = preload("waterworks.gd")
const District = preload("../nearshore/district.gd")
const ENTRY: Vector3 = District.ENTRIES.utility
const PANEL := Reserve.PANEL
const PANEL_FACE := Reserve.PANEL_FACE
const OUTLET := Reserve.OUTLET
const SOCKET := Reserve.SOCKET
const OFFSETS := Reserve.OFFSETS
const CENTRE := Vector3(-101,6,-28)
var _root: Node3D
var _generation: Renewables
var _station: Reserve
var _water: Waterworks

func mount(parent: Node3D, layer: int) -> Dictionary:
	if not is_instance_valid(parent) or layer<=0 or layer>0xffffffff:
		push_error("Energy park needs an island and a walking layer")
		return {}
	unmount()
	_root = Node3D.new()
	_root.name = "TideAndSun"
	_generation = Renewables.new()
	_station = Reserve.new()
	_water = Waterworks.new()
	var hulls: Array[AABB] = []
	# The floor, swept machinery and dispatch readings have separate bounds.
	# Keep the factory connection in the same frame as the street.
	for section in [Terrace.new(),_generation,_station,_water]:
		section.mount(_root,layer)
		hulls.append_array(section.hulls)
	parent.add_child(_root)
	return {"root":_root,"hulls":hulls}

func step(dt: float, here: Vector3, reduced: bool, grid: Dictionary) -> void:
	if not is_instance_valid(_root) or not here.is_finite():
		return
	var distance := here.distance_squared_to(CENTRE)
	if distance>302.*302.:
		return
	var wind := _fraction(grid,"wind")
	var sun := _fraction(grid,"sun")
	var elapsed := maxf(0.,dt) if is_finite(dt) else 0.
	_generation.step(elapsed,wind,sun,reduced)
	if distance<161.*161.:
		var flow := int(_positive(grid,"charge_kw")>0.)-int(_positive(grid,"draw_kw")>0.)
		_station.readings(wind,sun,_fraction(grid,"storage"),
				grid.get("reserve",false)==true,grid.get("active",false)==true,flow)
		_water.step(elapsed,_positive(grid,"water_kw"),reduced)

static func _fraction(grid: Dictionary, key: String) -> float:
	return minf(1.,_positive(grid,key))

static func _positive(grid: Dictionary, key: String) -> float:
	var value: Variant = grid.get(key,0.)
	if value is float or value is int:
		var amount := float(value)
		return maxf(amount,0.) if is_finite(amount) else 0.
	return 0.

func unmount() -> void:
	# Grounds frees the resident island. Avoid a second working park on a
	# direct remount while the previous island is still alive.
	if is_instance_valid(_root) and not _root.is_queued_for_deletion():
		_root.queue_free()
	_root = null
	_station = null
	_generation = null
	_water = null
