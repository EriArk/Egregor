# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Close-range skin and equipment of the active Wayfarer. The old export is
## retained on the same coordinate frame for markers and distant traffic.

const ASSETS := "res://assets/ship/wayfarer_hull/"
const BAY_SILL := Vector3(0., -2.58, 5.75)
const BAY_RUN := 5.85
const TONGUE := 2.39
const STEP := .047
const LIP := .024
const TREAD := .005
const TIP := .002
const TOE := .250
const BEVEL := .210
const RAIL := Vector2(1.49, .227)
const CURVE_END := RAIL.x + RAIL.y * PI * .5
const LEAF_WIDTH := 1.716
const DOOR_Z := 5.607
const SIDES := [-1., 1.]
var doors: Array[MeshInstance3D] = []
var bulkhead: MeshInstance3D
var pilot: MeshInstance3D
var inner_panels: Array[CollisionShape3D] = []
var last_inner := -1.
var leaves: Array[MeshInstance3D] = []
var pocket: Array[CollisionShape3D] = []
var rim: Array[CollisionShape3D] = []
var boards: Array[CollisionShape3D] = []
var surface := ShaderMaterial.new()
static var enamel: WeakRef
var glass := ShaderMaterial.new()
var last_setting := Vector3.INF
var _original_emitter: Mesh
var _emitter: Mesh
var _reply: Mesh
var _signal := ShaderMaterial.new()

func mount(hull: Node3D) -> void:
	var proxy := hull.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	proxy.visibility_range_begin = 115.
	surface.shader = preload("res://shaders/wayfarer_hull.gdshader")
	glass.shader = preload("res://shaders/wayfarer_hull_glass.gdshader")
	var lenses := ShaderMaterial.new()
	lenses.shader = preload("res://shaders/wayfarer_hull_lenses.gdshader")
	lenses.render_priority = 6
	_signal.shader = lenses.shader
	_signal.render_priority = 7
	_emitter = load(ASSETS + "_emitter.res")
	_reply = load(ASSETS + "_reply.res")
	var field := enamel.get_ref() as Texture2D if enamel else null
	if not field:
		field = ImageTexture.create_from_image(load(ASSETS + "enamel.res") as Image)
		enamel = weakref(field)
	surface.set_shader_parameter(&"enamel", field)
	surface.set_shader_parameter(&"rail", RAIL)
	var grain := preload("res://scripts/pier03/wharf/wharf.gd")._map("grain")
	for ink in [surface, glass]:
		ink.set_shader_parameter(&"grain", grain)
	for key: String in ["shell", "nacelles", "canopy", "tunnel", "_port", "_starboard", "_bulkhead", "_pilot", "_optics", "_leaf0", "_leaf1", "_leaf2"]:
		var geo := load(ASSETS + key + ".res") as ArrayMesh
		var node := MeshInstance3D.new()
		node.mesh = geo
		node.name = key.to_pascal_case()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		match key:
			"shell": node.lod_bias = .34
			"canopy": node.lod_bias = .40
			"nacelles": node.lod_bias = .48
			"_bulkhead": node.lod_bias = 4.
			_: node.lod_bias = .39
		for i in geo.get_surface_count():
			var paint := glass if geo.surface_get_name(i) == "Crystal" else surface
			node.set_surface_override_material(i, paint)
		hull.add_child(node)
		if key == "canopy" or key == "tunnel" or key == "_bulkhead":
			node.set_instance_shader_parameter(&"enclosed", true)
		node.visibility_parent = node.get_path_to(proxy)
		if key == "_bulkhead":
			bulkhead = node
			node.set_instance_shader_parameter(&"inner_travel", 0.)
		elif key == "_pilot":
			pilot = node
			pilot.set_instance_shader_parameter(&"enclosed", true)
			pilot.visibility_range_end = 32.
			pilot.visible = false
		elif key == "_optics":
			node.material_override = lenses
			node.extra_cull_margin = .76
		elif key.begins_with("_leaf"):
			leaves.append(node)
		elif key.begins_with("_"):
			# Retain the 52 mm hinge pitch through the curved track.
			node.lod_bias = 6.
			node.position = Vector3(0., -1.60, DOOR_Z)
			var least := -1.86 if key == "_port" else 0.
			node.custom_aabb = AABB(Vector3(least,-1.02,-2.06),Vector3(1.86,2.04,2.21))
			doors.append(node)

func projectors(pods: MultiMeshInstance3D, heavy: bool) -> void:
	if not _original_emitter:
		_original_emitter = pods.multimesh.mesh
	pods.multimesh.mesh = _original_emitter if heavy else _emitter
	pods.material_override = null if heavy else surface
	pods.lod_bias = 1. if heavy else .29

func optical_reply(node: MeshInstance3D, pulse: float) -> void:
	if node.mesh != _reply:
		node.mesh = _reply
		node.material_override = _signal
		node.extra_cull_margin = .94
	_signal.set_shader_parameter(&"signal_pulse", pulse)

func _shape(body: StaticBody3D, volume: Shape3D) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	collider.shape = volume
	body.add_child(collider)
	return collider

func add_shell(body: StaticBody3D) -> void:
	# Both the forward bore and the aft well are through-openings in the
	# coarse mesh. The moving pieces use only inexpensive primitive shapes.
	_shape(body, load(ASSETS + "envelope.res") as Shape3D)
	var pod := CylinderShape3D.new()
	pod.radius = .836
	pod.height = 3.68
	var collar := CylinderShape3D.new()
	collar.radius = .414
	collar.height = .509
	for s: float in SIDES:
		for z: float in [-3.72,4.24]:
			_shape(body,collar).position = Vector3(s*3.92,-1.279,z)
		var nozzle := _shape(body, pod)
		nozzle.transform = Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(3.79 * s, 1.42, 5.24))
		rim.append(_shape(body, BoxShape3D.new()))
		pocket.append(_shape(body, BoxShape3D.new()))
		inner_panels.append(_shape(body, BoxShape3D.new()))
	for i in leaves.size():
		boards.append(_shape(body, BoxShape3D.new()))

