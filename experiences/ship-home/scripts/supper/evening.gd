# SPDX-License-Identifier: GPL-3.0-or-later
extends "setting.gd"
## One shared space during a modal conversation. The capsule stays on
## its original patch of deck. Only the visual takes a seat, like a bench.
const Print := preload("print.gd")
var _shot: Camera3D
var _before: Camera3D
var _pilot
var _first_person := false
var _picture: Print
var _speaking := -1
var _toast := .0
var _tucked: Array[Node3D] = []


func gather(h, company: Dictionary, sku: String, hidden: Array[Node3D]) -> void:
	name = "Supper"
	build(company)
	serve(sku)
	for actor in hidden:
		if is_instance_valid(actor) and actor.visible:
			_tucked.append(actor)
			actor.hide()
	_pilot = h.walker
	_before = _pilot.get_viewport().get_camera_3d()
	_first_person = _pilot.sight.enabled
	_pilot.sight.enabled = false
	_pilot.rest_at(captain_seat())
	# Cut to the end of the bench transfer before Talk pauses walking.
	_pilot._settle_pose()
	_shot = Camera3D.new()
	_shot.name = "SupperView"
	_shot.fov = 49.
	_shot.near = .039
	_shot.far = _before.far
	_shot.environment = _before.environment
	_shot.attributes = _before.attributes
	add_child(_shot)
	_shot.cull_mask = _before.cull_mask
	frame(-1,-1)
	_shot.make_current()


func camera_ready() -> bool:
	return is_instance_valid(_shot) and _shot.current and is_inside_tree()


func frame(who: int, shot: int, toast := false) -> Node3D:
	_speaking = who
	_shot.global_transform = lens(shot)
	_shot.reset_physics_interpolation()
	if toast: _toast = 1.5
	return _diners[who] if who >= 0 else null


func show_print(talk: Control) -> void:
	if is_instance_valid(_picture): return
	_picture = Print.new()
	talk.add_child(_picture)


func advance(dt: float, voiced: bool) -> void:
	var eyes := _shot.global_position if _speaking >= 0 else to_global(PILOT_EYE)
	_toast = maxf(.0,_toast-dt)
	tick(dt, eyes, _speaking, minf(1.,_toast*1.63), voiced)


func leave() -> void:
	if is_instance_valid(_picture):
		_picture.hide()
		_picture.queue_free()
	if camera_ready() and is_instance_valid(_before) and _before.is_inside_tree():
		_before.make_current()
	if is_instance_valid(_pilot) and _pilot.is_inside_tree():
		_pilot.sight.enabled = _first_person
		if _pilot.stationary and not _pilot.seated:
			_pilot.finish_rest(false)
	for actor in _tucked:
		if is_instance_valid(actor): actor.show()
	_tucked.clear()
	hide()
	queue_free()
