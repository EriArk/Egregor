# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Per-landing visuals only. FrontierField owns the clock, layers and lifetime.
## No autonomous animation, physics, input, save data or borrowed scene nodes.
const Survey := preload("shorelife/terrain.gd")
const Flight := preload("shorelife/flight.gd")
const Wings := preload("shorelife/airfoils.gd")
const Pollinators := preload("shorelife/pollinators.gd")
const Drifts := preload("shorelife/drifts.gd")
const Vents := preload("shorelife/fumaroles.gd")
const Weather := preload("island_weather.gd")
var _weather: Weather
var _sky: ShaderMaterial
var _flight: Flight
var _outer: Flight
var _insects: Pollinators
var _drift: Drifts
var _vents: Vents
var _time := 0.

func build(shore, _ship) -> void:
	name = "Shorelife"
	var land := Survey.new(shore)
	_weather = shore.climate.weather
	_sky = shore.sky
	var sites := land.openings()
	if land.biome not in ["fen", "ember"]:
		_flight = Flight.new(land)
		Wings.flock(self, land.biome, _flight.members)
		_outer = Flight.new(land, true)
		Wings.offshore(self, _outer.members, _flight.members[0])
	if land.biome == "ember":
		_vents = Vents.new(self, land, sites)
		sites = _vents.sources
	_drift = Drifts.new(self, land.biome, land.seed_id, sites)
	if land.biome in ["reed", "fen"]:
		var homes := sites.slice(0, 5)
		if land.biome == "reed":
			var pools := land.shallows()
			# Opposite banks can be more than a visibility range apart.
			for pool in pools:
				_drift.add(self, PackedVector3Array([pool]), 12)
			homes.append_array(pools)
		_insects = Pollinators.new(self, land.biome == "reed", land.seed_id, homes)
	_pose(Vector3.ZERO)

func tick(dt: float, camera: Camera3D) -> void:
	if dt <= 0. or not is_visible_in_tree() or get_tree().paused:
		return
	_time += dt
	var eye := to_local(camera.global_position) if camera else Vector3.ZERO
	if eye.length_squared() < 240. * 240.:
		_pose(eye)

func _pose(eye: Vector3) -> void:
	var wind := _weather.wind if _weather.wind != Vector2.ZERO else _weather.axis * .58
	var day = _sky.get_shader_parameter("day_factor")
	var night := 1. - float(day) if day != null else .0
	if _flight:
		_flight.pose(_time, wind, night)
		_outer.pose(_time, wind, night)
	if _insects:
		_insects.pose(_time, wind, night, _weather.rain, eye)
	_drift.pose(_time, wind, night, _weather.rain)
	if _vents and not _vents.sources.is_empty():
		_vents.vapour.set_shader_parameter("age", _time)
		_vents.vapour.set_shader_parameter("wind", wind)
		_vents.vapour.set_shader_parameter("night", night)
