# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Field-local, mounted at identity after the shoreline survey. The host
## owns time, presentation, sound, state and all interaction decisions.
const Animal = preload("animal.gd")
const Map = preload("../tidelands/bays.gd")

var _colony: Array[Animal] = []
var _seconds := .0
var _focus := -1
var _phase := 0
var _hint := .0


# Shared twelve-triangle contact patch just above the film. A disk
# keeps even the transparent vertices inside the reserved radius.
func _contact() -> ArrayMesh:
	var points := PackedVector3Array([Vector3(0., .002, 0.)])
	var faces := PackedInt32Array()
	for i in 12:
		var angle := i*TAU/12.
		points.append(Vector3(.335*cos(angle), .002, .335*sin(angle)))
		faces.append_array(PackedInt32Array([0, i+1, (i+1)%12+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = faces
	var disk := ArrayMesh.new()
	disk.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return disk


func mount(_field, map: Map) -> void:
	drop()
	if not map or map.sites.is_empty():
		return
	name = "Conches"
	var disk := _contact()
	for bay in map.sites:
		var adult := Animal.new()
		adult.name = "Conch%d" % _colony.size()
		add_child(adult)
		adult.grow(bay, disk)
		_colony.append(adult)


func apply(focus: int, phase: int, hint: float) -> void:
	_focus = focus if focus >= 0 and focus < _colony.size() else -1
	_phase = clampi(phase, 0, 3)
	_hint = clampf(hint, .0, 1.) if is_finite(hint) else .0


func pulse(index: int, kind: String) -> void:
	if index >= 0 and index < _colony.size():
		_colony[index].pulse(kind)


func tick(dt: float, eye_global: Vector3, day: float, tide: float, feet: Vector3) -> void:
	if not is_finite(dt) or dt < .0 or not is_finite(day) or not is_finite(tide):
		return
	_seconds += dt
	var eye := eye_global-global_position
	var film := .017+.084*clampf(tide, .0, 1.)
	for i in _colony.size():
		_colony[i].drift(dt, _seconds, eye, feet, clampf(day, .0, 1.),
			film, _phase, _hint if i == _focus else .0, i == _focus)


func clear() -> void:
	_focus = -1
	_hint = .0
	for animal in _colony:
		animal.clear()


func drop() -> void:
	for animal in _colony:
		animal.free()
	_colony.clear()
	_seconds = .0
	_phase = 0
	clear()
