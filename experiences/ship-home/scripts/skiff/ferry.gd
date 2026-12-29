# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Atlas coasters. The harbour owns flight, interaction and the clock.
## All sockets and bearings remain in this node's local metre frame.
const PATH := "res://assets/frontier/skiff/"
const JOBS := {
	"cinder": ["slip","blower","derricks","return_line"],
	"prism": ["transit","heliograph","harmonic","duplex"],
	"sounding": ["dewar","nautilus","manifold","collector"]
}
const GALLERIES := ["orchard","gardens","freight","parcels","timetable","watch"]
const LIVERIES := {
	"orchard": Vector3(.35,.805,.416), "autumn": Vector3(1.,.582,.156),
	"reed": Vector3(.188,.769,.701), "prism": Vector3(.502,.603,1.),
	"fen": Vector3(.689,.497,.959), "steppe": Vector3(.929,.735,.307),
	"ember": Vector3(1.,.321,.174)
}
const CLEAR := Vector3(4.5,3.,6.5)
const GUIDE_RADIUS := .72
const LANDING_RADIUS := .37
const BOOT := Vector2(2.584,-.912)
const JOINT := Vector2(2.637,-.056)
const HATCH_Z := -2.35
const FERRIES := ["cinder","prism","sounding"]
const PAINT = preload("res://shaders/skiff/skin.gdshader")
const VEIL = preload("res://shaders/skiff/windscreen.gdshader")

var _biome := ""
var _parts: Array[MeshInstance3D] = []
var _skin: ShaderMaterial
var _glass: ShaderMaterial
var _stage := 0
var _hand := 1.
var _time := .0
var _shaft := .0
var _phase := .0
var _new := true


static func sockets(_spec: Dictionary) -> Dictionary:
	return {"port":Vector3(-3.6,0.,.7),"upper":Vector3(0.,2.,0.),
		"starboard":Vector3(3.6,0.,.7)}


static func castings(spec: Dictionary) -> PackedStringArray:
	var family: String = spec.get("family","sounding")
	if not JOBS.has(family):
		family = "sounding"
	var work := String(spec.get("work","")).trim_prefix(family+"_")
	var gallery := String(spec.get("gallery","")).trim_prefix("gallery_")
	var biome := String(spec.get("biome",""))
	if work not in JOBS[family]:
		work = JOBS[family][0]
	if gallery not in GALLERIES:
		gallery = "watch"
	if not LIVERIES.has(biome):
		biome = "orchard"
	return PackedStringArray([family,"airlocks",family+"_"+work,"gallery_"+gallery,
		"hold_"+biome,family+"_glass"])


func build(spec: Dictionary) -> void:
	drop()
	var list := castings(spec)
	var serial: int = spec.get("seed",0)
	var mask := clampi(spec.get("light",1),1,(1<<20)-1)
	var yard := FERRIES.find(list[0])
	_phase = TAU*posmod(serial,617)/617.
	_stage = clampi(spec.get("stage",0),0,2)
	_hand = -1. if spec.get("hand",1)<0 else 1.
	_skin = ShaderMaterial.new()
	_skin.shader = PAINT
	_glass = ShaderMaterial.new()
	_glass.shader = VEIL
	_skin.set_shader_parameter(&"registry",Vector4(yard,_hand,_phase,
		float(posmod(serial,19))))
	_biome = list[4].trim_prefix("hold_")
	_skin.set_shader_parameter(&"stripe",LIVERIES[_biome])
	for key: String in list:
		var piece := MeshInstance3D.new()
		piece.name = key.to_pascal_case()
		piece.layers = mask
		piece.mesh = load(PATH+key+".res") as ArrayMesh
		piece.material_override = _glass if key.ends_with("_glass") else _skin
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Keep the book-fold ramp and turning machinery inside the
		# renderer's bounds, including the far end of a half-turn.
		if key=="airlocks":
			piece.custom_aabb = AABB(Vector3(-4.4,-2.66,-3.8),Vector3(8.8,4.73,5.62))
		elif key==list[2] or key==list[3]:
			piece.extra_cull_margin = .49
		elif key==list[0]:
			piece.extra_cull_margin = .36
		piece.lod_bias = .78 if key==list[4] else 1.
		add_child(piece)
		_parts.append(piece)
	tick(.0,Vector3.ZERO,{})
	_new = true


func origin(biome: String) -> bool:
	if not _skin or not LIVERIES.has(biome):
		return false
	if _biome==biome:
		return true
	var mesh := load(PATH+"hold_"+biome+".res") as ArrayMesh
	if not mesh:
		return false
	# This is a livery and exterior equipment casting. Changing it does
	# not reset the pilotage clock or rebuild the articulated airlock.
	_parts[4].mesh = mesh
	_parts[4].name = ("hold_"+biome).to_pascal_case()
	_skin.set_shader_parameter(&"stripe",LIVERIES[biome])
	_biome = biome
	return true


func tick(dt: float, _eye_global: Vector3, state: Dictionary) -> void:
	if not _skin or not is_finite(dt) or dt<.0:
		return
	var held: bool = state.get("hold",false)
	var run := clampf(state.get("run",.0),.0,1.)
	var drive := .0 if held else clampf(state.get("thrust",.0),.0,1.)
	var lock := clampf(state.get("lock",.0),.0,1.)
	var door := clampf(state.get("door",.0),.0,1.)
	var pulse := clampf(state.get("pulse",.0),.0,1.)
	var stage := clampi(state.get("stage",_stage),0,2)
	var choice := clampi(state.get("selected",-1),-1,2)
	var lamps: Vector3 = state.get("lamps",Vector3.ZERO)
	lamps = lamps.clamp(Vector3.ZERO,Vector3.ONE)
	var brake := smoothstep(.62,.91,run)*(1.-smoothstep(.95,1.,run)) if not held else .0
	drive *= (1.-lock)*(1.-brake*.546)
	_time = state.get("clock",_time+dt)
	if _new:
		_shaft = _phase
		_new = false
	if not held and dt>.0:
		_shaft = fposmod(_shaft+dt*(.71+drive*5.3)*(1.-lock),TAU*10.)
	# A stage change alters the arrival and cabin lamps. No material or
	# geometry replacement is needed when the passage resumes.
	var engine := Vector4(_time,drive,brake,_shaft)
	_skin.set_shader_parameter(&"engine",engine)
	_glass.set_shader_parameter(&"engine",engine)
	_skin.set_shader_parameter(&"orders",Vector4(run,lock,door,pulse))
	_skin.set_shader_parameter(&"banks",Vector4(lamps.x,lamps.y,lamps.z,choice))
	_skin.set_shader_parameter(&"stage",float(stage))


func drop() -> void:
	for item in _parts:
		if is_instance_valid(item):
			item.free()
	_parts.clear()
	_biome = ""
	_skin = null
	_glass = null
	_new = true
	_time = .0
	_shaft = .0
	_phase = .0
