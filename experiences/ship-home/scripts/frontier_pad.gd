# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Survey dial and keyed field instruments. FieldLanding owns the local
## frame, the walking surface, collision, prompt anchors and saved readings.
const Kit := preload("frontier_art/kit.gd")
const Coast := preload("atlas_coast.gd")
const Deck := preload("res://shaders/pad_dial.gdshader")
const Hardware := preload("res://shaders/pad_instrument.gdshader")
const DialMaps := preload("dial_maps.gd")
const ROOT := DialMaps.ROOT
const LAYER := 1 << 15
const RADIUS := Coast.DIAL
const LAMPS := [0, 1, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]
const HEAD := 1.2
const EXTENSION := .615
# Order of the engraved insignia in tools/pad/stamps.py
const CRESTS := ["fen", "reed", "orchard", "autumn", "prism", "ember", "steppe"]
# Local apron inserts, from dark oiled slats to glass and heatproof copper.
const STOCK := {
	"fen": "815742", "reed": "eda95a", "orchard": "cc7941", "autumn": "ac543c",
	"prism": "83bbc9", "ember": "cd753e", "steppe": "e09247"
}
# Same port centres as saucer.glb's four Gravity markers and Bison.FOOT.
const SAUCER := Vector3(3.92, 3.98, .26)
const BISON := Vector3(4.34, 3.35, 0.)

class Instrument:
	var bit: int
	var body: MeshInstance3D
	var crown: MeshInstance3D
	var mast: MeshInstance3D
	var material: ShaderMaterial
	var matched := false
	var start := -1.
	var from_angle := .0

var dials: DialMaps
var _biome: String
var _phase: float
var _tools: Array[Instrument] = []
var _deck: ShaderMaterial
var _leaf: ShaderMaterial
var _state := -1
var _pose := -.5
var _dock := -1.


func build(entry: Dictionary, marks: Dictionary, lift: Vector3, industrial: bool) -> void:
	if _deck:
		return
	name = "LandingMat"
	_biome = entry.habitat.biome
	if _biome not in CRESTS:
		_biome = "orchard"
	_phase = float(entry.key.hash() % 997) * TAU / 997.
	var colours: Array = Kit.LIVERY[_biome]
	var punches := _print("stamps")
	var grain := Kit.Wharf._map("grain")
	_deck = ShaderMaterial.new()
	_deck.shader = Deck
	_leaf = ShaderMaterial.new()
	_leaf.shader = Hardware
	for ink: ShaderMaterial in [_deck, _leaf]:
		ink.set_shader_parameter(&"stamps", punches)
		ink.set_shader_parameter(&"grain", grain)
		ink.set_shader_parameter(&"crest", float(CRESTS.find(_biome)))
		ink.set_shader_parameter(&"paint", Kit._rgb(colours[0]))
		ink.set_shader_parameter(&"trim", Kit._rgb(colours[1]))
	_deck.set_shader_parameter(&"stock", Kit._rgb(STOCK[_biome]))
	_deck.set_shader_parameter(&"ink", _print("ink"))
	_deck.set_shader_parameter(&"relief", _print("relief"))
	_deck.set_shader_parameter(&"lift", Vector2(lift.x, lift.z))
	_deck.set_shader_parameter(&"footprint", BISON if industrial else SAUCER)
	_deck.set_shader_parameter(&"freighter", industrial)
	_address(entry.key)
	_plate()
	_lights()
	if entry.has("district"):
		return
	for side: String in ["left", "right"]:
		if not marks.has(side):
			continue
		var unit := Instrument.new()
		unit.bit = 1 if side == "left" else 2
		unit.material = _leaf.duplicate() as ShaderMaterial
		unit.body = _mount(self, "west" if unit.bit == 1 else "east", unit.material)
		unit.body.name = "LeftStake" if unit.bit == 1 else "RightStake"
		unit.body.position = marks[side]
		unit.body.rotation.y = .31 if unit.bit == 1 else -.17
		_tools.append(unit)
	if not _tools.is_empty():
		_contacts()


func _contacts() -> void:
	# The visual terrain is GAP below the walk plane. Share one draw for
	# both bases and fade before the tiny depth separation is lost.
	var mask := PlaneMesh.new()
	mask.size = Vector2(1.58, 1.58)
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = mask
	row.instance_count = _tools.size()
	for i in _tools.size():
		var at := _tools[i].body.position - Vector3.UP * (Coast.GAP - .005)
		row.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
	var feet := MultiMeshInstance3D.new()
	feet.name = "Seals"
	feet.multimesh = row
	feet.visibility_range_end = 28.
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://shaders/pad_footing.gdshader")
	_attach(self, feet, shade)


func _address(key: String) -> void:
	# Atlas keys carry zero-based region, then letter. Match the leading
	# zeros and one-based address printed by FrontierLog.address.
	var parts := key.rsplit("/", false, 2)
	if parts.size() < 2 or not parts[-2].is_valid_int():
		return
	var code := "%04d" % (int(parts[-2]) + 1)
	var digits := Vector4(float(code[0]), float(code[1]), float(code[2]), float(code[3]))
	_deck.set_shader_parameter(&"digits", digits)
	_deck.set_shader_parameter(&"letter", float(maxi(0, "ABCDEF".find(parts[-1]))))


