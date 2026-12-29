# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The water clock, local to the old intake. All coordinates are metres in
## this node. The caller supplies the field sky, light, layers and live pose.
const Walkway := preload("walkway.gd")
const Kit := preload("../frontier_art/kit.gd")
const Bronze := preload("res://shaders/copper_drive/bronze.gdshader")
const River := preload("res://shaders/copper_drive/water.gdshader")
const Radiance := preload("res://shaders/copper_drive/corona.gdshader")
const ROOT := "res://assets/frontier/copper_drive/"
const CRESTS := ["fen","reed","orchard","autumn","prism","ember","steppe"]
const CANOPIES := ["orchid","vane","wave"]
const STOPS := {
	"door":Vector3(0,0,7), "clue":Vector3(-3.65,0,-3.75),
	"station":Vector3(2.8,0,-3.85), "vista":Vector3(4.9,0,.35)
}
const CENTRE := Vector3(0,0,-3.75)
const FACE := Vector3(0,2.23,-6.19)
const SUN := Vector3(0,8.32,-10.36)
const TRUNNION := .145
const STEP := TAU/8.
const HANDLE_DROP := 1.03
const SIGHT := FACE+Vector3(2.876,.71,.115)
# The foundry simplifies disconnected enamel and gold first. Keep the
# indexed pieces and pressure lamps intact from the lower approach as well
# as the close-up. Large structures and small weights have separate LODs.
const DETAIL := {
	"bay":3.86, "pendant":2.48, "supports":1.36, "bed":2.69, "gate":1.44,
	"dial":1.56, "hand":2., "fork":1.98, "pinion":1.41, "crank":1.66,
	"gauge":1.64, "shutter":2.31, "brake":1.62, "shoe":1.58, "carriage":1.8,
	"outer":1.22, "inner":1.17, "rose":1.3, "sun":1.05, "sluice":1.81
}

var _walk: Walkway
var _bronze: ShaderMaterial
var _river: ShaderMaterial
var _light: OmniLight3D
var _glow: ShaderMaterial
var _shaft := {}
var _seed := 0
var _notch := 0
var _target := 0
var _fixed := false
var _relief := false
var _orbit := 0.
var _flow := 0.
var _wave := 0.
var _idle := 0.
var _crank_angle := 0.


func points() -> Dictionary:
	return STOPS.duplicate()


func lens(key: String) -> Transform3D:
	# At 50° vertical the station lens projects a true circle. The clue
	# lens looks just over the pilot's shoulder to the brake pivot.
	match key:
		"station":
			return Transform3D(Basis.IDENTITY,Vector3(1.95,1.25,2.80))
		"clue":
			return Transform3D(Basis(Vector3.RIGHT,-.11),Vector3(-2.02,2.286,.396))
		"vista":
			# From the west landing, the bridge leads the eye to the sun.
			return Transform3D(Basis(Vector3.UP,-.85)*Basis(Vector3.RIGHT,-.206),
				Vector3(-10.15,9.479,3.65))
	return Transform3D(Basis.IDENTITY,Vector3(0,1.61,8.69))


func contains(at: Vector3) -> bool:
	return _walk != null and _walk.contains(at)


func build(spec: Dictionary) -> void:
	if _walk:
		return
	name = "IntakeClock"
	_seed = int(spec.get("seed",str(spec.get("key","")).hash())) & 0x7fffffff
	_notch = posmod(int(spec.get("notch",0)),8)
	_target = posmod(int(spec.get("target",0)),8)
	_fixed = spec.get("fixed",false)
	_relief = spec.get("relief",false)
	_orbit = (_seed % 997) * (TAU/997.)
	_wave = (_seed % 239) * (TAU/239.)
	_materials(str(spec.get("biome","orchard")))
	_architecture(int(spec.get("layer",1<<19)))
	_instruments()
	_spheres()
	_waterworks()
	tick(0.,STOPS.door,spec)


