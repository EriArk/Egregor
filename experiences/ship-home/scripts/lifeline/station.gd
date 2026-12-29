# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A local, temporary measuring rack. The amber collar travels to the selected
## float. Read its stem only once the collar has stopped over that instrument.
const Routes = preload("routes.gd")
const PITCH := 1.12
const BASE := 0.27
const UNIT := 0.105
const SETTLE := 0.32
const TIDE := [[0,1,2], [2,0,1], [1,2,0], [2,1,0], [1,0,2], [0,2,1]]
var step := ""
var lane := 1
var readings := [0, 0, 0]
var _stems: Array[Node3D] = []
var _collar := Node3D.new()
var _settled := 0.0
var _view := Transform3D.IDENTITY


static func anchor(h, key: String) -> Vector3:
	var point: Vector3 = h.flight.to_global(h.flight.fishing_spots[Routes.site(key)])
	var front: Vector3 = h.fishing.direction
	var offset: Vector3 = Routes.SLOTS[Routes.BUOYS[key][1]]
	point.y = h.fishing.water_y
	return point + Vector3.UP.cross(front) * offset.x + front * offset.z


func deploy(h, key: String) -> void:
	step = key
	var rod = h.fishing
	var w = h.flight.avionics.world
	var front: Vector3 = rod.direction
	rod.add_child(self)
	global_transform = Transform3D(Basis(front.cross(Vector3.UP), Vector3.UP, -front), anchor(h, key))
	# Sample this tide once. Do not create a district or advance its clock on inspection.
	var town: Dictionary = w.life.towns.get(str(Routes.CONTACT[Routes.site(key)]), {})
	var tide: int = floori(w.now / 20.0) + Routes.BUOYS.keys().find(key)
	var index := int(town.get("habitat", 90)) + int(town.get("comfort", 70))
	var order: Array = TIDE[(tide + index) % TIDE.size()]
	var art = h.art
	art.beam(self, Vector3(-PITCH, 0.15, 0), Vector3(PITCH, 0.15, 0), 0.045, Color("365861"))
	for i in 3:
		var pos := Vector3((i - 1) * PITCH, 0, 0)
		var value: int = 1 + 2 * int(order[i]) + (index + i + tide) % 2
		art.cylinder(self, pos + Vector3.UP * 0.10, 0.27, 0.23, Color("1a716e"), 0.23)
		art.cylinder(self, pos + Vector3.UP * 0.23, 0.23, 0.075, Color("fff1cd"))
		var top := pos + Vector3.UP * (BASE + UNIT * value)
		art.beam(self, pos + Vector3.UP * BASE, top, 0.06, Color("194950"))
		for tick in value:
			art.cylinder(self, pos + Vector3.UP * (BASE + UNIT * (tick + 0.4)), 0.064, 0.029, Color("fff8dc"))
		_stems.append(art.cylinder(self, top, 0.145, 0.105, Color("ef7352"), 0.11))
	add_child(_collar)
	for i in 16:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 16.0)
		art.beam(_collar, a * 0.365, b * 0.365, 0.031, Color("ffce51"), true)
	_collar.position.y = 0.32
	_view = rod.view.global_transform
	rod.pole.hide()
	rod.set_view(global_position - front * 3.65 + Vector3.UP * 2.55, global_position + Vector3.UP * 0.5, false)
	# Frame the rack above the existing field card and binding strip.
	rod.view.rotate_object_local(Vector3.RIGHT, -0.33)


func stow(rod) -> void:
	rod.view.global_transform = _view
	rod.pole.show()
	hide()
	queue_free()


func select(index: int) -> void:
	if index in range(3) and index != lane:
		lane = index
		_settled = 0.0


func _aligned() -> bool:
	return is_equal_approx(_collar.position.x, _stems[lane].position.x)


func _level(index: int) -> int:
	return roundi((_stems[index].position.y - BASE) / UNIT)


func advance(dt: float) -> void:
	var target := (lane - 1) * PITCH
	_collar.position.x = move_toward(_collar.position.x, target, 3.7 * dt)
	if not _aligned():
		return
	_settled = minf(SETTLE, _settled + minf(dt, 0.08))
	if _settled >= SETTLE:
		readings[lane] = _level(lane)


func can_submit() -> bool:
	return _settled >= SETTLE and _aligned() and 0 not in readings


func verified(h, key: String) -> bool:
	if key != step or not can_submit() or not is_visible_in_tree() or get_parent() != h.fishing \
			or not global_position.is_equal_approx(anchor(h, key)) or not Routes.correct(key, readings, lane):
		return false
	for i in 3:
		if not is_equal_approx(_stems[i].position.x, (i - 1) * PITCH) or readings[i] != _level(i):
			return false
	return true
