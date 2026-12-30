# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single private world. Orbit the main camera so the inset keeps an
## independent, face-on view even while the player inspects the back.
const Pieces = preload("pieces.gd")
const FULL := Vector2i(368, 504)
const PORTRAIT := Vector2i(256, 256)
# Orthographic height and centre in the pack's metres (eyes at .799).
const SHOTS := [Vector2(1.14, .52), Vector2(.88, .63), Vector2(.68, .74), Vector2(.52, .81)]
const START_ANGLE := 0.16
const TURN := PI / 8.0
var angle := START_ANGLE
var zoom := 0
var main: Texture2D
var portrait: Texture2D
var _body: SubViewport
var _photo: SubViewport
var _camera: Camera3D
var _pieces: Pieces
var _rig: Skeleton3D
var _awake := false


func clear() -> void:
	main = null
	portrait = null
	_awake = false
	if is_instance_valid(_photo):
		_photo.free()
	if is_instance_valid(_body):
		_body.free()
	_camera = null
	_photo = null
	_body = null
	_rig = null
	_pieces = null
	angle = START_ANGLE
	zoom = 0


func _viewport(parent: Control, world: World3D, size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.world_3d = world
	view.gui_disable_input = true
	view.transparent_bg = true
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if DisplayServer.get_name() != "headless":
		view.msaa_3d = Viewport.MSAA_2X
	parent.add_child(view)
	return view


func _lens(view: SubViewport) -> Camera3D:
	var lens := Camera3D.new()
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.keep_aspect = Camera3D.KEEP_HEIGHT
	lens.near = .05
	lens.far = 6.0
	lens.size = .51
	lens.position = Vector3(0, .81, 2.5)
	view.add_child(lens)
	lens.current = true
	return lens


func mount(parent: Control, walker, look: Dictionary) -> bool:
	clear()
	_pieces = Pieces.new()
	if not _pieces.prepare():
		clear()
		return false
	_rig = _pieces.fitting_rig(walker)
	if not _rig:
		clear()
		return false
	var room := World3D.new()
	var ambience := Environment.new()
	ambience.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambience.ambient_light_color = Color("dbe7f6")
	ambience.ambient_light_energy = .46
	room.environment = ambience
	_body = _viewport(parent, room, FULL)
	_photo = _viewport(parent, room, PORTRAIT)
	_body.add_child(_rig)
	_pieces.dress(_rig, look)
	_camera = _lens(_body)
	_lens(_photo)
	# Warm window, skylight and a cool edge over the far shoulder. No
	# shadow maps or probes. Contact with the floor is painted on paper.
	for spec: Array in [[Vector3(-27, 33, 0), 1.16, "fff4df"],
			[Vector3(11, -55, 0), .62, "d7ecff"], [Vector3(-25, 165, 0), 1.32, "b0efff"]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		light.light_color = Color(spec[2])
		light.shadow_enabled = false
		_body.add_child(light)
	if DisplayServer.get_name() != "headless":
		main = _body.get_texture()
		portrait = _photo.get_texture()
	_frame()
	set_awake(parent.is_visible_in_tree())
	return true


func set_awake(enabled: bool) -> void:
	_awake = enabled
	if main and is_instance_valid(_body):
		var mode := SubViewport.UPDATE_ONCE if enabled else SubViewport.UPDATE_DISABLED
		_body.render_target_update_mode = mode
		_photo.render_target_update_mode = mode


func show_look(look: Dictionary) -> void:
	_pieces.dress(_rig, look)
	set_awake(_awake)


func _frame() -> void:
	var shot: Vector2 = SHOTS[zoom]
	_camera.size = shot.x
	_camera.position = Vector3(sin(angle) * 2.5, shot.y, cos(angle) * 2.5)
	_camera.rotation.y = angle
	if main and _awake:
		_body.render_target_update_mode = SubViewport.UPDATE_ONCE


func turn(radians: float) -> void:
	if is_finite(radians):
		angle = wrapf(angle + radians, -PI, PI)
		_frame()


func available(key: String) -> bool:
	return not ((key == "out" and zoom == 0) or (key == "in" and zoom == SHOTS.size() - 1))


func frame(index: int, front := false) -> void:
	zoom = clampi(index, 0, SHOTS.size() - 1)
	if front:
		angle = 0.0
	_frame()