func _materials(biome: String) -> void:
	if biome not in CRESTS:
		biome = "orchard"
	_bronze = ShaderMaterial.new()
	_bronze.shader = Bronze
	_bronze.set_shader_parameter(&"paint",Kit._rgb(Kit.LIVERY[biome][0]))
	_bronze.set_shader_parameter(&"trim",Kit._rgb(Kit.LIVERY[biome][1]))
	_bronze.set_shader_parameter(&"crest",float(CRESTS.find(biome)))
	_bronze.set_shader_parameter(&"stamps",ImageTexture.create_from_image(load("res://assets/pad/pad_stamps.res") as Image))
	_bronze.set_shader_parameter(&"shadow",ImageTexture.create_from_image(load(ROOT+"contact.res") as Image))
	var grain := Kit.Wharf._map("grain")
	_bronze.set_shader_parameter(&"grain",grain)
	_river = ShaderMaterial.new()
	_river.shader = River
	_river.set_shader_parameter(&"grain",grain)
	_glow = ShaderMaterial.new()
	_glow.shader = Radiance


func _mount(key: String, at := Vector3.ZERO, bias := .69, coat: ShaderMaterial = null) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = key.to_pascal_case()
	piece.mesh = load(ROOT+key+".res") as ArrayMesh
	piece.material_override = coat if coat else _bronze
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.lod_bias = DETAIL.get(key,bias)
	piece.position = at
	add_child(piece)
	return piece


func _joint(key: String, at: Vector3, id := "", coat: ShaderMaterial = null) -> MeshInstance3D:
	var piece := _mount(key,at,.78,coat)
	if not id.is_empty():
		piece.name = id.to_pascal_case()
	_shaft[key if id.is_empty() else id] = piece
	return piece


func _architecture(layer: int) -> void:
	var court := _mount("court")
	# Eight flush windows share one transparent surface over the water.
	court.material_override = null
	court.set_surface_override_material(0,_bronze)
	var windows := StandardMaterial3D.new()
	windows.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	windows.albedo_color = Color(.49,.895,.98,.16)
	windows.roughness = .19
	windows.cull_mode = BaseMaterial3D.CULL_DISABLED
	court.set_surface_override_material(1,windows)
	_walk = Walkway.new()
	add_child(_walk)
	_walk.build(court.mesh,layer)
	_mount("gate")
	_mount("bridge")
	_mount("supports")
	_mount("bed")
	_mount("weir")
	var roof: String = CANOPIES[_seed % CANOPIES.size()]
	for i in 12:
		var along := Basis(Vector3.UP,i*TAU/12.)
		_mount("bay",CENTRE).basis = along
		_mount(roof,CENTRE,1.61).basis = along
		if (i+(_seed >> 3))%2==0:
			_mount("pendant",CENTRE).basis = along


func _instruments() -> void:
	_mount("dial",FACE)
	_joint("wheel",FACE)
	_joint("hand",FACE+Vector3.BACK*.334)
	var clip := _mount("fork",FACE+Vector3.BACK*.261)
	clip.rotation.z = -STEP*_notch
	_joint("carriage",FACE)
	_joint("pinion",FACE)
	_joint("brake",FACE)
	_joint("shoe",FACE,"upper")
	_joint("shoe",FACE,"lower").rotation.z = PI
	_joint("gauge",FACE)
	_joint("shutter",SIGHT)
	# Both take-offs are on the 3 m pitch circle of the wheel/pinion pair.
	var hub := FACE+Vector3(sqrt(9.-HANDLE_DROP*HANDLE_DROP),-HANDLE_DROP,0)
	_crank_angle = atan2(hub.x,-HANDLE_DROP)
	_joint("pinion",hub,"input")
	_joint("crank",hub+Vector3.BACK*.839)


func _spheres() -> void:
	for key: String in ["outer","inner","blue","red","sun","rose"]:
		_joint(key,SUN)
	var veil := _mount("corona",SUN,.64,_glow)
	veil.extra_cull_margin = 2.71
	_light = OmniLight3D.new()
	_light.name = "Solstice"
	_light.position = SUN
	_light.light_color = Color("ffb86d")
	_light.omni_range = 8.95
	_light.light_specular = .28
	_light.shadow_enabled = false
	add_child(_light)


func _waterworks() -> void:
	_joint("pool",CENTRE,"",_river)
	for s in [-1,1]:
		var wheel := _joint("paddle",Vector3(3.18*s,.724,-12.32),"east" if s>0 else "west")
		wheel.rotation.x = s*.12
		_mount("fall",Vector3(3.18*s,4.49,-14.48),.85,_river)
	_joint("fall",Vector3(0,4.49,-14.48),"bypass",_river)
	_joint("sluice",Vector3(0,5.15,-14.48))


