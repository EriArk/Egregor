# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Working signal telegraph and a mechanical repeater of the actual mooring.
## Contacts are fixed to the pivot stations, independent of their throw.
const Finish := preload("res://shaders/switchboard/porcelain.gdshader")
const CASTINGS := {
	"cinder": preload("res://assets/frontier/switchboard/telegraph_cinder.res"),
	"prism": preload("res://assets/frontier/switchboard/telegraph_prism.res"),
	"sounding": preload("res://assets/frontier/switchboard/telegraph_sounding.res")
}
const Sockets := preload("res://assets/frontier/switchboard/telegraph_furniture.res")
const Selector := preload("res://assets/frontier/switchboard/telegraph_cursor.res")
const Model := preload("res://assets/frontier/switchboard/telegraph_coaster.res")
const Shoe := preload("res://assets/frontier/switchboard/telegraph_shoe.res")
const FloatTip := preload("res://assets/frontier/switchboard/telegraph_float_tip.res")
const KEYS := [
	preload("res://assets/frontier/switchboard/telegraph_port.res"),
	preload("res://assets/frontier/switchboard/telegraph_upper.res"),
	preload("res://assets/frontier/switchboard/telegraph_starboard.res")
]
const BIOMES := {
	"orchard": "7ad994", "autumn": "ffa35b", "reed": "9bd7db", "prism": "dfb9fd",
	"fen": "77c5aa", "steppe": "f0c676", "ember": "ff8870"
}
const WORKS := {
	"prism": ["transit", "heliograph", "harmonic", "duplex"],
	"cinder": ["slip", "blower", "derricks", "return_line"],
	"sounding": ["dewar", "nautilus", "manifold", "collector"]
}
const K := .4472135955
# Allow 20 micrometres for the compressed lower rim at the pedestal.
const RAKE := Transform3D(Vector3.RIGHT, Vector3(0,K,-2.*K), Vector3(0,2.*K,K), Vector3(0,.18002,0))
const CENTRES := [Vector3(-.515,-.062,0), Vector3(0,-.024,0), Vector3(.515,-.062,0)]
const FERRY := Vector3(0,.236,.056)
const NORMALS := [Vector3.LEFT, Vector3.UP, Vector3.RIGHT]
const PAD := [Vector3(-.077,0,0), Vector3(0,.029,0), Vector3(.077,0,0)]
const TRAVEL := .026
# Port, top, starboard. These are fractions of the cradle's three-second stroke.
const START := Vector3(.0,.07,.035)
const TOUCH := Vector3(.76,.84,.80)
const LOCKED := Vector3(.92,1.,.96)

var _desk: Node3D
var _paint: ShaderMaterial
var _light: int
var _hand: float
var _service: int
var _timer := .0
var _current := Vector3.ZERO
var _selection := -2
var _seat := 1.
var _motion := Vector4(-1,-1,-1,-1)
var _indicators := Vector4(-1,-1,-1,-1)
var _keys: Array[MeshInstance3D] = []
var _feet: Array[MeshInstance3D] = []
var _floats: Array[MeshInstance3D] = []
var _marker: MeshInstance3D
var _boat: MeshInstance3D


func contact(index: int) -> Vector3:
	if index < 0 or index >= CENTRES.size():
		return Vector3.ZERO
	return RAKE * (CENTRES[index] + Vector3(0,0,.097))


func build(spec: Dictionary) -> void:
	drop()
	_hand = -1. if float(spec.get("hand", 1.)) < .0 else 1.
	_light = spec.get("light", 1)
	_service = clampi(spec.get("stage", 0), 0, 2)
	var family := str(spec.get("family", "cinder"))
	if not CASTINGS.has(family):
		family = "cinder"
	var work := str(spec.get("work", "")).trim_prefix(family + "_")
	var job := maxi(0, WORKS[family].find(work))
	var gallery := str(spec.get("gallery", "")).trim_prefix("gallery_")
	var export_kind := 0 if gallery in ["orchard", "gardens"] else (1 if gallery in ["freight", "parcels"] else 2)
	var accent := Color(BIOMES.get(spec.get("biome", "orchard"), BIOMES.orchard))
	_paint = ShaderMaterial.new()
	_paint.shader = Finish
	_paint.set_shader_parameter("accent", Vector3(accent.r, accent.g, accent.b))
	_paint.set_shader_parameter("maker", Vector4(_hand, job, export_kind, int(spec.get("seed",0)) % 97))
	_desk = Node3D.new()
	_desk.name = "Telegraph"
	_desk.transform = RAKE
	add_child(_desk)
	_part("Casting", CASTINGS[family])
	_part("Instruments", Sockets)
	for i in 3:
		_keys.append(_part(["Port","Upper","Starboard"][i], KEYS[i]))
		_feet.append(_part("Jaw%d" % i, Shoe))
		_feet[i].rotation.z = (1 - i) * PI * .5
	_marker = _part("Selector", Selector)
	_boat = _part("Coaster", Model)
	_floats.append(_part("Thrust", FloatTip))
	_floats.append(_part("Tension", FloatTip))
	tick(.0, Vector3.ZERO, {})


