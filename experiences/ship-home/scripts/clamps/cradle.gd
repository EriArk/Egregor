# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The local receiving bed lives in the yard's dock frame. The caller owns
## the flight, timing and authority to clamp. All dimensions in metres.
const Wharf = preload("res://scripts/pier03/wharf/wharf.gd")
const Finish = preload("res://shaders/clamps/marine.gdshader")
const ROOT := "res://assets/frontier/clamps/mooring_"
const PADS := [Vector3(-3.6, 0, .70), Vector3(0, 2., 0), Vector3(3.6, 0, .70)]
const NORMALS := [Vector3.LEFT, Vector3.UP, Vector3.RIGHT]
const LABELS := ["Port", "Upper", "Starboard"]
const START := Vector3(0., .070, .035)
const SEAT := Vector3(.76, .84, .80)
const TRAVEL := 1.50
const BEARING := 2.53
const COLLAR := 1.14
const TAKE_UP := .080
const LINK := .741
const FINISHES := {"cinder": "be4726", "prism": "7463bd", "sounding": "127780"}
const INLAYS := {"orchard": "d5ec8a", "autumn": "ffac52", "steppe": "f5d878",
		"fen": "bf85cf", "reed": "88db9c", "prism": "98dafa", "ember": "ff7041"}
const SIGNALS := [Color("ff6847"), Color("ffd46c"), Color("52f6c1")]

var _metal: ShaderMaterial
var _layer: int
var _rams: Array[Node3D] = []
var _shoes: Array[MeshInstance3D] = []
var _sleeves: Array[MeshInstance3D] = []
var _inner: Array[MeshInstance3D] = []
var _outer: Array[MeshInstance3D] = []
var _paint: Array[ShaderMaterial] = []
var _last := -1.
var _phase := 0.
var _lit := Vector3.INF
var _rail := Vector4.INF


func _part(parent: Node3D, label: String, model: String, metal: ShaderMaterial) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = load(ROOT + model + ".res")
	node.material_override = metal
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.lod_bias = 1.21
	node.layers = _layer
	parent.add_child(node)
	return node


func build(spec: Dictionary) -> void:
	if _metal:
		return
	var family: String = spec.family
	var hand := signf(float(spec.hand))
	_layer = spec.light
	_metal = ShaderMaterial.new()
	_metal.shader = Finish
	_metal.set_shader_parameter("grain", Wharf._map("grain"))
	_metal.set_shader_parameter("enamel", Color(FINISHES[family]))
	_metal.set_shader_parameter("inlay", Color(INLAYS.get(spec.biome, "d2edfc")))
	# A shared two-rail bed. Only the overhead bearer changes hands. The
	# port and starboard lamps keep their actual ship-side assignments.
	_part(self, "Bed", "bed_" + family, _metal)
	var mast := _part(self, "Davit", "davit_" + family, _metal)
	mast.basis = Basis.from_scale(Vector3(hand, 1., 1.))
	var plant := _part(self, "Repeater", spec.work, _metal)
	plant.transform = Transform3D(Basis(Vector3.UP, hand * PI * .5), Vector3(hand * 5.74, -4.24, 4.58))
	for i in 3:
		var socket := Node3D.new()
		socket.name = LABELS[i]
		var n: Vector3 = NORMALS[i]
		socket.transform = Transform3D(Basis(n.cross(Vector3.BACK), n, Vector3.BACK), PADS[i])
		add_child(socket)
		_rams.append(socket)
		var paint := _metal.duplicate() as ShaderMaterial
		paint.set_shader_parameter("beacon", SIGNALS[i])
		_paint.append(paint)
		_shoes.append(_part(socket, "Shoe", "shoe_" + family, paint))
		_sleeves.append(_part(socket, "Follower", "sleeve", paint))
		_inner.append(_part(socket, "Fork", "fork", paint))
		_outer.append(_part(socket, "Clevis", "clevis", paint))
	tick(0., Vector3.ZERO, {"stage": spec.stage})


## The two cheek plates in each fork have the same X hinge axis. The
## driven sleeve moves over the shaft after contact. Rigid fork lengths
## determine the knuckle's path, including partial trips and reversals.
func _pose(i: int, stroke: float) -> float:
	var d := TRAVEL * (1. - smoothstep(START[i], SEAT[i], stroke))
	var loaded := smoothstep(SEAT[i], SEAT[i] + .16, stroke)
	var slide := d * .5 - TAKE_UP * loaded
	_shoes[i].position.y = d
	_sleeves[i].position.y = slide
	var pin := COLLAR + slide
	var c := (BEARING - pin) * .5 / LINK
	var s := sqrt(maxf(0., 1. - c * c))
	_inner[i].transform = Transform3D(Basis(Vector3.RIGHT, Vector3(0, c, s), Vector3(0, -s, c)),
			Vector3(0, pin, 0))
	_outer[i].transform = Transform3D(Basis(Vector3.RIGHT, Vector3(0, -c, s), Vector3(0, -s, -c)),
			Vector3(0, BEARING, 0))
	_paint[i].set_shader_parameter("seated", loaded)
	return loaded


func tick(_dt: float, _eye_global: Vector3, state: Dictionary) -> void:
	if not _metal:
		return
	var lock := clampf(state.get("lock", 0.), 0., 1.)
	var hold: bool = state.get("hold", false)
	var live := int(state.get("stage", 0)) == 1
	if live and not hold:
		_phase = state.get("clock", 0.)
	var lamps: Vector3 = state.get("lamps", Vector3.ZERO)
	lamps = lamps.clamp(Vector3.ZERO, Vector3.ONE)
	var selected: int = state.get("selected", -1)
	if live and selected >= 0 and selected < 3:
		lamps[selected] += .34 + .12 * sin(_phase * 5.4)
	var rail := Vector4(clampf(state.get("run", 0.), 0., 1.),
			clampf(state.get("pulse", 0.), 0., 1.), float(hold), float(live))
	var change := _lit != lamps or _rail != rail
	if lock != _last:
		var pressure := Vector3.ZERO
		for i in 3:
			pressure[i] = _pose(i, lock)
		_metal.set_shader_parameter("pressure", pressure)
	if change:
		_metal.set_shader_parameter("lamps", lamps)
		_metal.set_shader_parameter("passage", rail)
		for i in 3:
			_paint[i].set_shader_parameter("power", lamps[i] + .58 * rail.y)
		_lit = lamps
		_rail = rail
	_last = lock


func drop() -> void:
	for part in get_children():
		part.free()
	_rams.clear()
	_shoes.clear()
	_sleeves.clear()
	_inner.clear()
	_outer.clear()
	_paint.clear()
	_metal = null
	_last = -1.
	_phase = 0.
	_lit = Vector3.INF
	_rail = Vector4.INF
