# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Shore-local, east of a nine-metre apron. The host owns the interaction
## at CONSOLE and the stage. All motion, lighting and cast here are visual.
const CONSOLE := Vector3(4.7, 0, 0)
const Kit := preload("frontier_art/kit.gd")
const Footing := preload("frontier_art/footing.gd")
const Porter := preload("frontier_art/porter.gd")
const SHIFT := "res://scripts/frontier_art/shift.gd"
var _site: Node3D
var _scanner: MeshInstance3D
var _dish: MeshInstance3D
var _porter: Porter
var _shift: Node3D
var _time := .0
var _next_pose := .0
var _signature: Array = []

func build(stage: int, key: String, biome: String, walk_layer: int) -> void:
	stage = clampi(stage, 0, 2)
	var signature := [stage, key, biome, walk_layer]
	if signature == _signature:
		return
	_signature = signature
	var previous := _site
	if previous:
		# Drop the old physics immediately but hold shared meshes and textures
		# in the resource cache until the next stage has acquired them.
		remove_child(previous)
		_dish = null
		_porter = null
		_shift = null
	_site = Node3D.new()
	_site.name = "Quay"
	add_child(_site)
	var phase := float((key + "/quay").hash() % 4096) / 4096.
	var kit := Kit.new(stage, biome, phase * TAU)
	var floor_body := Footing.new()
	floor_body.install(stage, walk_layer, CONSOLE)
	_site.add_child(floor_body)
	kit.mount(_site, "extension")
	var device := kit.mount(_site, "beacon", CONSOLE)
	device.name = "Console"
	device.rotation.y = PI * .5
	_scanner = kit.mount(device, "sweep", Vector3(0, 1.824, .128), "", 85.)
	_lamp(Vector3(4.382, 1.477, 0), "65eeda", .53, 1.89)
	if stage > 0:
		kit.mount(_site, "fence")
		if stage == 1:
			_camp(kit)
		else:
			_exchange(kit)
		_shift = load(SHIFT).new()
		_shift.name = "Crew"
		_site.add_child(_shift)
		_shift.install(key, stage == 2, kit)
	if previous:
		previous.free()
	_time = .67 + phase * 2.39
	_next_pose = 0.
	_animate(_time, 0.)
	set_process(true)

func _camp(kit: Kit) -> void:
	var near_tent := kit.mount(_site, "tent%d" % kit.livery[2], Vector3(5.06, 0, 2.97))
	near_tent.name = "FieldTent"
	near_tent.rotation.y = PI * .5
	var far_tent := kit.mount(_site, "tent%d" % kit.livery[3], Vector3(7.4, 0, -2.97), kit.livery[1])
	far_tent.name = "BunkTent"
	far_tent.rotation.y = PI * .5
	kit.mount(_site, "camp")
	_dish = kit.mount(_site, "dish", Vector3(3.38, 3.107, -2.94))
	_lamp(Vector3(3.31, 1.17, 2.66), "ffd396", 1.13, 2.68)
	_lamp(Vector3(3.98, 1.297, -2.48), "ffddb7", .87, 2.37)

func _exchange(kit: Kit) -> void:
	kit.mount(_site, "watch")
	kit.mount(_site, "stall")
	kit.mount(_site, "eaves_" + kit.biome)
	_porter = Porter.new(_site, kit)
	_lamp(Vector3(5.766, 1.21, 2.072), "ffe1b5", .922, 2.62)
	_lamp(Vector3(3.185, 1.773, -2.11), "ffa667", 1.21, 3.37)
	_lamp(Vector3(6.146, 1.24, -1.958), "ffdeb1", .94, 2.42)

func _lamp(at: Vector3, tint: String, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_energy = energy
	lamp.light_color = Color(tint)
	lamp.omni_range = reach
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 11.
	lamp.distance_fade_length = 12.
	lamp.shadow_enabled = false
	_site.add_child(lamp)

func _process(delta: float) -> void:
	if not _site or not is_visible_in_tree():
		return
	_time += delta
	_next_pose -= delta
	if _next_pose > 0.:
		return
	var camera := get_viewport().get_camera_3d()
	var range_sq := .0
	if camera:
		range_sq = _site.to_global(CONSOLE).distance_squared_to(camera.global_position)
	_next_pose = .35 if range_sq > 85. * 85. else .083 if range_sq > 25. * 25. else .0
	_animate(_time, range_sq)

func _animate(t: float, range_sq: float) -> void:
	if _shift:
		_shift.visible = range_sq < 38. * 38.
	if range_sq > 85. * 85.:
		return
	_scanner.rotation.y = fposmod(1.73 * t, TAU)
	if _dish:
		_dish.rotation.y = .63 * sin(.627 * t)
	if _porter:
		_porter.pose(t)
	if _shift and _shift.visible:
		_shift.pose(t, _porter.motor.position.z if _porter else .0)