static func _dimensions(ground_y: float) -> Vector2:
	var drop := BAY_SILL.y + LIP - ground_y
	var offset := 2. * STEP - TIP
	var length := sqrt(BAY_RUN * BAY_RUN + drop * drop - offset * offset)
	var slope := atan2(drop, BAY_RUN) - atan2(offset, length)
	return Vector2(length, slope)

## Local Y of the rolling surface for the two axles. Each change of level
## happens on a short machined bevel, not at the start of the overlap.
static func bay_height(z: float, ground_y: float) -> float:
	if z <= BAY_SILL.z:
		return BAY_SILL.y
	if z >= BAY_SILL.z + BAY_RUN:
		return ground_y
	var dimensions := _dimensions(ground_y)
	var segment := .5 * (dimensions.x - TONGUE)
	var c := cos(dimensions.y)
	var s := sin(dimensions.y)
	var along := z - BAY_SILL.z
	for i in 3:
		var end := i * segment + TONGUE
		var toe := end - (TOE if i == 2 else BEVEL)
		var start_y := TREAD - i * STEP
		var finish_y := TIP - i * STEP if i == 2 else start_y - STEP
		var from_z := toe * c + start_y * s
		if along <= from_z:
			return BAY_SILL.y + LIP + (start_y - along * s) / c
		var to_z := end * c + finish_y * s
		if along < to_z:
			var from_y := start_y * c - toe * s
			var to_y := finish_y * c - end * s
			return BAY_SILL.y + LIP + remap(along, from_z, to_z, from_y, to_y)
	return ground_y

func set_inner_door(open: float) -> void:
	open = clampf(open, 0., 1.)
	if open == last_inner:
		return
	last_inner = open
	var shift := 1.472 * open
	bulkhead.set_instance_shader_parameter(&"inner_travel", shift)
	for i in inner_panels.size():
		var box := inner_panels[i].shape as BoxShape3D
		box.size = Vector3(1.84 - shift, 1.98, .268)
		inner_panels[i].position = Vector3((.92 + shift * .5) * SIDES[i], -1.60, 2.205)

## Sectional doors follow the edge of the well, never sweeping through a
## parked vehicle. Return the rail centre in local X and relative Z.
static func track(distance: float) -> Vector2:
	var angle := clampf((distance - RAIL.x) / RAIL.y, 0., PI * .5)
	return Vector2(minf(distance, RAIL.x) + RAIL.y * sin(angle),
			RAIL.y * (cos(angle) - 1.) - maxf(0., distance - CURVE_END))

func _outer_door(open: float) -> void:
	var feed := CURVE_END * open
	var front := track(feed)
	var back := track(feed + LEAF_WIDTH)
	for i in doors.size():
		doors[i].set_instance_shader_parameter(&"leaf_feed", feed)
		if rim.is_empty():
			continue
		var s: float = SIDES[i]
		# Two simple sliding boxes follow the flat and stowed areas.
		var edge := maxf(0., front.x - .065 * sin(clampf((feed - RAIL.x) / RAIL.y, 0., PI * .5)))
		var wing := rim[i].shape as BoxShape3D
		wing.size = Vector3(1.74 - edge, 1.978, .175)
		rim[i].position = Vector3(s * (1.74 + edge) * .5, -1.60, DOOR_Z + .016)
		var roll := pocket[i].shape as BoxShape3D
		roll.size = Vector3(.184, 1.978, -back.y)
		pocket[i].position = Vector3(s * 1.736, -1.60, DOOR_Z + back.y * .5)

func set_bay(open: float, extension: float, ground_y: float) -> void:
	open = clampf(open, 0., 1.)
	extension = clampf(extension, 0., 1.) if open >= .999 else 0.
	var setting := Vector3(open, extension, ground_y)
	if last_setting == setting:
		return
	if last_setting.x != open:
		_outer_door(open)
	last_setting = setting

	# The three widths feed through one sill cassette. The nested channels
	# sit STEP below each other. Solve for pitch and overlap at the contact
	# point, allowing the last tapered plate to lie flush with the ground.
	var dimensions := _dimensions(ground_y)
	var segment := .5 * (dimensions.x - TONGUE)
	var slope := dimensions.y
	var turn := Basis(Vector3.RIGHT, slope * smoothstep(.105, .826, extension))
	for i in leaves.size():
		var start := i * segment
		var feed := clampf(dimensions.x * extension - start, 0., TONGUE)
		var visible_section := feed > .002
		leaves[i].visible = visible_section
		if not boards.is_empty():
			boards[i].disabled = not visible_section
		if not visible_section:
			continue
		var hidden := TONGUE - feed
		var slide := Vector3(0., -STEP * i, start - hidden)
		var pose := Transform3D(turn, BAY_SILL + Vector3.UP * LIP + turn * slide)
		leaves[i].transform = pose
		leaves[i].set_instance_shader_parameter(&"inside_sill", hidden)
		if not boards.is_empty():
			var box := boards[i].shape as BoxShape3D
			box.size = Vector3(2.72 - i * .196, .097, feed)
			boards[i].transform = pose.translated_local(Vector3(0., -.043, hidden + .5 * feed))
