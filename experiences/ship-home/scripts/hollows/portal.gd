# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A reversible field-local spring. The host owns the visit, its clock and
## the two journal contacts. Never borrow or edit the travelling island.
const Site := preload("site.gd")
const Formation := preload("formation.gd")
const Bank := preload("bank.gd")
const Spring := preload("spring.gd")
const Cavern := preload("../geodes/cavern.gd")
const Coast := preload("../atlas_coast.gd")
const BANK := preload("res://shaders/hollows/bank.gdshader")
const WATER := preload("res://shaders/hollows/spring.gdshader")
const ORIGIN := Vector3(Site.CENTRE.x, 0., Site.CENTRE.y)
const FRAME := Basis(Vector3.UP, Site.LOOK)
const DURATION := 1.56
const REACH := 114.

var ready_here := false
var spot := Vector3.INF
var look := Site.LOOK
var spawn := Vector3.INF
var yaw := 0.
var waypoints := PackedVector3Array()
var _sky: ShaderMaterial
var _rock := ShaderMaterial.new()
var _water := ShaderMaterial.new()
var _glow: OmniLight3D
var _mask := -1
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _age := 0.
var _elapsed := DURATION
var _wait := 0.
var _last := -1.

# The cleared shelf should always be level. Refuse a malformed or moved
# shore instead of offering the action in the air or under a future slope.
static func supported(entry: Dictionary) -> bool:
	if entry.get("kind") != "island" or not entry.get("habitat") is Dictionary \
			or not entry.get("key") is String or entry.key.is_empty() \
			or not Cavern.PALETTES.has(entry.habitat.get("biome")) or not entry.get("land") is Dictionary:
		return false
	var land: Dictionary = entry.land
	if not land.get("form") is String or not land.get("angle") is float \
			or not land.get("radius") is float or not is_finite(land.angle) \
			or not is_finite(land.radius) or land.radius <= 0.:
		return false
	var coast := Coast.new(true)
	var samples := PackedVector2Array([Site.CENTRE])
	for point in Site.route():
		samples.append(Vector2(point.x, point.z))
	for i in 8:
		samples.append(Site.CENTRE + Vector2.from_angle(TAU * i / 8.) * Site.RADIUS)
	for p in samples:
		var h := coast.shore_height(p + Coast.PAD_FROM_CENTER, land.radius, land.angle, land.form)
		if not is_finite(h) or absf(h) >= .002:
			return false
	return true

func build(field) -> void:
	if ready_here or not is_instance_valid(field) or not supported(field.entry):
		return
	name = "ShoreHollow"
	var rock := Formation.new(field.entry)
	Bank.new(rock)
	var source := Spring.new(rock)
	var outcrop := Node3D.new()
	outcrop.name = "Hollow"
	add_child(outcrop)
	outcrop.transform = Transform3D(FRAME, ORIGIN)
	_sky = field.sky
	_rock.shader = BANK
	_water.shader = WATER
	# The same pigment, mineral and water colours continue under the lip.
	var tile := ImageTexture.create_from_image(load(Cavern.PIGMENT) as Image)
	_rock.set_shader_parameter("pigment", tile)
	_rock.set_shader_parameter("pitch", Cavern.BEDDING[rock.biome])
	_rock.set_shader_parameter("phase", rock.phase)
	for i in Cavern.INKS.size():
		var ink: String = Cavern.INKS[i]
		var c := Color(Cavern.PALETTES[rock.biome][i])
		var tone := Vector3(c.r, c.g, c.b)
		if ink != "haze":
			_rock.set_shader_parameter(ink, tone)
		if ink in ["mineral", "lake"]:
			_water.set_shader_parameter(ink, tone)
	var bank := rock.stone.mount(outcrop, "WeatheredArch", _rock)
	var fall := source.water.mount(outcrop, "Headwater", _water)
	bank.visibility_range_end = REACH
	bank.extra_cull_margin = .21
	fall.visibility_range_end = 74.
	fall.extra_cull_margin = 2.1
	rock.stone.enclose(outcrop, field.FLOOR)
	_glow = OmniLight3D.new()
	outcrop.add_child(_glow)
	_glow.position = Vector3(.6, 1.06, 1.34)
	_glow.light_color = Color(Cavern.PALETTES[rock.biome][5]).lerp(Color.WHITE, .42)
	_glow.omni_range = 3.83
	_glow.shadow_enabled = false
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 10.
	_glow.distance_fade_length = 9.
	spot = Site.SPOT
	spawn = Site.RETURN
	waypoints = Site.route()
	var exit := spawn - waypoints[-3]
	yaw = atan2(exit.x, exit.z)
	ready_here = true
	activate(0, false)

