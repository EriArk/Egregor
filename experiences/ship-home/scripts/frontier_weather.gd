# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Short-lived, island-local atmosphere. The host samples the weather and
## owns this node, the pause policy and the one world clock. No TIME shader
## uniform: gusts and showers stop when FrontierVisit stops stepping.
const Squalls := preload("frontier_weather/squalls.gd")
const Weather := preload("island_weather.gd")
const FieldNoise := preload("field_noise.gd")
const Survey := preload("districts/survey.gd")
const DROPS := 800
const SKY_LAYER := 1 << 15
const DENSITY := {"Reduced":.4, "Normal":.75, "Full":1.}
const REACH := {"Near":16., "Normal":19., "Far":22.}
# Suspended material, its sun-facing tips, ground veil, blade length
# and width in metres. The glass reef sheds mineral scales.
const PALETTES := {
	"orchard": ["70a33c", "fff8cc", "fff4b7", .19, .10],
	"autumn": ["b62616", "ffe878", "ffdaa4", .245, .128],
	"reed": ["d49b55", "fffce2", "e1fff4", .16, .064],
	"fen": ["71b28a", "d5fff1", "aceaed", .165, .072],
	"prism": ["82a6ff", "d4ffff", "aaebff", .131, .088],
	"steppe": ["b54e14", "ffe99d", "ffe6ae", .18, .06],
	"ember": ["442439", "ffb54f", "f69876", .114, .068],
}
var _weather: Weather
var _island: String
var _display: Node
var _instruments
var _ground: Squalls
var _banks: MultiMeshInstance3D
var _flecks: MultiMeshInstance3D
var _rain: MultiMeshInstance3D
var _cloud := ShaderMaterial.new()
var _blade := ShaderMaterial.new()
var _drop := ShaderMaterial.new()
var _clock := -1.
var _distance := .0
var _flow := Vector2.ZERO
var _velocity := Vector2.ZERO
var _wind := Vector2.ZERO
var _eye := Vector3.ZERO
var _town := false

func build(shore, ship) -> void:
	name = "FrontierWeather"
	_island = shore.climate.id
	_weather = shore.climate.weather
	_instruments = ship.get("instruments")
	_display = get_node_or_null("/root/GameDisplay")
	var palette: Array = PALETTES[_island]
	_cloud.shader = preload("frontier_weather/banks.gdshader")
	_cloud.set_shader_parameter("eddies", FieldNoise.texture())
	_cloud.set_shader_parameter("dry", _weather.dry)
	_blade.shader = preload("frontier_weather/flecks.gdshader")
	_blade.set_shader_parameter("dark", Color(palette[0]))
	_blade.set_shader_parameter("pale", Color(palette[1]))
	_blade.set_shader_parameter("ash", _island == "ember")
	_blade.set_shader_parameter("chaff", _island == "steppe")
	_banks = _batch("GroundWind", QuadMesh.new(), _cloud, Squalls.COUNT*2)
	_flecks = _batch("Windfall", _leaf(palette[3], palette[4]), _blade, Squalls.COUNT*8)
	_ground = Squalls.new(shore, _banks.multimesh, _flecks.multimesh)
	if not _weather.dry:
		_drop.shader = preload("frontier_weather/shower.gdshader")
		_rain = _batch("PassingRain", QuadMesh.new(), _drop, DROPS)
		_rain.custom_aabb = AABB(Vector3(-11.,-7.,-11.),Vector3(22.,14.,22.))
		var rng := RandomNumberGenerator.new()
		rng.seed = shore.climate.tile_seed + 8911
		for i in DROPS:
			_rain.multimesh.set_instance_custom_data(i, Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))

func _batch(label: String, mesh: Mesh, material: ShaderMaterial, count: int) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = count
	# A streaming row is invisible until its first terrain sample.
	for i in count:
		batch.set_instance_transform(i, Transform3D.IDENTITY)
		if material != _drop: batch.set_instance_custom_data(i, Color.TRANSPARENT)
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = batch
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 13.
	node.layers = SKY_LAYER
	node.hide()
	add_child(node)
	return node

# Two uneven surfaces, cupped along the central vein. Coloured per
# instance in the shader. All of a site's seeds share this tiny mesh.
static func _leaf(span: float, width: float) -> ArrayMesh:
	var points := PackedVector3Array([
		Vector3(-.5,0.,0.), Vector3(-.17,.05,.39), Vector3(-.14,.16,0.),
		Vector3(-.17,.02,-.34), Vector3(.18,.05,.51), Vector3(.2,.18,0.),
		Vector3(.18,-.08,-.49), Vector3(.5,.22,.08)])
	var uv := PackedVector2Array()
	for i in points.size():
		uv.append(Vector2(1. if i in [2,5,7] else .0,.0))
		points[i] *= Vector3(span,width,width)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2, 0,2,3, 1,4,2, 4,5,2, 2,5,3, 5,6,3, 4,7,5, 5,7,6])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# Called just after climate.lighting(), including upgrades while on foot.
