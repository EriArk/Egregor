# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One detached lower cavern for a single island visit. The host owns
## admission, the walker and its camera, the journal and every return path.
## Everything exposed here is in this room's local metres, including feet.
const Cut = preload("cut.gd")
const Shell = preload("shell.gd")
const Formations = preload("formations.gd")
const Spring = preload("spring.gd")
const Reveal = preload("reveal.gd")
const REVEAL_FOV := Reveal.FOV
const OFFSET := Vector3(0., -1536., 0.)
const PIGMENT := "res://assets/frontier/geodes/oxides.res"
const INKS := ["shadow_ink", "stone_ink", "sand_ink", "moss", "mineral", "lake", "haze", "sun"]
# Deep shadow, host rock, dry silt, patina, lode, pool, air and skylight.
const PALETTES := {
	"fen": ["18182f","685570","b0aa87","437c68","ffbe64","22c4ad","42878d","c6ffe8"],
	"reed": ["152e40","81786a","ded1a0","89b15a","ffab52","33c7ac","76bfb3","fffad0"],
	"prism": ["151435","71639b","b2b8e0","6d8bad","62fbff","36a9ea","687dc8","c9eeff"],
	"ember": ["1e172f","584652","bb805e","95453b","ff7738","36a1b3","b8645a","ffcc93"],
	"steppe": ["311928","ba6240","edbf79","b08d51","76fbeb","2abdc6","dc9669","ffdfa6"],
	"orchard": ["192b3c","937779","e6c692","7db959","ffcb6b","37c9ae","85b3aa","ffffbb"],
	"autumn": ["24182f","975755","edb370","be5536","ffe37b","51cabb","c48574","ffdb96"]
}
const BEDDING := {"fen": .9, "reed": .71, "prism": 1.75, "ember": .63,
	"steppe": 1.38, "orchard": 1.13, "autumn": 1.17}

var key: String
var biome: String
var layout: String
var spawn: Vector3
var yaw: float
var gate: Vector3
var vein: Vector3
var spring: Vector3
var ore: Vector3
var mouth: Vector3
var pool: Vector3
var fall := Vector3.INF
var lip := Vector3.INF
var water_y := .0
var trail := PackedVector3Array()
var banks := PackedVector3Array()
var shallows := PackedVector3Array()
var ceiling := PackedVector3Array()
var walls: Array[Transform3D] = []
var apertures := PackedVector3Array()

var _cut: Cut
var _lens: Reveal
var _feet := Vector3.INF
var _floor_mask: int
var _paint := ShaderMaterial.new()
var _water := ShaderMaterial.new()
var _spray := ShaderMaterial.new()
var _age := .0
var _day := 1.


