# SPDX-License-Identifier: GPL-3.0-or-later
extends MultiMeshInstance3D
## Loose matter on a confirmed off-apron approach. Attach beneath FieldSkids
## before releasing the survey, then tick immediately after posing the legs.
## All motion follows that playhead, including pauses, cuts and extraction.
const Skids := preload("frontier_skids.gd")
const Ground := preload("frontier_ground.gd")
const Weather := preload("island_weather.gd")
const FieldNoise := preload("field_noise.gd")
const Matter := preload("downwash/matter.gd")
const Paths := preload("downwash/paths.gd")
const Flow := preload("res://shaders/downwash/runout.gdshader")
const DENSITY := {"Off": 0., "Reduced": .35, "Normal": .70, "Full": 1.}

var _gear: Skids
var _hull: Node3D
var _weather: Weather
var _sky: ShaderMaterial
var _display: Node
var _instruments
var _ink: ShaderMaterial
var _arrival: float
var _lift: float


func build(v, ground) -> void:
	if multimesh:
		return
	name = "FrontierDownwash"
	hide()
	_gear = get_parent() as Skids
	if not _gear or _gear.legs.size() != 4 or not ground:
		return
	var climate = v.shore.climate
	if not climate or not Matter.STOCK.has(climate.id):
		return
	_hull = v.shore.hull
	_instruments = v.ship.get("instruments")
	_display = get_node_or_null("/root/GameDisplay")
	_sky = v.shore.sky
	_weather = climate.weather
	_arrival = v.ARRIVAL
	_lift = v.descent.LIFT_TIME
	var stock: Array = Matter.STOCK[climate.id]
	_ink = ShaderMaterial.new()
	_ink.shader = Flow
	_ink.set_shader_parameter(&"eddies", FieldNoise.texture())
	_ink.set_shader_parameter(&"root_tint", Color(stock[0]))
	_ink.set_shader_parameter(&"tip_tint", Color(stock[1]))
	_ink.set_shader_parameter(&"fines", Color(Color(stock[2]), stock[3]))
	_ink.set_shader_parameter(&"airtime", stock[4])
	material_override = _ink
	layers = Skids.Kit.LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Even an invisible approach can be followed by a visible takeoff
	# after a settings change. Reserve only the Reduced tracks in that case.
	var budget: float = maxf(_density(), DENSITY.Reduced) if _gain() > .001 else DENSITY.Reduced
	multimesh = Paths.scatter(ground, _gear, climate.tile_seed, Matter.new().make(climate.id), budget)
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-14., -6., -14.), Vector3(28., 14., 28.))


func _density() -> float:
	return DENSITY.get(_display.values.get("Particles"), .7) if _display else .7


func _gain() -> float:
	return clampf(_instruments.effect_gain, 0., 1.) if _instruments else 1.


func _idle() -> void:
	if visible:
		hide()
		multimesh.visible_instance_count = 0


func tick(progress: float, rising: bool) -> void:
	if not multimesh:
		return
	if not is_finite(progress) or progress <= 0. or progress >= 1. or not _gear.visible \
			or _gear.locked or not is_instance_valid(_hull) or not _hull.visible:
		_idle()
		return
	var rise := _hull.position.y - _gear.position.y - Ground.RISE
	var gain := _gain()
	var count := ceili(multimesh.instance_count * _density())
	if count == 0 or gain <= .001 or rise < -.001 or rise > 13. or (rising and progress >= .86):
		_idle()
		return
	var push := Vector4.ZERO
	for i in 4:
		var leg := _gear.legs[i]
		var height := rise + leg.mount.y - leg.contact.y
		push[i] = (1. - smoothstep(3.4, 15., height)) * (1. - leg.pressure)
	# The height term slows horizontal travel while the vessel is high and
	# moving fastest. A reverse shot still pushes outwards. No TIME, delta
	# accumulation, frame-dependent emitter, or per-instance writes.
	var travel := progress + maxf(0., rise) * .01
	var seconds := (1. - travel) * _lift if rising else travel * _arrival
	var cutoff := -.14 * _lift if rising else .838 * _arrival
	# A last flight of grit can complete its arc after the valves close.
	var carry := .0
	if not rising and rise < .5:
		carry = (1. - smoothstep(.08, .5, rise)) * (1. - smoothstep(.86, .985, progress))
	if maxf(push[push.max_axis_index()], carry) * gain < .003:
		_idle()
		return
	var day: float = _sky.get_shader_parameter(&"day_factor")
	_ink.set_shader_parameter(&"weather", Vector4(_weather.wind.x, _weather.wind.y, day, _weather.rain))
	_ink.set_shader_parameter(&"playhead", Vector4(seconds, cutoff, carry, gain))
	_ink.set_shader_parameter(&"pressure", push)
	if multimesh.visible_instance_count != count:
		multimesh.visible_instance_count = count
	if not visible:
		show()
