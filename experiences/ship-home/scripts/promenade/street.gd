# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The surveyed lots and their original joinery own the address. All additions
## are opaque fittings on those same parcels. No new floor, service or clock.
const Survey = preload("../districts/survey.gd")
const Workshop = preload("../districts/inside/workshop.gd")
const Weather = preload("../island_weather.gd")
const PATINA = preload("res://shaders/promenade/porcelain.gdshader")
const ROOT := "res://assets/frontier/promenade/street_"
const TABLE := ["breakfast", "kneading", "supper"]
const CLOTH := {
	"orchard": ["b73338", "28796b", "497e48"],
	"autumn": ["a12b3c", "c24d26", "5b4863"],
	"steppe": ["286678", "a8372a", "396781"],
	"reed": ["b8392d", "266684", "cb7124"],
	"fen": ["93516e", "428b76", "315692"],
	"prism": ["4d4097", "197c8a", "994069"],
	"ember": ["a13732", "37656c", "9d442b"]
}

## Both are Field-local, like FrontierDistrict.threshold and to_shop.
## +Z is the outward normal. route[-1] is a standing point, not the sill.
var door := Transform3D(Basis.IDENTITY, Vector3.INF)
var route := PackedVector3Array()
var _finish: ShaderMaterial
var _weather: Weather
var _table: MeshInstance3D
var _vane: MeshInstance3D
var _socket: Basis
var _progress := -1
var _day := -1.
var _clock := .0
var _next := .0


static func threshold(lot: Dictionary, span: Vector2) -> Transform3D:
	# Orchard portal() and its two distant impostors have the same centre.
	# Only the house stretches. The player and the .20 m deck offset do not.
	var axes := Basis(Vector3.UP, lot.yaw)
	var foot := Vector3(lot.center[0], lot.center[1], lot.center[2])
	var panel := Vector3(-.22 * lot.width, .20, lot.depth * (.5 + .104 / span.y))
	return Transform3D(axes, foot + axes * panel)


static func directions(plan: Survey, apron: PackedVector3Array, lot: Dictionary,
		frame: Transform3D) -> PackedVector3Array:
	# The first house can be *past* the depot on a turned gallery. Keep
	# the common console approach, then use the complete surveyed street.
	var points := apron.slice(0, apron.find(plan.route[0]))
	var lane: Array = plan.road[lot.road_node]
	var turn := Vector3(lane[0], lane[1] + .20, lane[2])
	for p in plan.route:
		points.append(p)
		if p.distance_squared_to(turn) < .000001:
			points.append(frame * Vector3(0, 0, .70))
			return points
	return PackedVector3Array()


func _part(label: String, frame: Transform3D, layer: int, reach: float) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label.to_pascal_case()
	piece.mesh = load(ROOT + label + ".res")
	piece.material_override = _finish
	piece.transform = frame
	piece.layers = layer
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.lod_bias = 1.27
	piece.extra_cull_margin = .055
	piece.visibility_range_end = reach
	piece.visibility_range_end_margin = 2.
	add_child(piece)
	return piece


func _home(plan: Survey, apron: PackedVector3Array, lot: Dictionary,
		model: MeshInstance3D, shell: Transform3D) -> void:
	var span: Vector2 = model.mesh.get_meta(&"span")
	door = threshold(lot, span)
	route = directions(plan, apron, lot, door)
	var layer := model.layers
	var upper := _part("loft_" + plan.biome, shell, layer, 250.)
	# The ridge socket is authored with the dormer. Only its location is
	# stretched. The guild weathervane spins on a round, upright bearing.
	var pin: Vector2 = upper.mesh.get_meta(&"span")
	_socket = door.basis
	_vane = _part("vane_" + plan.craft,
		Transform3D(_socket, shell * Vector3(pin.x, pin.y, -.12)), layer, 96.)
	var front := model.transform.translated_local(Vector3(0, .2, span.y * .5))
	_part("porch_" + plan.style, front.translated_local(Vector3(-.22 * span.x, 0, 0)), layer, 112.)
	_table = _part(TABLE[0], front.translated_local(Vector3(.216 * span.x, 0, 0)), layer, 58.)
	_progress = 0


func mount(town, entry: Dictionary) -> void:
	if _finish or not town.plan or town.plan.key != entry.key:
		return
	var plan: Survey = town.plan
	var parcels := {}
	for item in town.get_node("ArtisanVillage").get_children():
		if item is MeshInstance3D and item.has_meta(&"parcel"):
			parcels[item.get_meta(&"parcel")] = item
	_weather = town._climate.weather
	_finish = ShaderMaterial.new()
	_finish.shader = PATINA
	_finish.set_shader_parameter("wood", town._ink.get_shader_parameter("wood"))
	var dyes: Array = CLOTH[plan.biome]
	var seed := (plan.key + "/promenade/loom").hash()
	_finish.set_shader_parameter("linen", Color(dyes[seed % dyes.size()]))
	_finish.set_shader_parameter("guild", Color(Workshop.TRADES[plan.craft][0]))
	_finish.set_shader_parameter("foliage", Color(town._climate.recipe.leaf))
	_clock = (seed % 401) * .051
	for lot in plan.plots:
		if lot.kind not in ["quarters", "growhouse"]:
			continue
		var model: MeshInstance3D = parcels[lot.id]
		# The loft and wash frames are designed in the same 3.4 x 2.6 m
		# envelope. Fine porch work instead inherits the actual door scale.
		var axes := Basis(Vector3.UP, lot.yaw).scaled_local(Vector3(lot.width / 3.4, 1., lot.depth / 2.6))
		var shell := Transform3D(axes, model.position)
		if lot.kind == "growhouse":
			_part("nursery_" + plan.style, shell, model.layers, 125.)
		elif _table:
			_part("laundry_" + plan.style, shell, model.layers, 125.)
		else:
			_home(plan, town.waypoints, lot, model, shell)
	tick(0., to_global(door.origin), town._day)


func stage(progress: int) -> void:
	var next := clampi(progress, 0, TABLE.size() - 1)
	if not _table or _progress == next:
		return
	_progress = next
	_table.mesh = load(ROOT + TABLE[next] + ".res")
	_table.name = TABLE[next].to_pascal_case()
	_finish.set_shader_parameter("supper", next)


func tick(dt: float, eye_global: Vector3, day: float) -> void:
	if not _finish:
		return
	_clock += dt
	if not is_equal_approx(_day, day):
		_day = day
		_finish.set_shader_parameter("daylight", clampf(day, 0., 1.))
	if _clock < _next:
		return
	var d2 := eye_global.distance_squared_to(to_global(door.origin))
	_next = _clock + (.033 if d2 < 256. else .1 if d2 < 1296. else .36)
	if d2 > 10000.:
		return
	var wind := _weather.wind
	var breeze := .22 + .81 * wind.length()
	_finish.set_shader_parameter("air", Vector3(_clock, breeze, _weather.rain))
	var along := _socket.x.dot(Vector3(wind.x, 0., wind.y))
	var bearing := .65 * along + breeze * (.16 * sin(_clock * .92) + .074 * sin(_clock * 2.1))
	_vane.basis = _socket * Basis(Vector3.UP, bearing)


func drop() -> void:
	for part in get_children():
		part.free()
	_table = null
	_vane = null
	_weather = null
	_finish = null
	_progress = -1
	_day = -1.
	_next = 0.
	door = Transform3D(Basis.IDENTITY, Vector3.INF)
	route.clear()