func _part(label: String, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.layers = _light
	part.material_override = _paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_desk.add_child(part)
	return part


func tick(dt: float, _eye_global: Vector3, state: Dictionary) -> void:
	if not _desk or not is_finite(dt) or dt < .0:
		return
	var hold := bool(state.get("hold", false))
	if not hold or dt == .0:
		_timer = state.get("clock", _timer + dt)
	var stage := clampi(state.get("stage", _service), 0, 2)
	var run := clampf(state.get("run", .0), .0, 1.)
	# Share the capture tolerance between slide and jaws. A rounded-off
	# arrival must seat the model before either side takes load.
	if run >= .9999:
		run = 1.
	var latch := clampf(state.get("lock", .0), .0, 1.) if run == 1. else .0
	var thrust := clampf(state.get("thrust", .0), .0, 1.)
	var hatch := clampf(state.get("door", .0), .0, 1.)
	var transfer := clampf(state.get("pulse", .0), .0, 1.)
	var selected := int(state.get("selected", -1))
	if selected != _selection:
		_selection = selected
		_marker.visible = selected >= 0 and selected < 3
		_seat = .0
	if _marker.visible and _seat < 1.:
		# The fork drops straight over the new target, never through its neighbours.
		_seat = 1. if dt == .0 else minf(1., _seat + dt * 7.)
		_marker.position = CENTRES[selected] + Vector3.BACK * TRAVEL * (1. - smoothstep(.0,1.,_seat))
	var power: Vector3 = state.get("lamps", Vector3.ZERO)
	power = power.clamp(Vector3.ZERO, Vector3.ONE)
	# No transform or shader writes at rest. Only the fork breathes while
	# selected. The host can still request a different key on manual hold.
	if power != _current or _motion.x < .0:
		_rock(dt, power)
	var next := Vector4(run, latch, thrust, hatch)
	if _motion.x != next.x:
		_boat.position = Vector3(-_hand * .588 * (1. - run), FERRY.y, .0)
	if _motion.y != next.y:
		_grasp(latch)
		_floats[1].position = Vector3(.2575, -.146 + .192 * latch, .047)
	if _motion.z != next.z:
		_floats[0].position = Vector3(-.2575, -.146 + .192 * thrust, .047)
	if _motion != next:
		_motion = next
		_paint.set_shader_parameter("motion", next)
	var breath := .5 + .5 * sin(_timer * 4.35) if _marker.visible else .0
	var flags := Vector4(stage, float(hold), breath, transfer)
	if _indicators != flags:
		_indicators = flags
		_paint.set_shader_parameter("watch", flags)


func _rock(dt: float, power: Vector3) -> void:
	# The mounting pin is 8 mm forward of the back of the glass.
	for i in 3:
		_current[i] = power[i] if dt == .0 else move_toward(_current[i], power[i], 6.*dt)
		var throw := smoothstep(.0, 1., _current[i])
		var axis := Basis(Vector3.RIGHT, -.166 + .384 * throw)
		var pivot: Vector3 = CENTRES[i] + Vector3(0,0,.057)
		_keys[i].transform = Transform3D(axis, pivot - axis.z * .008)
	_paint.set_shader_parameter("power", _current)


func _grasp(latch: float) -> void:
	var loaded := Vector3.ZERO
	for i in 3:
		loaded[i] = smoothstep(TOUCH[i], LOCKED[i], latch)
		# First rise out of the track, then close the last few mm on the model.
		var reach := smoothstep(START[i], TOUCH[i], latch)
		var rise := smoothstep(.0, .57, reach)
		var rest: float = .010 if i == 1 else .058
		var pad: Vector3 = FERRY + PAD[i] + NORMALS[i] * rest * (1. - reach)
		_feet[i].position = pad - Vector3.BACK * (.038 * (1. - rise))
	_paint.set_shader_parameter("loaded", loaded)


func drop() -> void:
	if is_instance_valid(_desk):
		_desk.free()
	_desk = null
	_keys.clear()
	_feet.clear()
	_floats.clear()
	_marker = null
	_boat = null
	_paint = null
	_timer = .0
	_current = Vector3.ZERO
	_selection = -2
	_seat = 1.
	_motion = Vector4(-1,-1,-1,-1)
	_indicators = Vector4(-1,-1,-1,-1)
