# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The host owns the berth, layer assignment, progress, heave and reward.
## All public points are metres in the common deck, before the island transform.
const Drive := preload("linkage.gd")
const Kit := preload("../frontier_art/kit.gd")
const Brass := preload("res://shaders/cargowinch/brass.gdshader")
const ROOT := "res://assets/frontier/cargowinch/"
const HELM := Drive.HELM
# Same punches as the island landing pad and same ordering as Manifest.ROLES.
const CRESTS := ["fen", "reed", "orchard", "autumn", "prism", "ember", "steppe"]
const SHIPMENTS := ["cuttings", "impeller", "survey", "bakery", "post", "optics"]

var load_base := Drive.LIGHTER
var hook := Drive.LIGHTER + Drive.BEARING
var _drive := Drive.new()
var _paint: ShaderMaterial
var _goods: MeshInstance3D
var _seated: CollisionShape3D
var _open := false
var _last := Vector2.INF


func build(spec: Dictionary) -> Node3D:
	if _paint:
		return self
	name = "Derrick"
	var biome: String = spec.biome if spec.biome in CRESTS else "orchard"
	var colours: Array = Kit.LIVERY[biome]
	_paint = ShaderMaterial.new()
	_paint.shader = Brass
	_paint.set_shader_parameter(&"paint", Kit._rgb(colours[0]))
	_paint.set_shader_parameter(&"trim", Kit._rgb(colours[1]))
	_paint.set_shader_parameter(&"crest", float(CRESTS.find(biome)))
	_paint.set_shader_parameter(&"stamps", ImageTexture.create_from_image(load("res://assets/pad/pad_stamps.res") as Image))
	_paint.set_shader_parameter(&"grain", Kit.Wharf._map("grain"))
	var machine := _place("derrick")
	# Enclose the whole moving jib and sling. The pallet contents have
	# their own tight bounds and move with the level bottom of the load.
	machine.custom_aabb = AABB(Vector3(.85, -.6, -9.25), Vector3(7.8, 9.06, 8.87))
	_work_light(machine)
	_goods = _place(SHIPMENTS[spec.role])
	_fence(spec.layer)
	set_open(spec.open)
	return self


func _place(key: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = key.to_pascal_case()
	part.mesh = load(ROOT + key + ".res") as ArrayMesh
	part.material_override = _paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.lod_bias = .76
	add_child(part)
	return part


func _work_light(machine: MeshInstance3D) -> void:
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.position = Vector3(1.12, 1.718, -2.41)
	lamp.light_color = Color("ffcb83")
	lamp.light_energy = .84
	lamp.light_specular = .17
	lamp.omni_range = 3.48
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 8.
	lamp.distance_fade_length = 4.
	machine.add_child(lamp)


func _fence(layer: int) -> void:
	# A continuous L-shaped bed, following the actual wheel, pipe chest,
	# cradle, plinth and kingpost. No wall across the pilot's sightline.
	var body := StaticBody3D.new()
	body.name = "Machinery"
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)
	_guard(body, .88, 2.06, -3.34, -2.26, 1.53)
	_guard(body, .98, 1.91, -2.65, -2.26, 2.01)
	_guard(body, 1.94, 3.76, -3.29, -1.86, .84)
	_guard(body, 1.94, 3.66, -1.86, -.42, .86)
	_guard(body, 3.56, 5.74, -5.47, -2.41, 1.88)
	_guard(body, 3.86, 5.44, -5.14, -3.56, 4.82)
	_seated = _guard(body, 2.15, 3.44, -1.72, -.56, 1.28)


func _guard(body: StaticBody3D, left: float, right: float, back: float, front: float, top: float) -> CollisionShape3D:
	var solid := BoxShape3D.new()
	solid.size = Vector3(right - left, top, front - back)
	var shape := CollisionShape3D.new()
	shape.position = Vector3(left + right, top, back + front) * .5
	shape.shape = solid
	body.add_child(shape)
	return shape


func set_open(value: bool) -> void:
	_open = value
	pose(1. if value else 0.)


func pose(progress: float, heave: float = 0.) -> void:
	var p := 1. if _open else clampf(progress, 0., 1.)
	var input := Vector2(p, heave if p < .30 else 0.)
	if input == _last or not _paint:
		return
	# The curb remains solid at all times. Raise the contact surface only
	# when the rigid cargo has come to rest. No moving bodies over the boat.
	var moving := p < .90
	if _seated.disabled != moving:
		_seated.disabled = moving
	_last = input
	_drive.solve(p, input.y)
	load_base = _drive.frames[Drive.Joint.SLING].origin
	hook = _drive.frames[Drive.Joint.HEAD].origin
	_goods.position = load_base
	_paint.set_shader_parameter(&"part", _drive.palette)
	_paint.set_shader_parameter(&"stroke", Vector3(p, _drive.elevation, _drive.payout))


func grip(side: int) -> Vector3:
	return _drive.frames[Drive.Joint.WHEEL] * Vector3(.235 * signi(side), 0, .326)
