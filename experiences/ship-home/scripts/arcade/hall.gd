# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Town office, lower street. One assembly for the current visit only.
## Stalls, people, prompts, shifts, sound and travel remain with the caller.
const Wharf := preload("res://scripts/pier03/wharf/wharf.gd")
const Lamps := preload("res://scripts/lantern/lanterns.gd")
const Finish := preload("res://shaders/arcade/arcade.gdshader")
const Mosaic := preload("res://shaders/arcade/mosaic.gdshader")
const ART := "res://assets/frontier/arcade/"
const SIDES := [-1.,1.]
const STYLES := ["terrace","basin","estuary"]
const LAYOUTS := ["gallery","mews","elbow"]
const CRAFTS := ["council","research","nursery","range","mine","fishery",
	"glass","loom","homes","coolant","lodge","exchange"]
# Lacquer, secondary glaze, foliage, transmitted skylight.
const GLAZES := {
	"orchard":["23736a","dc4c31","90ca55","9adef1"],
	"autumn":["934031","e99033","ef8541","ffcca4"],
	"steppe":["27718c","ea6c33","dbb642","ffdb9d"],
	"reed":["336f47","de7637","9bcd54","94efde"],
	"fen":["274572","45ccac","57b697","79d4cf"],
	"prism":["375794","70c6da","81f7e8","a9beff"],
	"ember":["762e43","ef6537","ffa042","ffa071"]
}
const REVEAL := [0.,.29,.48,1.,1.,.77]
var _received_shift := false
var _room: Node3D
var _body: StaticBody3D
var _finish: ShaderMaterial
var _floor: ShaderMaterial
var _layer: int
var _light: int
var _turn := 0.
var _phase := Vector3(-1.,-1.,-1.)
var _hood := Vector3.ZERO
var _day := -1.


static func bay(slot: int) -> Transform3D:
	match slot:
		0: return Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-4.,0.,.10))
		1: return Transform3D(Basis.IDENTITY,Vector3(0.,0.,-3.35))
		2: return Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(4.,0.,.10))
		_: return Transform3D.IDENTITY


static func _ink(code: String) -> Vector3:
	var c := Color(code)
	return Vector3(c.r,c.g,c.b)


static func _texture(key: String) -> ImageTexture:
	return ImageTexture.create_from_image(load(ART+key+".res") as Image)


func _mount(key: String, material: ShaderMaterial) -> void:
	var node := MeshInstance3D.new()
	node.name = key
	node.layers = _light
	node.mesh = load(ART+key+".res") as ArrayMesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if key=="shifts" or key=="return":
		node.extra_cull_margin = .45
		node.lod_bias = 1.45
	_room.add_child(node)


func build(spec: Dictionary) -> void:
	if _room:
		return
	_room = Node3D.new()
	_room.name = "Arcade"
	add_child(_room)
	_layer = spec.layer
	_light = spec.light
	var style := maxi(0,STYLES.find(spec.style))
	var layout := maxi(0,LAYOUTS.find(spec.layout))
	var biome: String = spec.biome if GLAZES.has(spec.biome) else "orchard"
	var guild := maxi(0,CRAFTS.find(spec.craft))
	var colours: Array = GLAZES[biome]
	var dye := float(posmod(spec.seed,23))*.006
	var base := _ink(colours[0]).lerp(_ink(colours[1]),dye)
	var trim := _ink(colours[1]).lerp(Vector3(1.,.908,.662),dye)
	_finish = ShaderMaterial.new()
	_finish.shader = Finish
	_finish.set_shader_parameter("leaf",_ink(colours[2]))
	_finish.set_shader_parameter("guild",Vector2(guild%4,floori(guild/4.)))
	_finish.set_shader_parameter("stamps",_texture("guilds"))
	_floor = ShaderMaterial.new()
	_floor.shader = Mosaic
	_floor.set_shader_parameter("atmosphere",float(style))
	_floor.set_shader_parameter("contacts",_texture("contacts"))
	_floor.set_shader_parameter("flower",_texture("flower"))
	var pane := _texture("pane_"+biome)
	var grain := Wharf._map("grain")
	for material: ShaderMaterial in [_finish,_floor]:
		material.set_shader_parameter("grain",grain)
		material.set_shader_parameter("windows",pane)
		material.set_shader_parameter("house",base)
		material.set_shader_parameter("trim",trim)
		material.set_shader_parameter("sky",_ink(colours[3]))
	_mount("pavement",_floor)
	for key: String in ["walls","piers","roses","benches","return","shifts",STYLES[style],LAYOUTS[layout]]:
		_mount(key,_finish)
	_lamps()
	_solids()
	tick(0.,Vector3.ZERO,spec)


