# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The room owns time, sound, recipes and interaction. This service only
## reads observations and moves the same physical equipment throughout.
const Plumes = preload("plumes.gd")
const HOMES := ["orchard","autumn","reed","prism","fen","steppe","ember"]
const MIXES := ["fruit","leaves","berry"]
const HOB := Vector3(-3.52,.885,.80)
const BUFFET := Vector3(3.52,.885,.80)
const TABLE := Vector3(0.,.761,-1.38)
const SIGHT := 1.016
const PIVOT := Vector3(-.589,.233,-.098)
const SPOUT := Vector3(.0,.082,.178)
const BOWL := Vector3(-.589,.097,.208)
const SETTLED := 2.55

var _paint: ShaderMaterial
var _silk: ShaderMaterial
var _mist: MeshInstance3D
var _cover: MeshInstance3D
var _meal: MeshInstance3D
var _mixes: Array[MeshInstance3D] = []
var _layer := 1
var _time := .0
var _day := .75
var _stage := 0
var _pour := SETTLED
var _hand := .0
var _ready := false
var _choice := -1
var _fresh := true


func _part(mesh: Mesh, title: String, spot: Vector3, turn := .0) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = mesh
	item.layers = _layer
	item.position = spot
	item.rotation.y = turn
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.material_override = _paint
	add_child(item)
	return item


func build(spec: Dictionary) -> void:
	drop()
	name = "KettleService"
	var biome: String = spec.get("biome", "orchard")
	if not biome in HOMES:
		biome = "orchard"
	var service: Resource = load("res://assets/frontier/kettle/"+biome+".res")
	var shapes: Dictionary = service.get_meta("parts")
	_layer = clampi(spec.get("light", 1), 1, (1<<20)-1)
	var seed_value: int = spec.get("seed", 1)
	var stamp := str(spec.get("craft","")) + "/" + str(spec.get("style",""))
	var glaze := Vector3(posmod(seed_value,439)/439., posmod(stamp.hash(),193)/193.,
		posmod(seed_value/37, 113)/113.)
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/kettle/glaze.gdshader")
	_paint.set_shader_parameter(&"house", glaze)
	_part(shapes.hob, "Hob", HOB, SIGHT)
	_part(shapes.pantry, "Pantry", BUFFET, -PI*.5)
	_part(shapes.table, "Service", TABLE)
	_cover = _part(shapes.cover, "Bell", TABLE)
	_meal = _part(shapes.feast, "Platter", TABLE)
	for key: String in MIXES:
		_mixes.append(_part(shapes[key], key.capitalize(), TABLE))
	_silk = ShaderMaterial.new()
	_silk.shader = preload("res://shaders/kettle/steam.gdshader")
	_silk.render_priority = 2
	_mist = _part(Plumes.make(HOB, SIGHT, BUFFET, TABLE), "Vapour", Vector3.ZERO)
	_mist.custom_aabb = AABB(Vector3(-4.,.74,-2.08),Vector3(7.96,1.63,3.95))
	_mist.material_override = _silk
	_day = clampf(spec.get("day", .75), .0, 1.)
	_stage = clampi(spec.get("stage", 0), 0, 2)
	_time = glaze.x*TAU
	_apply(.0, spec)
	_fresh = true


func tick(dt: float, _eye_global: Vector3, state: Dictionary) -> void:
	if not _paint or not is_finite(dt) or dt < .0:
		return
	_apply(dt,state)


func _apply(dt: float, state: Dictionary) -> void:
	_time += dt
	var day := clampf(state.get("day", _day), .0, 1.)
	var stage := clampi(state.get("stage", _stage), 0, 2)
	var heat := clampf(state.get("heat", .0), .0, 1.)
	var turn := clampf(state.get("stirring", .0), .0, 1.)
	var active := 1. if state.get("tending", false) else .0
	var toast := clampf(state.get("toast", .0), .0, 1.)
	var choice := clampi(state.get("flavour", -1), -1, 2)
	var served: bool = state.get("ready", false)
	if _fresh or choice != _choice or served != _ready:
		_cover.visible = not served
		_meal.visible = served
		for i in _mixes.size():
			_mixes[i].visible = served and i == choice
		# Restoring a laid table must not replay the balancing pour.
		if _fresh or not served:
			_pour = SETTLED
		elif not _ready:
			_pour = .0
		_choice = choice
		_ready = served
	_hand = active if _fresh else move_toward(_hand,active,dt*5.)
	_fresh = false
	_pour = minf(SETTLED, _pour+dt)
	var tilt := .635*smoothstep(.0,.53,_pour)*(1.-smoothstep(1.83,SETTLED,_pour))
	var flow := smoothstep(.35,.57,_pour)*(1.-smoothstep(1.72,1.94,_pour))
	var full := smoothstep(.43,1.96,_pour) if served else .0
	var tea := BOWL-Vector3.UP*.058*(1.-full)
	var outlet := PIVOT+SPOUT.rotated(Vector3.RIGHT,tilt)
	var dial := clampf(state.get("degrees", heat*100.), .0, 100.)*.01
	var hot := smoothstep(.26,.97,heat)
	_paint.set_shader_parameter(&"fire",Vector4(_time,heat,turn*TAU,_hand))
	_paint.set_shader_parameter(&"supper",Vector4(day,float(choice),float(stage),toast))
	_paint.set_shader_parameter(&"balance",Vector4(tilt,full,dial,float(served)))
	var hiss := (hot*.91+_hand*.12*heat)*(.49 if served else 1.)
	_silk.set_shader_parameter(&"boil",Vector4(_time,hiss,float(served),flow))
	if hiss>.001 or served:
		_silk.set_shader_parameter(&"lip",TABLE+outlet)
		_silk.set_shader_parameter(&"bowl",TABLE+tea)
		_silk.set_shader_parameter(&"tint",Vector3(day,float(choice),toast))


func drop() -> void:
	for part in get_children():
		part.free()
	_mixes.clear()
	_mist = null
	_cover = null
	_meal = null
	_paint = null
	_silk = null
	_pour = SETTLED
	_hand = .0
	_time = .0
	_choice = -1
	_ready = false
	_fresh = true