func tick(dt: float, eye: Vector3, pose: Dictionary) -> void:
	if not _walk:
		return
	var fixed: bool = pose.get("fixed",_fixed)
	var bypass: bool = pose.get("relief",_relief) and not fixed
	var brake: bool = pose.get("brake",false)
	var seen: bool = pose.get("found",false)
	var tide := clampf(float(pose.get("water",0. if fixed else 1.)),0.,1.)
	var effort := clampf(float(pose.get("effort",0.)),0.,1.)
	var progress := clampf(float(pose.get("progress",0.)),0.,1.)
	var detent := _target if fixed else (_target+3)%8
	var angle := fposmod(float(pose.get("angle",detent)),8.)*STEP
	# No engine time uniforms. Water still moves under the locked brake,
	# but holding the input angle and setting the brake arrests the rings.
	var elapsed := maxf(0.,dt)
	var run := .083 if fixed else (.039 if bypass else -.057)
	_flow = fposmod(_flow+elapsed*run,TAU)
	_wave = fposmod(_wave+elapsed*.212,TAU)
	if not brake:
		_orbit = fposmod(_orbit+elapsed*(run+signf(run)*.066*effort),TAU)
		_idle = fposmod(_idle+elapsed*2.3*run,TAU)
	_drive(angle,brake,fixed,tide)
	_sky(angle,fixed,bypass)
	_shaft.pool.position.y = lerpf(-.823,-.396,tide)
	_shaft.west.rotation.x = _flow*3.-.12
	_shaft.east.rotation.x = _flow*3.+.12
	_shaft.bypass.visible = bypass
	# One motion opens both the large spillway and its local repeater.
	var lift := 1.16 if bypass else .0
	_shaft.sluice.position.y = 5.15+lift
	_shaft.shutter.position.y = SIGHT.y+lift
	var supply := 1. if fixed else (.5 if bypass else 0.)
	_river.set_shader_parameter(&"race",Vector4(_flow,_wave,tide,supply))
	_bronze.set_shader_parameter(&"drive",Vector4(float(brake),supply,float(seen),progress))
	_bronze.set_shader_parameter(&"phase",Vector3(_wave,_flow,effort))
	_glow.set_shader_parameter(&"fire",Vector2(_wave,supply))
	_light.light_energy = .43+.94*supply
	_light.visible = eye.distance_squared_to(SUN)<27.*27.


func _drive(angle: float, brake: bool, fixed: bool, tide: float) -> void:
	# Looking along -Z, -angle around +Z is clockwise. The neighbouring
	# tooth occupies a half-pitch space on the line joining the two bores.
	_shaft.hand.rotation.z = -angle
	_shaft.wheel.rotation.z = -angle
	_shaft.crank.rotation.z = 2.*angle
	_shaft.input.rotation.z = 2.*angle + PI/20. - 3.*_crank_angle
	var hub := FACE+Vector3.LEFT*(3. if fixed else 3.52)
	_shaft.carriage.position = hub
	_shaft.pinion.position = hub
	_shaft.pinion.rotation.z = PI/20. + (angle*2. if fixed else _idle)
	var throw_y := .0 if brake else .182
	_shaft.upper.position = hub+Vector3(0,throw_y,.21)
	_shaft.lower.position = hub+Vector3(0,-throw_y,.21)
	_shaft.brake.position = hub+Vector3(-.855,-.947,.529)
	_shaft.brake.rotation.z = .34 if brake else -1.804
	_shaft.gauge.position = FACE+Vector3(4.166,-1.31+tide*1.54,-.067)


func _sky(angle: float, fixed: bool, bypass: bool) -> void:
	# Two trunnions on X support the outer meridian. Opposed pins along
	# its own Y axis carry the second gallery and the orrery's sun.
	var axle := Basis(Vector3.BACK,TRUNNION)
	var outer := axle * Basis(Vector3.RIGHT,.81+.24*sin(_orbit*2.+angle))
	var inner := outer * Basis(Vector3.UP,1.183+.23*cos(_orbit*3.-angle))
	_shaft.outer.basis = outer
	_shaft.inner.basis = inner
	_shaft.blue.basis = outer*Basis(Vector3.BACK,1.08-angle-_orbit*2.)
	_shaft.red.basis = inner*Basis(Vector3.BACK,-.95+angle*2.+_orbit*5.)
	_shaft.sun.basis = inner*Basis(Vector3.RIGHT,_orbit*4.-angle)
	var radius := 1. if fixed else (.781 if bypass else .566)
	_shaft.rose.basis = outer*Basis(Vector3.BACK,_orbit)*radius
