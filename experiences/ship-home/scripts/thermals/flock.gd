# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Local, visual-only high fauna. Mount once on the island Field after the
## borrowed shore is in position. Stir from the same global eye as Littoral.
const Ridge := preload("ridge.gd")
const Current := preload("current.gd")
const FlightPaint := preload("res://shaders/thermals/flight.gdshader")
const ART := "res://assets/frontier/thermals/"
const LIMIT := 10
# Half span in metres, airspeed, number below / above, strokes per second,
# glide interval, and shoulder rest, stroke arc, wrist lag and hindwing delay.
const KIN := {
	"orchard": [1.42, 7.7, 3, 3, 1.83, 5.3, Vector4(.09,.52,.47,.0)],
	"autumn": [1.11, 5.9, 5, 4, 2.42, 2.8, Vector4(.35,.86,.29,.23)],
	"steppe": [1.91, 9.3, 3, 2, 1.27, 7.1, Vector4(.13,.56,.53,.0)],
	"fen": [1.27, 4.6, 4, 3, .85, 3.2, Vector4(.19,.47,.61,.63)],
	"reed": [.91, 7.2, 5, 5, 5.57, 2.4, Vector4(.10,.49,.21,2.34)],
	"prism": [1.45, 8.7, 4, 3, 1.59, 5.8, Vector4(.15,.42,.73,1.15)],
	"ember": [1.56, 8.2, 4, 3, 2.07, 3.6, Vector4(.08,.79,.66,.0)]
}
var currents: Array[Current] = []
var _skin := ShaderMaterial.new()
var _fine: MultiMesh
var _far: MultiMesh
var _weather
var _hull: Node3D
var _clock := .0
var _day := 1.
var _light := -INF
var _id: String
var _tone: float
var _reach: float
var _wind := Vector2.ZERO
var _rain := .0
var _beat: float
var _rest: float

func _batch(key: String) -> MultiMesh:
	var view := MultiMeshInstance3D.new()
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.mesh = load(ART+key+".res")
	data.use_custom_data = true
	data.use_colors = RenderingServer.get_current_rendering_method()=="gl_compatibility"
	data.instance_count = LIMIT
	data.visible_instance_count = 0
	if data.use_colors:
		for i in LIMIT: data.set_instance_color(i,Color.WHITE)
	view.name = key.to_pascal_case()
	view.multimesh = data
	view.material_override = _skin
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	view.layers = 1<<15
	view.extra_cull_margin = 3.5
	add_child(view)
	return data

func mount(field) -> void:
	if _fine: return
	hide()
	if not field.climate or not field.terrain or not field.climate.id in KIN:
		return
	var chart := Ridge.new()
	if not chart.trace(field): return
	name = "IslandThermals"
	_id = field.climate.id
	_hull = field.hull
	_weather = field.climate.weather
	_wind = _weather.wind
	_rain = _weather.rain
	_reach = clampf(field.climate.recipe.reach*1.55,136.,325.)
	var rng := RandomNumberGenerator.new()
	rng.seed = field.entry.habitat.seed+2569
	_tone = rng.randf()
	var recipe: Array = KIN[_id]
	_beat = recipe[4]
	_rest = recipe[5]
	_skin.shader = FlightPaint
	_skin.set_shader_parameter("joints",recipe[6])
	currents.append(Current.new(chart,rng,_id,recipe[0],recipe[1],recipe[2],false))
	currents.append(Current.new(chart,rng,_id,recipe[0],recipe[1],recipe[3],true))
	_fine = _batch(_id)
	_far = _batch(_id+"_far")

func _strokes(path: Current, i: int, frame: Basis, fade: float) -> Color:
	var phase := path.phase+float(i)*2.39
	var t := _clock*.98 + phase
	var air := _wind.dot(Vector2(frame.z.x,frame.z.z).normalized())
	var climb := -frame.z.normalized().y
	var powered := .46+.35*climb+.23*_rain+.12*air
	var bout := sin(t*TAU/_rest+sin(.69*t)*.25)
	var strength := smoothstep(.71-2.*powered,1.28-2.*powered,bout)
	if _id == "fen" or _id == "reed": strength = .55+.45*strength
	var pulse := fposmod(t*_beat*(1.+.047*sin(phase))+.041*sin(.86*t),1.)
	var tint := .5+.31*(_tone*2.-1.)+.19*sin(phase)
	return Color(pulse,strength,tint,fade)

func stir(eye_position: Vector3, dt: float) -> void:
	if not _fine: return
	var eye := to_local(eye_position)
	if eye.y < -90.:
		hide()
		return
	show()
	var field := get_parent()
	if _light != field.light_time:
		_light = field.light_time
		if _light >= .0:
			_day = field.sky.get_shader_parameter("day_factor")
			_skin.set_shader_parameter("sunward",field.sun.global_basis.z)
			_skin.set_shader_parameter("light_filter",field.water.get_shader_parameter("light_filter"))
	_clock += dt
	var fraction := 1.-exp(-dt*2.1)
	_wind = _wind.lerp(_weather.wind,fraction)
	_rain = lerpf(_rain,_weather.rain,fraction)
	var ship := _hull.position if _hull.visible else Vector3(0.,-900.,0.)
	var horizon := _reach*(1.-.22*_rain)
	var near_count := 0
	var far_count := 0
	for path in currents:
		path.advance(dt,_wind,_rain)
		var limit := horizon if path.high else minf(horizon,121.)
		if path.point(path.distance).distance_to(eye)>limit+path.count*path.gap+16.:
			continue
		for i in path.count:
			var pose := path.pose(i,_clock,_wind,_rain,ship)
			var d := pose.origin.distance_to(eye)
			if d >= limit: continue
			# Avoid entering a wing during a camera cut, or flying through
			# the hull while it descends to an arbitrary alternate anchor.
			var fade := smoothstep(3.6,6.3,d)*(1.-smoothstep(.77*limit,limit,d))
			# Keep the full approach dissolve abeam of a moving hull. Above
			# the roof the same broad fade stippled an entire overhead pass.
			var offset := pose.origin-ship
			var full := lerpf(17.,13.,smoothstep(3.,7.,offset.y))
			fade *= smoothstep(12.,full,offset.length())
			if fade <= .0: continue
			var ink := _strokes(path,i,pose.basis,fade)
			var detail := 1.-smoothstep(35.,49.,d/pose.basis.x.length())
			if detail > .0:
				ink.a = fade*detail
				_fine.set_instance_transform(near_count,pose)
				_fine.set_instance_custom_data(near_count,ink)
				near_count += 1
			if detail < 1.:
				ink.a = fade*(1.-detail)
				_far.set_instance_transform(far_count,pose)
				_far.set_instance_custom_data(far_count,ink)
				far_count += 1
	_fine.visible_instance_count = near_count
	_far.visible_instance_count = far_count
	if near_count+far_count > 0:
		_skin.set_shader_parameter("air",Vector3(_clock,_day,_wind.length()))
