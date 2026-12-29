# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Island propagation bench. The host owns the place, person, clock and goods.
## All contact positions and part placements are local to the botanist's bay.
const BED := Vector3(-.855,.844,-.370)
const PRIMER := Vector3(-.405,.882,-.380)
const ROOT := Vector3(1.08,1.04,-.035)
const PARTS := "res://assets/frontier/glassgarden/"
const FINISH = preload("res://shaders/glassgarden/bloom.gdshader")
const GLASS = preload("res://shaders/glassgarden/glass.gdshader")
const TINT := {
	"orchard":Vector3(.145,.696,.432), "autumn":Vector3(.92,.31,.181),
	"reed":Vector3(.171,.748,.693), "fen":Vector3(.546,.416,.815),
	"steppe":Vector3(.897,.607,.152), "prism":Vector3(.205,.557,.924),
	"ember":Vector3(.745,.168,.247)
}
const NATURAL := {
	"orchard":"terrace","autumn":"terrace","reed":"estuary","fen":"estuary",
	"steppe":"terrace","prism":"basin","ember":"basin"
}
const SHELF := {"gallery":-1.26, "elbow":.71, "mews":1.366}

var _pieces: Array[GeometryInstance3D] = []
var _finish: ShaderMaterial
var _pane: ShaderMaterial
var _spray: ShaderMaterial
var _plant: MeshInstance3D
var _mist: MeshInstance3D
var _packets: MultiMeshInstance3D
var _cups: MultiMeshInstance3D
var _mask := 1
var _first := true
var _day := .75
var _time := .0
var _shift := 0
var _phase := 0
var _aperture := .0
var _lift := .0
var _drawer := .0
var _size := .0
var _lamp := .0


static func _press(work: float) -> float:
	return smoothstep(.085,.23,work)*(1.-smoothstep(.30,.445,work))


static func primer(work: float) -> Vector3:
	return PRIMER-Vector3.UP*(.026*_press(work))


static func _instrument(craft: String) -> String:
	match craft:
		"mine","coolant","fishery","lodge": return "filter"
		"loom","range","exchange","homes": return "wick"
		_: return "press"


func _place(piece: GeometryInstance3D, key: String, paint: ShaderMaterial) -> void:
	piece.name = key.to_pascal_case()
	piece.layers = _mask
	piece.material_override = paint
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	_pieces.append(piece)


func _single(key: String, paint: ShaderMaterial, at := Vector3.ZERO) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = load(PARTS+key+".res") as ArrayMesh
	piece.position = at
	_place(piece,key,paint)
	return piece


func _batch(key: String, input: bool, angle: float) -> MultiMeshInstance3D:
	var parts := MultiMesh.new()
	parts.transform_format = MultiMesh.TRANSFORM_3D
	parts.mesh = load(PARTS+key+".res") as ArrayMesh
	parts.instance_count = 3
	for i in 3:
		var at := Vector3(-2.25+i*.365,.879,-.091) if input else \
			Vector3(1.789+i*.271,.886,-.167 if i==1 else .049)
		var turn := .109*sin(i*2.8+angle) if input else (i-1.)*1.83+.218*angle
		parts.set_instance_transform(i,Transform3D(Basis(Vector3.UP,turn),at))
	var carrier := MultiMeshInstance3D.new()
	carrier.multimesh = parts
	if not input:
		carrier.extra_cull_margin = .012
	_place(carrier,key,_finish)
	return carrier


func build(spec: Dictionary) -> void:
	drop()
	var biome: String = spec.get("biome","orchard")
	if not TINT.has(biome):
		biome = "orchard"
	var style: String = spec.get("style","")
	if style not in ["terrace","basin","estuary"]:
		style = NATURAL[biome]
	var craft: String = spec.get("craft","nursery")
	var code: int = (str(spec.get("key",""))+"/"+craft).hash() ^ int(spec.get("seed",0))
	var hue := posmod(code,193)/193.
	_time = TAU*posmod(code,537)/537.
	_day = clampf(spec.get("day",.75),.0,1.)
	_mask = clampi(spec.get("light",1),1,(1<<20)-1)
	_finish = ShaderMaterial.new()
	_finish.shader = FINISH
	var accent: Vector3 = TINT[biome]
	_finish.set_shader_parameter(&"pigment",accent.lerp(Vector3(.07,.4,.52),.06+.21*hue))
	_spray = ShaderMaterial.new()
	_spray.shader = GLASS
	_spray.render_priority = 1
	_pane = ShaderMaterial.new()
	_pane.shader = GLASS
	_pane.render_priority = 2
	_single("bench",_finish)
	_single("frame_"+style,_finish)
	_single("grove_"+biome,_finish).extra_cull_margin = .04
	_single("wall_"+_instrument(craft),_finish,Vector3(
		SHELF.get(spec.get("layout","gallery"),-1.26),1.0815,-1.89))
	_single("engine",_finish).extra_cull_margin = .34
	_plant = _single("parent_"+biome,_finish,ROOT)
	_plant.extra_cull_margin = .04
	_packets = _batch("packet_"+style,true,_time)
	_cups = _batch("start_"+biome,false,_time)
	_mist = _single("rain_glass",_spray)
	_mist.extra_cull_margin = .34
	_single("bell_glass",_pane).extra_cull_margin = .34
	_first = true
	tick(.0,Vector3.ZERO,spec)
	_first = true


