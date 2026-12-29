# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Local-only waterworks. The host owns time, findings, actions and admission.
## The only simulation here is the visible travel of the sluice mechanism.
const P = preload("plan.gd")
const CUPOLA = preload("res://assets/frontier/copper_dam/cupola.res")
const ORRERY = preload("res://assets/frontier/copper_dam/orrery.res")
const PETALS := {
	"orchard": Color("ff9773"), "autumn": Color("ffd267"), "prism": Color("c4a4ff"),
	"fen": Color("ebb4ed"), "reed": Color("a9ec92"), "steppe": Color("ffb95e"),
	"ember": Color("ff7766"), "reef": Color("85dbff")
}
const TRAVEL := 2.11
var _stone := ShaderMaterial.new()
var _flow := ShaderMaterial.new()
var _gate: MeshInstance3D
var _vane: MeshInstance3D
var _wheel: MeshInstance3D
var _rack: MeshInstance3D
var _float: MeshInstance3D
var _bypass: MeshInstance3D
var _bed: StaticBody3D
var _lift := 0.
var _valve := 0.
var _datum := Vector3.INF
var _clock := 0.
var _phase := 0.
var _fixed := false
var _relief := false
var _seen := false
var _level := 1.

func build(spec: Dictionary) -> void:
	var entry: Dictionary = spec.get("entry",{})
	var seed_key := int(spec.get("seed",0))
	var biome := String(spec.get("biome",entry.get("biome","reed")))
	var blossom: Color = PETALS.get(biome,PETALS.reed)
	_stone.shader = preload("res://shaders/copper_dam/masonry.gdshader")
	_stone.set_shader_parameter("sun_depth",preload("res://assets/frontier/copper_dam/sun.res"))
	_stone.set_shader_parameter("granite",preload("res://assets/pier03/coast/granite.res"))
	_stone.set_shader_parameter("blossom",Vector3(blossom.r,blossom.g,blossom.b))
	_stone.set_shader_parameter("age",clampf(float(entry.get("age",6))/11.,.0,1.))
	_flow.shader = preload("res://shaders/copper_dam/current.gdshader")
	_flow.set_shader_parameter("ripples",preload("res://assets/pier03/coast/ripples.res"))
	_put(preload("res://assets/frontier/copper_dam/terrace.res"))
	_put(preload("res://assets/frontier/copper_dam/intake.res"))
	_put(preload("res://assets/frontier/copper_dam/instruments.res"))
	var mineral: bool = biome in ["ember","steppe","prism"] or entry.get("biome","") in ["ember","prism"]
	if mineral:
		_put(preload("res://assets/frontier/copper_dam/calcite.res"))
	else:
		_put(preload("res://assets/frontier/copper_dam/garden.res"))
	var caps := (seed_key+int(entry.get("mirror",false)))%4
	for i in 2:
		var tower := _put(ORRERY if caps & (1<<i) else CUPOLA)
		tower.name = "East" if i else "West"
		tower.position = Vector3((i*2-1)*P.PIER,9.26,-20.78)
	_gate = _put(preload("res://assets/frontier/copper_dam/leaf.res"))
	_vane = _put(preload("res://assets/frontier/copper_dam/vane.res"))
	_vane.position = P.VANE
	_wheel = _put(preload("res://assets/frontier/copper_dam/wheel.res"))
	_wheel.position = P.WHEEL
	_rack = _put(preload("res://assets/frontier/copper_dam/ram.res"))
	_float = _put(preload("res://assets/frontier/copper_dam/float.res"))
	var hand := _put(preload("res://assets/frontier/copper_dam/index.res"))
	hand.position = P.DIAL
	hand.rotation.z = -TAU*posmod(int(spec.get("notch",0)),8)/8.
	_put(preload("res://assets/frontier/copper_dam/cascade.res"),true)
	_put(preload("res://assets/frontier/copper_dam/glass.res"),true)
	_bypass = _put(preload("res://assets/frontier/copper_dam/races.res"),true)
	_collision(int(spec.get("layer",1<<19)))
	_fixed = bool(spec.get("fixed",false))
	_relief = bool(spec.get("relief",false))
	_lift = float(_fixed)
	_valve = float(_relief and not _fixed)
	_level = .0 if _fixed else 1.
	_phase = float(seed_key%480)*.2
	tick(.0,Vector3.ZERO,spec)