func illuminate(data: Dictionary, now: float) -> void:
	# tick() already integrated the elapsed visit time. Any residual beyond
	# round-off is a clock seek, even a fraction of a second backwards.
	# Reset both flows at that instant, keeping normal half-second wind
	# updates smooth when the clocks agree.
	if _clock < 0. or absf(now-_clock) > .001:
		_wind = _weather.wind
		_distance = fposmod(now*.72, 720.)
		_flow = (_weather.offset*3.).posmod(20.)
	_clock = now
	_velocity = _weather.velocity
	var prefs: Dictionary = _display.values if _display else {}
	var density: float = DENSITY.get(prefs.get("Particles"),.75)
	var reach: float = REACH.get(prefs.get("Scenery distance"),19.)
	var gain := clampf(_instruments.effect_gain, .0, 1.) if _instruments else 1.
	var wet := smoothstep(.02, .78, _weather.rain)
	var strength := smoothstep(.28, .94, _weather.wind.length())
	var haze: Color = data.haze
	var value: float = .118 + .11*data.edge + .17*wet
	if _island in ["reed","fen"]: value += .185 + .09*(1.-data.day)
	if _weather.dry: value = .22 + .25*strength
	var tint := haze.lerp(Color(PALETTES[_island][2]), .39 + .39*data.day)
	tint.a = value * gain
	_cloud.set_shader_parameter("veil", tint)
	_cloud.set_shader_parameter("reach", reach)
	_count(_banks, density, tint.a)
	var light: Vector3 = data.light
	var shine := Vector3.ONE.lerp(light,.69)
	if _island == "ember": shine = shine.lerp(Vector3.ONE,.27)
	var alpha := gain * (.8 + .19*strength) * (1.-wet)
	_blade.set_shader_parameter("sun", Vector4(shine.x, shine.y, shine.z, alpha))
	_blade.set_shader_parameter("reach", reach)
	# As the shower builds, winnow the fine material before it disappears.
	# Even a glass reef's relatively weak maximum can retire this draw.
	_count(_flecks, density * (1. - .68*wet), alpha)
	if _rain:
		var shore = get_parent()
		if shore.town and not _town:
			_cover(shore.town.plan)
			_town = true
		var water := haze.lerp(Color("c9ebff"), .47 + .4*data.day)
		water.a = .5*gain*smoothstep(.02, .3, _weather.rain)
		_drop.set_shader_parameter("water", water)
		_drop.set_shader_parameter("wind", _velocity)
		_count(_rain, density * _weather.rain, water.a)
	_pose()

func _cover(plan: Survey) -> void:
	var boxes := PackedVector4Array()
	boxes.append(Vector4(10.12,1.51,15.08,4.41))
	var p := plan.shelter * Vector3(0,0,.24)
	boxes.append(Vector4(p.x-1.27,p.z-.89,p.x+1.27,p.z+.89))
	for plot in plan.plots:
		if boxes.size() == 8: break
		var rect := Survey.walls(plot).grow(.32)
		boxes.append(Vector4(rect.position.x,rect.position.y,rect.end.x,rect.end.y))
	_drop.set_shader_parameter("covered", boxes.size())
	boxes.resize(8)
	_drop.set_shader_parameter("roofs", boxes)
	_drop.set_shader_parameter("eaves", plan.floor_y + 3.4)

static func _count(node: MultiMeshInstance3D, density: float, opacity: float) -> void:
	var count := ceili(node.multimesh.instance_count * density) if opacity > .005 else 0
	node.visible = count > 0
	if node.multimesh.visible_instance_count != count:
		node.multimesh.visible_instance_count = count

func tick(dt: float, camera: Camera3D) -> void:
	if not camera or not is_visible_in_tree() or get_tree().paused: return
	_eye = to_local(camera.global_position)
	if dt <= 0. or _clock < 0.: return
	if _banks.visible or _flecks.visible: _ground.follow(_eye)
	_clock += dt
	_wind = _wind.lerp(_weather.wind, minf(1.,dt*7.))
	_distance = fposmod(_distance + _wind.length()*dt,720.)
	_flow = (_flow + _velocity*(3.*dt)).posmod(20.)
	_pose()

func _pose() -> void:
	var dir := _wind.normalized()
	var current := Vector4(dir.x,dir.y,_distance,fposmod(_clock,720.))
	if _banks.visible: _cloud.set_shader_parameter("air", current)
	if _flecks.visible: _blade.set_shader_parameter("air", current)
	if _rain and _rain.visible:
		_rain.position = _eye
		_drop.set_shader_parameter("eye", _eye)
		_drop.set_shader_parameter("drift", Vector3(_flow.x,fposmod(-_clock*10.,12.),_flow.y))