func _count(batch: MultiMeshInstance3D, value: int) -> void:
	if batch.multimesh.visible_instance_count != value:
		batch.multimesh.visible_instance_count = value
		batch.visible = value>0


func tick(dt: float, _eye_global: Vector3, state: Dictionary) -> void:
	if not _finish or not is_finite(dt) or dt<.0:
		return
	_shift = clampi(state.get("phase",_shift),0,5)
	# A ferry order is already working on paper while the botanist is in transit.
	# Keep the ordered phase, but show the quiet, partly open bench until arrival.
	var staffed := bool(state.get("staffed",state.get("here",false))) and bool(state.get("here",true))
	var waiting := _shift==3 and not staffed
	var phase := 1 if waiting else _shift
	var stock := clampi(state.get("stock",0),0,3)
	var ready := clampi(state.get("ready",0),0,3)
	_count(_packets,stock)
	_count(_cups,ready)
	_day = clampf(state.get("day",_day),.0,1.)
	_time = fposmod(_time+dt,TAU*10.)
	var busy := phase==3
	var work := clampf(state.get("work",.0),.0,1.) if busy else .0
	var pressure := _press(work)
	var sweep := smoothstep(.14,.45,work)*(1.-smoothstep(.56,.943,work))
	var shower := smoothstep(.193,.273,work)*(1.-smoothstep(.488,.622,work))
	var unfurl := smoothstep(.29,.818,work)
	var pulse := unfurl*(1.-smoothstep(.824,1.,work))
	var open := .0 if phase==0 else .46 if phase==1 else 1.
	var lift := 1. if phase==4 else .41 if phase==5 else .0
	var tray := (1. if phase==4 else .38) if ready>0 else .0
	var lamp := .0 if phase==0 else .94 if phase>=3 else .49 if phase==2 else .18
	if state.get("focus",false):
		lamp += .06
	if staffed:
		lamp += .04
	# The specimen remains rooted between successive cycles. Once its stem
	# has risen, the next pass reopens the leaves without shrinking the stem.
	var growth := 1. if phase>=4 else .0
	if busy:
		growth = .203+.797*unfurl
		if not _first and _phase==3:
			growth = maxf(_size,growth)
	var step := 1. if _first or (dt==.0 and phase!=_phase) else dt
	_aperture = move_toward(_aperture,open,step*1.47)
	_lift = move_toward(_lift,lift,step*1.23)
	_drawer = move_toward(_drawer,tray,step*1.91)
	_size = .0 if waiting else move_toward(_size,growth,step*1.12)
	_lamp = move_toward(_lamp,lamp,step*2.18)
	_phase = phase
	_first = false
	_plant.visible = _size>.003
	_mist.visible = busy and (shower>.0 or pulse>.0)
	var season := Vector4(_time,_day,_lamp,-1. if phase==2 else 1. if phase==4 else .0)
	var travel := Vector4(smoothstep(.0,1.,_aperture)*1.58,
		smoothstep(.0,1.,_lift)*.313,-.433*sweep,.14*smoothstep(.0,1.,_drawer))
	# Slide in bay space. Each seedling has a different local heading.
	if _cups.position.z != travel.w:
		_cups.position.z = travel.w
	var gauge := (1.87 if phase<=2 else -.84 if phase>=4 else 1.04)-2.16*pressure-.88*sweep
	var wheel := TAU*(.79*smoothstep(.116,.906,work)+.21*smoothstep(.22,.47,work))
	var force := Vector4(.026*pressure,gauge,wheel,_size)
	_finish.set_shader_parameter(&"season",season)
	_finish.set_shader_parameter(&"travel",travel)
	_finish.set_shader_parameter(&"force",force)
	_finish.set_shader_parameter(&"pulse",pulse)
	var dew := Vector4(work,shower,pulse,travel.y)
	_pane.set_shader_parameter(&"season",season)
	_pane.set_shader_parameter(&"dew",dew)
	if _mist.visible:
		_spray.set_shader_parameter(&"season",season)
		_spray.set_shader_parameter(&"dew",dew)


func drop() -> void:
	for piece in _pieces:
		if is_instance_valid(piece):
			piece.free()
	_pieces.clear()
	_finish = null
	_pane = null
	_spray = null
	_plant = null
	_mist = null
	_packets = null
	_cups = null
	_shift = 0
	_phase = 0
	_first = true