func _put(mesh: ArrayMesh, wet := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = mesh.resource_name.trim_prefix("CopperDam_")
	node.mesh = mesh
	node.material_override = _flow if wet else _stone
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if wet: node.extra_cull_margin = .32
	add_child(node)
	return node

func tick(dt: float, eye: Vector3, pose: Dictionary) -> void:
	if not eye.is_finite() or not _gate: return
	if _datum!=global_position:
		_datum = global_position
		_stone.set_shader_parameter("datum",_datum)
	_fixed = bool(pose.get("fixed",_fixed))
	_relief = bool(pose.get("relief",_relief))
	_seen = bool(pose.get("found",_seen))
	_level = clampf(float(pose.get("water",_level)),0.,1.)
	var step := maxf(0.,dt)
	_lift = move_toward(_lift,float(_fixed),step*.61)
	_valve = move_toward(_valve,float(_relief and not _fixed),step*1.25)
	# Integrate through the neutral point. A reversal never teleports
	# crests or resets the free-running trickle down the bypass.
	var rise := smoothstep(0.,1.,_lift)
	var relief := smoothstep(0.,1.,_valve)
	var speed := lerpf(-1.95+relief*1.14,2.56,rise)
	_clock = fposmod(_clock+step,48.)
	_phase = fposmod(_phase+step*speed,96.)
	_gate.position = P.HEAD+Vector3.UP*(.50+TRAVEL*rise-.31*relief)
	_vane.rotation.z = PI*rise
	_wheel.rotation.z = .21-TAU*(1.4*rise-.19*relief)
	_rack.position = P.WHEEL+Vector3(.982,.124+.64*rise-.095*relief,-.244)
	_float.position = P.STAFF+Vector3.UP*((_level-.5)*1.22)
	_bypass.visible = relief>.025
	_stone.set_shader_parameter("works",Vector4(rise,relief,float(_seen),_clock))
	_flow.set_shader_parameter("run",Vector4(_phase,_clock,rise,relief))
	_flow.set_shader_parameter("direction",clampf(speed,-1.,1.))

func points() -> Dictionary:
	return P.PLACES.duplicate()

func lens(key: String) -> Transform3D:
	var origin := Vector3(3.92,2.97,3.51)
	var subject := Vector3(4.96,3.33,-17.4)
	match key:
		"clue":
			origin = Vector3(-5.90,1.74,.64)
			subject = Vector3(-5.27,1.09,-2.84)
		"station":
			origin = Vector3(5.61,1.37,-.65)
			subject = Vector3(6.30,1.14,-4.21)
	return Transform3D(Basis.IDENTITY,origin).looking_at(subject,Vector3.UP)

func contains(at: Vector3) -> bool:
	return at.is_finite() and absf(at.x)<=P.HALF and at.z>=P.RAIL and at.z<=P.BACK \
		and at.y>=-.42 and at.y<=4.65

func _collision(layer: int) -> void:
	_bed = StaticBody3D.new()
	_bed.name = "Masonry"
	_bed.collision_layer = layer
	_bed.collision_mask = 0
	add_child(_bed)
	var span := P.BACK-P.RAIL
	var centre := (P.BACK+P.RAIL)*.5
	_box(Vector3(0,-.51,centre),Vector3(2.*P.HALF,1.02,span))
	# The invisible continuation above the rails stops a jumping visitor
	# from reaching the foundations and turbine pits beyond the terrace.
	for s: float in [-1.,1.]:
		_box(Vector3((P.HALF+.15)*s,2.55,centre),Vector3(.30,5.34,span+.60))
		_box(Vector3(0,2.55,centre+(span*.5+.15)*s),Vector3(2.*P.HALF,5.34,.30))
		_box(Vector3(4.08*s,1.73,P.ARCH),Vector3(1.28,3.46,1.70))
		_box(Vector3(3.52*s,4.40,P.ARCH),Vector3(1.46,1.94,1.56))
	_box(Vector3(0,6.16,P.ARCH),Vector3(8.96,1.76,1.56))
	_box(P.GAUGE_BASE+Vector3.UP*1.245,Vector3(2.70,2.49,1.51))
	_box(P.ENGINE_BASE+Vector3.UP*1.265,Vector3(2.70,2.53,1.52))

func _box(p: Vector3, dimensions: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = dimensions
	var box := CollisionShape3D.new()
	box.shape = shape
	box.position = p
	_bed.add_child(box)