func nearby(feet: Vector3) -> bool:
	return ready_here and Site.near(feet)

func guide(feet: Vector3) -> Vector3:
	var target := Site.bearing(feet, waypoints)
	if not ready_here or not feet.is_finite() or (feet.z >= -.8 and feet.x <= 18.8):
		return target
	# From the northern apron, stay on the existing lookout or street
	# approach until its junction. A straight arrow can cut the rail or
	# a parked wing. Read the current town so a charter needs no rebind.
	var shore := get_parent()
	if not shore:
		return target
	var watch = shore.get(&"overlook")
	var town = shore.get(&"town")
	var tracks: Array[PackedVector3Array] = []
	if watch:
		tracks.append(watch.waypoints)
	if town:
		tracks.append(town.waypoints)
		tracks.append(town.to_shop)
	var nearest := INF
	for route in tracks:
		var fork := route.find(waypoints[0])
		if fork < 0:
			continue
		for i in range(fork + 1, route.size()):
			var foot := Geometry3D.get_closest_point_to_segment(feet, route[i - 1], route[i])
			var gap := feet.distance_squared_to(foot)
			if gap > nearest:
				continue
			nearest = gap
			var j := i - 1
			while j > fork and feet.distance_to(route[j]) < Site.REACHED:
				j -= 1
			target = route[j]
	return target

func _state() -> Vector3:
	return _from.lerp(_to, smoothstep(.0, DURATION, _elapsed))

func activate(mask: int, animate: bool) -> void:
	if not ready_here or mask < 0 or mask > 3 or (mask == _mask and animate):
		return
	_from = _state()
	_to = Vector3(float(mask & 1), float((mask >> 1) & 1), float(mask == 3))
	_elapsed = 0. if animate and mask != _mask else DURATION
	_mask = mask
	_paint()

func _paint() -> void:
	var state := _state()
	var wave := sin(PI * _elapsed / DURATION) if _elapsed < DURATION else 0.
	for material in [_rock, _water]:
		material.set_shader_parameter("age", _age)
		material.set_shader_parameter("contact", state)
		material.set_shader_parameter("pulse", wave)
	_glow.light_energy = .22 + .21 * state.y + .60 * state.z + .47 * wave
	if _last < 0. or _age - _last >= .40:
		_last = _age
		if _sky:
			var day = _sky.get_shader_parameter("day_factor")
			var ray = _sky.get_shader_parameter("vault_light")
			if day is float:
				_rock.set_shader_parameter("day", day)
				_water.set_shader_parameter("day", day)
			if ray is Vector3 and ray.is_finite():
				_rock.set_shader_parameter("ray", FRAME.inverse() * ray)

func tick(dt: float, camera: Camera3D) -> void:
	if not ready_here or dt <= 0. or not is_finite(dt) or not is_visible_in_tree() or get_tree().paused:
		return
	_age += dt
	_elapsed = minf(DURATION, _elapsed + dt)
	_wait -= dt
	if _wait > 0.:
		return
	var d := .0
	if is_instance_valid(camera) and camera.is_inside_tree():
		d = to_local(camera.global_position).distance_squared_to(ORIGIN)
	_wait = .26 if d > 58. * 58. else .078 if d > 24. * 24. else 0.
	if d <= REACH * REACH:
		_paint()
