# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Bakery at bay 0. The host owns people, shift, counts, time, layer and collision.
## The only interpolated values are the poses of the shutters, drawer and bank.
const Finish := preload("res://shaders/bakehouse/kiln.gdshader")
const ART := "res://assets/frontier/bakehouse/"
const COAST := {
	"orchard": [Color("19877a"),Color("cc3a41")],
	"autumn": [Color("ac3d31"),Color("386f78")],
	"reed": [Color("267b57"),Color("dfa331")],
	"prism": [Color("5154a9"),Color("31b2ad")],
	"fen": [Color("20676a"),Color("a34269")],
	"steppe": [Color("ad522e"),Color("276b83")],
	"ember": [Color("713047"),Color("e25a27")]
}
const LIVERY := {
	"council": Color("df9345"), "research": Color("745eb4"), "nursery": Color("86bd5d"),
	"range": Color("d6a951"), "mine": Color("be4531"), "fishery": Color("3fa9b7"),
	"glass": Color("589ce5"), "loom": Color("cb407d"), "homes": Color("d87933"),
	"coolant": Color("327ead"), "lodge": Color("46af86"), "exchange": Color("cb4853")
}
const HOODS := ["terrace","basin","estuary"]
const WALLS := ["gallery","elbow","mews"]
const SIDES := [-1,1]
const GRATE := [0.,.112,.385,1.,.806,.581]
const HEAT := [0.,0.,0.,1.,.693,.421]
const PRESS_HEIGHT := .069
const BOARD := .822
const PLATE_Y := .061
var _shop: Node3D
var _paint: ShaderMaterial
var _light: int
var _bins: MultiMeshInstance3D
var _plates: MultiMeshInstance3D
var _pan: MeshInstance3D
var _drawer: MeshInstance3D
var _hands: Array[MeshInstance3D] = []
var _frame := Transform3D.IDENTITY
var _eye := Vector3.INF
var _fire := Vector4.ZERO
var _hatch := Vector3.ZERO
var _extension := 0.
var _pressed := -1.
var _day := 0.
var _first := true


static func _pressure(work: float, side: int) -> float:
	return .5-.5*cos(TAU*(work*2.+.06*side))


## Contact surface for the host's palms during a busy turn. Side is stall X.
static func hand_target(work: float, side: int) -> Vector3:
	var p := _pressure(work,side)
	return Vector3(-.63+.155*side,.891-.034*p,-.303+.075*p)


func build(spec: Dictionary) -> void:
	drop()
	var biome: String = spec.get("biome","orchard")
	var style: String = spec.get("style","terrace")
	var layout: String = spec.get("layout","gallery")
	if not COAST.has(biome): biome = "orchard"
	if not HOODS.has(style): style = "terrace"
	if not WALLS.has(layout): layout = "gallery"
	var key: String = spec.get("key","")
	var seed := int(spec.get("seed",0)) ^ key.hash()
	var trade: Color = LIVERY.get(spec.get("craft",""),LIVERY.homes)
	var local: Color = COAST[biome][0]
	var band: Color = COAST[biome][1]
	_day = clampf(spec.get("day",1.),0.,1.)
	_light = spec.get("light",1)
	_shop = Node3D.new()
	_shop.name = "Bakehouse"
	add_child(_shop)
	_paint = ShaderMaterial.new()
	_paint.shader = Finish
	_paint.set_shader_parameter(&"brush",ImageTexture.create_from_image(preload(ART+"brush.res")))
	_paint.set_shader_parameter(&"glaze",local.lerp(trade,.075+.009*(seed&15)))
	_paint.set_shader_parameter(&"apron",band.lerp(trade,.146+.012*((seed>>4)&15)))
	_piece("bench")
	_piece("pantry")
	_piece("kiln")
	_piece(style)
	_piece(layout)
	_bins = _three("flour",_shop)
	_drawer = _piece("serving")
	_plates = _three(biome,_drawer)
	for i in 3:
		var angle := (((seed>>(i*3))&7)-3.5)*.039
		var bag := Vector3(-2.075,1.095+.425*i,-.925)
		var sack := Basis(Vector3.UP,angle).scaled(Vector3(1.,.94,1.))
		_bins.multimesh.set_instance_transform(i,Transform3D(sack,bag))
		# Fill the middle plate first, then the two outer plates.
		var at := Vector3([0.,-.458,.458][i],PLATE_Y,0.)
		_plates.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,-angle),at))
	# The local dish and its unfinished batch always travel together.
	# The original carrier asset is the orchard casting. Each tray carries
	# its own dough in the same surface, independent of the serving count.
	_pan = _piece("carrier" if biome=="orchard" else "carrier_"+biome)
	_pan.name = "Carrier"
	for side: int in SIDES:
		_hands.append(_piece("dough"))
	# The first tick sets poses directly, including a mid-shift return.
	_pose(0.,0,0.,0,0,false,false)
	_first = true