func _lamps() -> void:
	# All fixed soft lamp edges share a single depth-tested draw. No extra
	# shadow maps or lights changing the colour of the visiting characters.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in SIDES:
		Lamps.spot(st,Vector3(s*1.714,2.629,5.424),.683,.18,Lamps.AMBER)
		Lamps.spot(st,Vector3(s*.563,1.749,5.59),.514,.079,Lamps.SEA)
		Lamps.spot(st,Vector3(s*4.94,2.51,-2.565),.893,.082,Lamps.PILOT)
	Lamps.spot(st,Vector3(0.,2.396,5.358),.592,.077,Lamps.SEA)
	var finish := ShaderMaterial.new()
	finish.shader = Lamps.HALATION
	st.set_material(finish)
	var node := MeshInstance3D.new()
	node.name = "Lamplight"
	node.layers = _light
	node.mesh = st.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 1.
	_room.add_child(node)


func _box(label: String, p: Vector3, size: Vector3, frame := Transform3D.IDENTITY) -> void:
	var node := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = size
	node.shape = block
	node.name = label
	node.transform = frame.translated_local(p)
	_body.add_child(node)


func _solids() -> void:
	_body = StaticBody3D.new()
	_body.name = "Shell"
	_body.collision_layer = _layer
	_body.collision_mask = 0
	_room.add_child(_body)
	_box("Ground",Vector3(0.,-.09,0.),Vector3(12.8,.18,11.5))
	_box("GlassRoof",Vector3(0.,4.31,0.),Vector3(12.8,.22,11.5))
	for s: float in SIDES:
		var side := "West" if s<0. else "East"
		_box(side,Vector3(s*6.49,2.1,0.),Vector3(.18,4.2,11.5))
		_box("Gable"+side,Vector3(0.,2.1,s*5.84),Vector3(12.8,4.2,.18))
		_box(side+"Return",Vector3(s*4.525,2.1,-4.15),Vector3(3.75,4.2,3.2))
		_box(side+"Post",Vector3(s*3.05,2.1,-2.584),Vector3(.81,4.2,.888))
		_box(side+"End",Vector3(s*4.94,.407,2.876),Vector3(2.92,.814,.252))
		_box(side+"Pier",Vector3(s*3.72,2.1,3.118),Vector3(.817,4.2,.767))
		_box(side+"Rose",Vector3(s*6.274,2.1,4.096),Vector3(.252,4.2,2.19))
		_box(side+"Bench",Vector3(s*4.52,.409,5.432),Vector3(3.76,.818,.636))
		_box(side+"Vase",Vector3(s*5.781,.965,5.431),Vector3(.678,.324,.627))
		_box(side+"Window",Vector3(s*4.329,2.1,5.63),Vector3(4.142,4.2,.24))
		# The lantern projects farther into the gallery than the waist of
		# the case. A full-height lantern collider catches the diagonal
		# between the bench and the centre of the doors.
		_box(side+"Chime",Vector3(s*1.685,1.14,5.56),Vector3(1.114,2.28,.38))
		_box(side+"Lamp",Vector3(s*1.685,3.24,5.491),Vector3(1.114,1.92,.518))
	_box("Doors",Vector3(0.,1.06,5.654),Vector3(2.26,2.12,.192))
	_box("Dial",Vector3(0.,3.15,5.476),Vector3(2.27,2.1,.548))
	for slot in range(3):
		var t := bay(slot)
		_box("Counter"+str(slot),Vector3(0.,1.325,-.95),Vector3(5.3,2.65,2.9),t)
		_box("Fanlight"+str(slot),Vector3(0.,3.88,-.925),Vector3(5.3,.64,2.95),t)


func tick(dt: float, _eye_global: Vector3, state: Dictionary) -> void:
	if not _room:
		return
	var first := _day<0.
	var day := clampf(state.get("day",_day),0.,1.)
	var phase := Vector3.ZERO if first else _phase
	var settle := first
	if state.has("phases"):
		var phases: PackedInt32Array = state.phases
		for i in mini(3,phases.size()):
			phase[i] = clampi(phases[i],0,5)
		# A visit may start on a paused frame. The first view belongs to
		# the recorded shift, even if the host supplies it after build().
		settle = not _received_shift or (dt<=0. and phase!=_phase)
		_received_shift = true
	if day!=_day or phase!=_phase:
		_day = day
		_phase = phase
		var lighting := Vector4(phase.x,phase.y,phase.z,day)
		_finish.set_shader_parameter("shift",lighting)
		_floor.set_shader_parameter("shift",lighting)
	var hood := _hood
	for i in 3:
		var aim: float = REVEAL[int(phase[i])]
		hood[i] = aim if settle else move_toward(hood[i],aim,maxf(0.,dt)*2.75)
	if first or hood!=_hood:
		_hood = hood
		_finish.set_shader_parameter("hood",hood)
	if dt>0. or first:
		# 45 s for both gears, 2 s for the pendulum and 4 s per busy pulse.
		_turn = fposmod(_turn+maxf(dt,0.),180.)
		_finish.set_shader_parameter("seconds",_turn)


func drop() -> void:
	if _room:
		_body.collision_layer = 0
		_room.hide()
		remove_child(_room)
		_room.queue_free()
	_room = null
	_body = null
	_floor = null
	_finish = null
	_turn = 0.
	_phase = Vector3(-1.,-1.,-1.)
	_hood = Vector3.ZERO
	_day = -1.
	_received_shift = false