func _print(key: String) -> ImageTexture:
	if dials and key in DialMaps.KEYS:
		return dials.texture(key)
	return ImageTexture.create_from_image(load(ROOT + key + ".res") as Image)


func _attach(parent: Node3D, piece: GeometryInstance3D, paint: ShaderMaterial) -> void:
	piece.layers = LAYER
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.material_override = paint
	parent.add_child(piece)


func _plate() -> void:
	var shape := CylinderMesh.new()
	shape.radial_segments = 128
	shape.rings = 0
	shape.top_radius = RADIUS
	shape.bottom_radius = RADIUS
	shape.height = .58
	shape.cap_bottom = false
	var dial := MeshInstance3D.new()
	dial.mesh = shape
	dial.position.y = -.29
	dial.name = "Dial"
	_attach(self, dial, _deck)


static func lamp_pose(slot: int) -> Transform3D:
	var frame := Basis(Vector3.UP, TAU * (LAMPS[slot] + .5) / 16.)
	return Transform3D(frame, frame.z * 8.53)


func _lights() -> void:
	# The eastern four bays stay flush for LIFT, spawn and the Quay sill.
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = load(ROOT + "flare.res")
	row.instance_count = LAMPS.size()
	for i in LAMPS.size():
		row.set_instance_transform(i, lamp_pose(i))
	var lights := MultiMeshInstance3D.new()
	lights.name = "Guides"
	lights.multimesh = row
	lights.extra_cull_margin = .13
	lights.lod_bias = .82
	lights.visibility_range_end = 96.
	_attach(self, lights, _leaf)


func _mount(parent: Node3D, part: String, paint: ShaderMaterial) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = part.to_pascal_case()
	piece.mesh = load(ROOT + part + ".res")
	piece.lod_bias = 1.85
	piece.visibility_range_end = 135.
	_attach(parent, piece, paint)
	return piece


func _change_head(unit: Instrument, relay: bool) -> void:
	if unit.crown:
		unit.crown.free()
	if unit.mast:
		unit.mast.free()
		unit.mast = null
	var west := unit.bit == 1
	var part := _biome + ("_west" if west else "_east")
	if relay:
		part = "dish" if west else "orrery"
		unit.mast = _mount(unit.body, "mast", unit.material)
		unit.mast.position.y = HEAD
	unit.crown = _mount(unit.body, part, unit.material)
	# At 540p the first automatic LOD can remove the whole working part
	# of the basalt press. Keep the smaller heads intact from spawn, while
	# the heavy stands can already step down beyond interaction range.
	unit.crown.lod_bias = 3.6


func set_state(state: int) -> void:
	if state == _state:
		return
	var relay := state >= 4
	var replace := _state < 0 or relay != (_state >= 4)
	for unit in _tools:
		if replace:
			_change_head(unit, relay)
		var done := state == 8 or (state & unit.bit) != 0
		# A loaded reading is already settled. Only a real new check moves
		# the plunger or kicks the slew drive into its locked position.
		if not replace and done == unit.matched:
			continue
		unit.start = maxf(0., _pose) if done and not replace else -1.
		unit.from_angle = unit.crown.rotation.y
		unit.matched = done
		unit.material.set_shader_parameter(&"matched", done)
		_aim(unit, maxf(0., _pose))
	_state = state


func _aim(unit: Instrument, age: float) -> void:
	var side := -1. if unit.bit == 1 else 1.
	var at := age + _phase + side * .73
	var pulse := .0
	var aligned := 1.
	if unit.start >= 0.:
		var t := clampf((age-unit.start)/.77, 0., 1.)
		pulse = sin(PI*t)
		aligned = smoothstep(0., .84, t)
		if t >= 1.:
			unit.start = -1.
	unit.material.set_shader_parameter(&"travel", pulse)
	if not unit.matched:
		unit.material.set_shader_parameter(&"time", at)
	var height := HEAD
	var angle := .0
	if unit.mast:
		height += EXTENSION
		angle = side * (.465 if unit.matched else .55*sin(at*.94))
		angle = lerp_angle(unit.from_angle, angle, aligned) + side * .19*pulse
	elif _biome == "steppe" and unit.bit == 1:
		angle = fposmod(at*2.34, TAU)
	else:
		height -= .067*pulse
		angle = side * (.197 if unit.matched else .168*sin(at*1.21))
		angle = lerp_angle(unit.from_angle, angle, aligned) + side * .43*pulse
	unit.crown.position.y = height
	unit.crown.rotation.y = angle


func tick(age: float, dock: float) -> void:
	if not _deck:
		return
	if dock != _dock:
		_dock = dock
		_deck.set_shader_parameter(&"dock", dock)
		_leaf.set_shader_parameter(&"dock", dock)
	if age >= _pose and age - _pose < .032:
		return
	_pose = age
	if _state >= 0:
		for unit in _tools:
			# The anemometer still responds to the wind after its reading.
			var spinning := _biome == "steppe" and unit.bit == 1 and not unit.mast
			if not unit.matched or unit.start >= 0. or spinning:
				_aim(unit, age)
