# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One frozen fitting double. Never call dress() on a raw duplicate of a
## worn suit: its "covered" metadata may still point at the live pilot.
const FlightSet = preload("res://addons/avatar/items/pressure_outfit.gd")
const SIZE := Vector2i(432, 512)
const START := -0.28
var choices: Array[String] = [""]
var outfit := ""
var angle := START
var texture: Texture2D
var _view: SubViewport
var _model: Node3D


func clear() -> void:
	texture = null
	if is_instance_valid(_view):
		_view.free()
	_view = null
	_model = null
	outfit = ""
	choices = [""]
	angle = START


func load_pilot(parent: Control, walker, initial: String) -> bool:
	clear()
	if initial != "" and initial not in FlightSet.IDS:
		return false
	var model: Node3D = walker.fitting_copy()
	if not is_instance_valid(model) or model == walker.visual or model.get_parent() != null:
		return false
	_model = model
	for socket: BoneAttachment3D in model.find_children("*", "BoneAttachment3D", true, false):
		if socket.get_child_count() and socket.get_child(0).scene_file_path.begins_with("res://addons/avatar/items/"):
			socket.free()
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	var has_rig := not rigs.is_empty()
	# Reject a stale double before the SDK can act on foreign metadata.
	if (has_rig and rigs[0].has_node(FlightSet.NODE)) \
			or model.find_children("*", "MeshInstance3D", true, false).is_empty():
		model.free()
		_model = null
		return false
	model.process_mode = Node.PROCESS_MODE_DISABLED
	model.rotation.y = angle
	_view = SubViewport.new()
	_view.name = "IntakePortrait"
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.gui_disable_input = true
	_view.size = SIZE
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	parent.add_child(_view)
	_view.add_child(model)
	if has_rig:
		model.scale = Vector3.ONE
		# Availability is decided by the SDK on this actual rig. A local
		# guest can still keep their own clothing without inventing a suit.
		for id: String in FlightSet.IDS:
			if FlightSet.dress(model, id):
				choices.append(id)
		FlightSet.dress(model, "")
	if initial not in choices or not select(initial):
		clear()
		return false
	if DisplayServer.get_name() != "headless":
		_studio(has_rig)
	return true


func _studio(has_rig: bool) -> void:
	_view.msaa_3d = Viewport.MSAA_2X
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.14 if has_rig else 1.56
	camera.position = Vector3(0, 0.495 if has_rig else 0.68, 2.5)
	camera.far = 8.0
	_view.add_child(camera)
	camera.make_current()
	for spec: Array in [[Vector3(-27, 33, 0), 1.23, "fff4df"],
			[Vector3(15, -55, 0), 0.69, "d5ecff"], [Vector3(-25, 165, 0), 1.4, "b0efff"]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		light.light_color = Color(spec[2])
		_view.add_child(light)
	texture = _view.get_texture()
	_refresh()


func _refresh() -> void:
	if texture:
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func select(id: String) -> bool:
	if id not in choices or not is_instance_valid(_model):
		return false
	if id == outfit:
		return true
	if not FlightSet.dress(_model, id):
		FlightSet.dress(_model, outfit)
		return false
	outfit = id
	_refresh()
	return true


func rotate(step: float) -> void:
	if not is_instance_valid(_model) or not is_finite(step):
		return
	angle = wrapf(angle + step, -PI, PI)
	_model.rotation.y = angle
	_refresh()