func build(entry: Dictionary, floor_mask: int) -> void:
	if _cut or entry.get("kind") != "island" or floor_mask == 0:
		return
	if not entry.get("land") is Dictionary or not entry.get("habitat") is Dictionary \
			or not entry.land.get("form") is String or not PALETTES.has(entry.habitat.get("biome")) \
			or not entry.get("key") is String or entry.key.is_empty():
		return
	name = "LowerCavern"
	_floor_mask = floor_mask
	_cut = Cut.new(entry)
	key = _cut.key
	biome = _cut.biome
	layout = _cut.layout
	trail = _cut.tread.slice(Cut.GATE, Cut.SPRING + 1)
	gate = _cut.tread[Cut.GATE]
	spawn = _cut.tread[Cut.START] + Vector3.UP * .08
	vein = _cut.tread[_cut.seam]
	spring = _cut.tread[Cut.SPRING]
	var heading := spawn - _cut.tread[Cut.START + 6]
	yaw = atan2(heading.x, heading.z)
	var shell := Shell.new(_cut)
	var formations := Formations.new(shell)
	var cascade := Spring.new(shell)
	ore = shell.ore
	mouth = shell.mouth
	pool = shell.pool
	fall = shell.fall
	lip = shell.lip
	for opening in shell.windows:
		apertures.append(Vector3(opening.x, opening.y, opening.z))
	banks = formations.banks
	shallows = formations.shallows
	ceiling = formations.ceiling
	walls = formations.walls
	_paint.shader = preload("res://shaders/geodes/stone.gdshader")
	_water.shader = preload("res://shaders/geodes/water.gdshader")
	_spray.shader = preload("res://shaders/geodes/spray.gdshader")
	var pigment := ImageTexture.create_from_image(load(PIGMENT) as Image)
	for material in [_paint, _water]:
		material.set_shader_parameter("pigment", pigment)
		material.set_shader_parameter("crown", shell.windows[0])
		material.set_shader_parameter("chimney", shell.windows[1])
		material.set_shader_parameter("mouth", mouth)
		material.set_shader_parameter("ore", ore)
		material.set_shader_parameter("fall", fall)
		material.set_shader_parameter("lean", Vector2(-.154 * _cut.side, .114))
		material.set_shader_parameter("pitch", BEDDING[biome])
		for i in INKS.size():
			var c := Color(PALETTES[biome][i])
			material.set_shader_parameter(INKS[i], Vector3(c.r, c.g, c.b))
	_paint.set_shader_parameter("rear_wall", _cut.tread[-1].z)
	for i in formations.footings.size():
		_water.set_shader_parameter("footing_" + str(i), formations.footings[i])
	_spray.set_shader_parameter("fall", fall)
	shell.stone.mount(self, "Strata", _paint)
	shell.water.mount(self, "PlungePool", _water)
	cascade.spray.mount(self, "Spray", _spray).extra_cull_margin = 1.3
	shell.stone.enclose(self, floor_mask)
	var glow := OmniLight3D.new()
	glow.name = "MineralLight"
	glow.position = ore + shell.inward * 1.07 + Vector3.UP * 1.31
	glow.light_color = Color(PALETTES[biome][4])
	glow.omni_range = 4.2
	glow.light_energy = .89
	glow.shadow_enabled = false
	add_child(glow)
	tick(0., spawn)


func ground_at(xz: Vector2) -> float:
	return _cut.ground(xz) if _cut else -INF


func outside(feet_local: Vector3) -> bool:
	if not _cut or not feet_local.is_finite():
		return true
	var row := _cut.row(feet_local.z)
	if row < -1.6 or row > Cut.ROWS + 2.8 or feet_local.y < -1.44 or feet_local.y > _cut.high + 7.:
		return true
	var i := clampi(roundi(row), 0, Cut.ROWS)
	return absf(feet_local.x - _cut.nave[i].x) > _cut.width[i] + 3.4


func nearby(feet_local: Vector3) -> String:
	if outside(feet_local):
		return ""
	if feet_local.distance_squared_to(gate) <= 2.43 * 2.43 and absf(feet_local.y - gate.y) < 1.02:
		return "exit"
	if feet_local.distance_squared_to(vein) <= 1.88 * 1.88 and absf(feet_local.y - vein.y) < .79:
		return "vein"
	if feet_local.distance_squared_to(spring) <= 1.96 * 1.96 and absf(feet_local.y - spring.y) < .79:
		return "spring"
	return ""


func next_point(feet_local: Vector3, target: String) -> Vector3:
	return _cut.guide(feet_local, target) if not outside(feet_local) else Vector3.INF


## Room-local Camera3D transform, fixed vertical FOV 56 degrees. The
## host supplies linear 0..1 over 4.8 seconds and applies the room basis.
func reveal(which: String, u: float) -> Transform3D:
	if not _cut or which not in ["vein", "spring"] or not is_finite(u):
		return Transform3D.IDENTITY
	var subject := spring if which == "spring" else vein
	if nearby(_feet) == which:
		subject = _feet
	if not _lens or _lens.station != which or _lens.feet.distance_squared_to(subject) > .09:
		_lens = Reveal.new(self, which, subject, _floor_mask)
	return _lens.pose(u)


func illuminate(day: float) -> void:
	if not _cut or not is_finite(day):
		return
	var value := clampf(day, 0., 1.)
	if value == _day:
		return
	_day = value
	for material in [_paint, _water, _spray]:
		material.set_shader_parameter("day", _day)


func tick(dt: float, feet_local: Vector3) -> void:
	if not _cut or not is_finite(dt) or dt < 0. or not feet_local.is_finite():
		return
	_feet = feet_local
	_age += dt
	_paint.set_shader_parameter("feet", feet_local)
	_water.set_shader_parameter("feet", feet_local)
	_paint.set_shader_parameter("age", _age)
	_water.set_shader_parameter("age", _age)
	_spray.set_shader_parameter("age", _age)
