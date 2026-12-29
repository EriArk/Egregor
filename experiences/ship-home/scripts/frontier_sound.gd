# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local gains only. ShipSound owns the Ambience bus, playback and fades.
const Rhythm = preload("res://addons/avatar/fauna/rhythm.gd")
const Porter = preload("frontier_art/porter.gd")
const Surf = preload("shorelife/surf.gd")
const BEDS: Array = [
	"atlas_apron", "atlas_cinder", "atlas_prism", "atlas_ochre",
	"atlas_sward", "atlas_dusk", "atlas_shower", "atlas_vault",
	"atlas_fold", "atlas_motor", "atlas_rail", "atlas_filament",
	"atlas_backwash", "atlas_blowhole",
]

static func mix(wanted: Dictionary, field, clock: float) -> void:
	if not field.active:
		return
	# An inter-site transfer has no shore and no player in shore coordinates.
	var ride = field.get(&"ride")
	if ride != null:
		wanted.erase("port")
		_transit(wanted, ride)
		return
	var kind: String = field.entry.get("kind", "")
	if kind not in ["station", "island", "relic", "knot", "tear"]:
		return
	var present: bool = field.visiting
	if kind == "island" and present and not is_instance_valid(field.get(&"shore")):
		return
	var arrival := 1.0 if present else smoothstep(.17, .96, field.elapsed / field.ARRIVAL)
	var at: Vector3 = field.local() if present else Vector3.ZERO
	match kind:
		"station":
			var hall=field.get(&"room")
			if present and hall:
				_exchange(wanted,hall,at-hall.position)
				return
			var desk := 1.0 - smoothstep(2., 17., at.distance_to(field.shore.desk)) if present else .0
			wanted.port = wanted.get("port", .0) * (.27 + .25 * desk) * arrival
			wanted.atlas_apron = arrival * (.119 + .019 * desk + .008 * sin(.19 * clock))
		"island":
			if present and field.get(&"shop"):
				preload("districts/workshop_sound.gd").interior(wanted)
				return
			var film=field.get(&"film")
			if film:
				var braking := 1. - smoothstep(1.94, 3.38, film.elapsed)
				wanted.atlas_motor = .131 * braking
				wanted.atlas_filament = .048 * braking
			if present and field.shore.climate:
				_island(wanted, field.shore.climate, clock)
		"relic", "knot", "tear":
			# Drop the generic exterior fan in spaces with no air plant.
			wanted.erase("port")
			_ancient(wanted, kind, field.shore.relic if present else null, at, clock, arrival)
			return
	if present and field.shore.has_method(&"cargo"):
		_hoist(wanted, field.shore.cargo(), at)
	if kind == "island" and present and field.shore.climate:
		Surf.mix(wanted, field, at)

# Muffled train through glass. Read the actual moving carriage position,
# not another timer, so a pause also holds the sound of the pass.
static func _exchange(wanted: Dictionary, hall, feet: Vector3) -> void:
	var train: Vector3 = hall.train()
	var machine: Vector3 = hall.machine()
	var ear := feet + Vector3.UP * 1.43
	var reach := 1. - smoothstep(6., 17., ear.distance_to(train)) if train.is_finite() else 0.
	var near := 1. - smoothstep(2., 10., ear.distance_to(machine)) if machine.is_finite() else 0.
	wanted.port = .024
	wanted.atlas_apron = .065 - .018 * near
	if reach > .012:
		wanted.atlas_rail = .073 * reach
	match hall.family:
		"prism": wanted.atlas_filament = .013 + .058 * near
		"cinder": wanted.atlas_motor = .017 + .078 * near
		"sounding": wanted.atlas_fold = .012 + .056 * near

static func _island(wanted: Dictionary, climate, clock: float) -> void:
	# Reuse the front sampled by shore lighting. Never advance it here.
	var wind := smoothstep(.26, .99, climate.weather.wind.length())
	var wet := smoothstep(.025, .92, climate.weather.rain)
	var day := Rhythm.light_at(climate.hour(clock))
	var breeze: float = wanted.get("windscape", .0)
	match climate.id:
		"ember":
			wanted.windscape = breeze * .44
			wanted.atlas_cinder = .131 + .032 * day + .019 * wind
		"prism":
			wanted.windscape = breeze * .48
			wanted.atlas_prism = (.099 + .058 * wind + .022 * (1. - day)) * (1. - .38 * wet)
		"steppe":
			wanted.windscape = breeze * .52
			wanted.atlas_ochre = .076 + .074 * wind + .017 * day
		"orchard", "autumn", "fen", "reed":
			var marsh: bool = climate.id in ["fen", "reed"]
			wanted.windscape = breeze * (.55 if marsh else .73)
			var leaves := .72 if climate.id == "fen" else (1.16 if climate.id == "autumn" else 1.)
			wanted.atlas_sward = (.046 + .059 * wind + .017 * day) * leaves * (1. - .57 * wet)
			var night := (1. - day) * (1. - smoothstep(.05, .55, wet))
			if night > .02:
				wanted.atlas_dusk = (.099 if marsh else .076) * night
	if wet > .01:
		wanted.atlas_shower = .158 * wet

static func _ancient(wanted: Dictionary, kind: String, site, at: Vector3, clock: float, arrival: float) -> void:
	# Only respond to an actual nearby object. An undiscovered destination
	# cannot be revealed through the mix. Completed mechanisms settle.
	var riding: bool = site != null and site.riding
	var quiet: bool = site != null and site.complete()
	var near: bool = site != null and not quiet and not riding and site.nearby(at) >= 0
	var energy := arrival * (.53 if quiet else (1.21 if near else 1.))
	var swell := .5 + .5 * sin(.23 * clock)
	if kind == "relic":
		wanted.atlas_vault = arrival * (.094 + .014 * swell)
		if near or riding:
			wanted.atlas_fold = .049 * energy
	else:
		wanted.atlas_fold = (.103 + .021 * swell) * energy
		if kind == "knot":
			wanted.atlas_prism = .061 * energy
		else:
			wanted.atlas_filament = .079 * energy
	if riding:
		wanted.atlas_rail = .066

static func _hoist(wanted: Dictionary, motor: Vector3, at: Vector3) -> void:
	if not motor.is_finite():
		return
	var reach := 1. - smoothstep(2., 13., motor.distance_to(at + Vector3.UP * 1.5))
	if reach <= .01:
		return
	# The carriage traverses z = 0 at speed and dwells at +/- STOP
	# to lower its load. Read the pose instead of running a second clock.
	var roll := 1. - smoothstep(.18, Porter.STOP, absf(motor.z))
	wanted.atlas_motor = reach * (.046 + .058 * roll)
	if roll > .02:
		wanted.atlas_rail = reach * roll * .062

static func _transit(wanted: Dictionary, ride) -> void:
	if ride.duration <= 0.:
		return
	var u := clampf(float(ride.elapsed) / ride.duration, .0, 1.)
	var speed := smoothstep(.0, .28, u) * (1. - smoothstep(.68, 1., u))
	var load := speed * (1. - smoothstep(.16, .52, u))
	var brake := speed * smoothstep(.56, .85, u)
	wanted.atlas_motor = .047 + .073 * speed + .049 * load
	wanted.atlas_rail = .119 * speed
	wanted.atlas_filament = .076 * speed * speed + .063 * brake