func _fit(node: GeometryInstance3D, key: String, parent: Node3D) -> void:
	node.name = key.to_pascal_case()
	node.material_override = _paint
	node.layers = _light
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(node)


func _piece(key: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = load(ART+key+".res")
	_fit(node,key,_shop)
	return node


func _three(key: String, parent: Node3D) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var items := MultiMesh.new()
	items.mesh = load(ART+key+".res")
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.instance_count = 3
	node.multimesh = items
	_fit(node,key,parent)
	return node


func _count(rack: MultiMeshInstance3D, count: int) -> void:
	if rack.multimesh.visible_instance_count == count: return
	rack.multimesh.visible_instance_count = count
	rack.visible = count > 0


func _knead(work: float) -> void:
	for i in 2:
		var side: int = SIDES[i]
		var palm := hand_target(work,side)
		var height := (palm.y-BOARD)/PRESS_HEIGHT
		var width := 1./sqrt(height)
		var dough := _hands[i]
		dough.position = Vector3(palm.x,BOARD,palm.z)
		dough.scale = Vector3(width,height,width)


func _pose(dt: float, phase: int, work: float, stock: int, ready: int, focus: bool, staffed: bool) -> void:
	_count(_bins,stock)
	_count(_plates,ready)
	# A shift can be booked while the baker is still on the ferry.
	if phase==3 and not staffed: phase = 2
	var running := phase==3
	if not running: work = 0.
	if _first or _pan.visible!=running:
		_pan.visible = running
		for dough in _hands: dough.visible = running
	if running and work!=_pressed: _knead(work)
	_pressed = work if running else -1.
	var open := 0. if phase==0 else (.274 if phase==1 else 1.)
	var door: float = GRATE[phase]
	var bank: float = HEAT[phase]
	var offer := (.232 if phase==4 or focus else .117) if ready>0 else -.071
	var attention := (.94 if focus else .55) if ready>0 else 0.
	if not _first and dt>0.:
		open = move_toward(_hatch.x,open,dt*1.49)
		door = move_toward(_hatch.y,door,dt*1.63)
		bank = move_toward(_fire.y,bank,dt*1.22)
		offer = move_toward(_extension,offer,dt*.54)
	if _first or _extension!=offer:
		_extension = offer
		_drawer.position = Vector3(1.10,.84,offer)
	var hatch := Vector3(open,door,attention)
	if _first or _hatch!=hatch:
		_hatch = hatch
		_paint.set_shader_parameter(&"hatch",hatch)
	# Hold the carrier behind the shutter until it clears the raised bread.
	var slide := smoothstep(.26,.51,door)*(.5-.5*cos(TAU*work))
	var fire := Vector4(_day,bank if staffed else 0.,work,slide)
	if _first or _fire.w!=fire.w:
		_pan.position = Vector3(1.31,1.15,-1.181+.853*slide)
	if _first or _fire!=fire:
		_fire = fire
		_paint.set_shader_parameter(&"fire",fire)


func tick(dt: float, eye_global: Vector3, state: Dictionary) -> void:
	if not _shop: return
	_day = clampf(state.get("day",_day),0.,1.)
	if _first or _frame!=global_transform or _eye!=eye_global:
		var changed := _first or _frame!=global_transform
		_frame = global_transform
		_eye = eye_global
		var inverse := _frame.affine_inverse()
		if changed: _paint.set_shader_parameter(&"stall",inverse)
		_paint.set_shader_parameter(&"eye",inverse*eye_global)
	_pose(dt,clampi(state.get("phase",0),0,5),clampf(state.get("work",0.),0.,1.),
		clampi(state.get("stock",0),0,3),clampi(state.get("ready",0),0,3),
		state.get("focus",false),state.get("staffed",false))
	_first = false


func drop() -> void:
	if is_instance_valid(_shop): _shop.free()
	_shop = null
	_paint = null
	_bins = null
	_plates = null
	_pan = null
	_drawer = null
	_hands.clear()
	_first = true
