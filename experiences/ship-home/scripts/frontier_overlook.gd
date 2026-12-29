# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## An optional, reversible observation on a distant island. FrontierField
## owns the clock and lifetime. The host owns proximity gating, prompts,
## camera, audio, Back and the decision to store a completed observation.
signal cue(beat: String)

const Site := preload("overlook/site.gd")
const Banks := preload("overlook/banks.gd")
const Biome := preload("island_biome.gd")
const DURATION := Banks.Motion.DURATION
const TIMES := [1.2, 3.4, 5.6, DURATION]
const BEATS := ["lift", "crest", "settle", "finish"]

# Public positions are always local to FieldLanding, even though the art
# is built in a rotated frame centred on the opening between the two banks.
var destination := Vector3.INF
var waypoints := PackedVector3Array()
var focus := Vector3.INF
var forward := Site.INLAND
var site_id := ""
var biome := ""
var hour := .0
var day := .0
var rain := .0
var wind := Vector2.ZERO
var active := false
var elapsed := .0
var progress: float:
	get: return elapsed / DURATION

var _climate: Biome
var _banks: Banks
var _generation := 0
var _last := -INF
var _clock := .0
var _sun_time := -INF

static func reserved(p: Vector2, margin := 0.) -> bool:
	return Site.reserved(p,margin)

static func survey(entry: Dictionary) -> Dictionary:
	return Site.new(entry).survey()

func build(field) -> void:
	if _banks or not field.climate:
		return
	var site := Site.new(field.entry)
	var plan := site.survey()
	if plan.is_empty():
		return
	name = "FrontierOverlook"
	site_id = site.key
	biome = site.biome
	destination = plan.destination
	waypoints = plan.waypoints
	focus = plan.focus
	_climate = field.climate
	var centre: Vector3 = (plan.banks[0]+plan.banks[1])*.5
	transform = Transform3D(Basis(Site.RIGHT,Vector3.UP,-forward),centre-Vector3.UP*Site.Coast.GAP)
	_banks = Banks.new()
	_banks.build(self,site,plan,field.FLOOR)
	_banks.motion.inlet = 1 if _climate.weather.axis.dot(Site.ACROSS)<.0 else 0
	_sample(.0)
	_pose(true)

func near(field_point: Vector3, radius := 2.35) -> bool:
	return _banks != null and field_point.distance_squared_to(destination) <= radius*radius

func trigger() -> bool:
	if not _banks or active:
		return false
	_generation += 1
	elapsed = .0
	active = true
	cue.emit("start")
	return true

func cancel() -> void:
	if not active:
		return
	_generation += 1
	active = false
	elapsed = .0
	_pose(true)

func _advance(dt: float) -> void:
	var before := elapsed
	var sequence := _generation
	elapsed = minf(DURATION,elapsed+dt)
	for i in TIMES.size():
		if before < TIMES[i] and elapsed >= TIMES[i] - .000001:
			# Include exact 30/60 Hz boundaries after floating point summation.
			elapsed = maxf(elapsed,TIMES[i])
			if i == TIMES.size()-1:
				active = false
			cue.emit(BEATS[i])
			# A listener can abort (and even start again) during a long
			# frame. Do not deliver the old recording's subsequent cues.
			if _generation != sequence:
				return

func _sample(now: float) -> void:
	_clock = now
	hour = _climate.hour(now)
	day = Biome.Rhythm.light_at(hour)
	rain = _climate.weather.rain
	wind = _climate.weather.wind
	# Project a short soft shadow away from the field light. Use the
	# same sun path as IslandBiome.lighting without advancing its front.
	if absf(now-_sun_time) >= .5:
		_sun_time = now
		var cast := Vector2(cos((hour-6.)*TAU/24.),.45)
		cast *= day*(1.-.78*_climate.weather.cloud)
		_banks.shade.set_shader_parameter(&"cast_offset",cast)

func _pose(moving: bool) -> void:
	var gust := Vector2(wind.dot(Site.ACROSS),-wind.dot(Site.AXIS))
	var dawn := 1.-smoothstep(.55,3.18,absf(hour-6.33))
	var rush := smoothstep(.0,1.27,elapsed)*(1.-smoothstep(5.52,DURATION,elapsed))
	_banks.pose(_clock,elapsed,rush,gust,day,rain,dawn,moving)
	_last = _clock

# Pass the same world time as climate.lighting(), before its half-second
# throttle in Field.stir(). Never advance the shared weather a second time.
func tick(dt: float, camera: Camera3D, now: float) -> void:
	if not _banks or not is_visible_in_tree() or get_tree().paused or dt < .0:
		return
	_sample(now)
	var recording := active
	if active and dt > .0:
		_advance(dt)
	var range_sq := camera.global_position.distance_squared_to(global_position) if camera else .0
	if not recording:
		if range_sq > 12100.:
			return
		var interval := .15 if range_sq > 1600. else (.053 if range_sq > 169. else .0)
		if absf(now-_last) < interval:
			return
	_pose(recording or range_sq < 4900.)
