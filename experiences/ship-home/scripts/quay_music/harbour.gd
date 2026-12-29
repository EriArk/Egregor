# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local metres in the berth-33 shore frame. Only the island root maps
## these to flight space. Never derive left/right from the camera yaw.
const Players = preload("players.gd")
const Site = preload("../nearshore/site.gd")
const GATE := Site.LANDING + Vector3(0, 2.43, -3.17)
const LIFT := Vector3(-44.04, 0., 46.46)
const PRESS := Vector3(-52.929, 0., 41.873)
const WATER := Site.Channel.PIER + Vector3(2.6, -.15, 2.8)
const WARM := {
	"portal": ["post", "matter", "mat", "gate"],
	"academy": ["recess", "field"],
	"lab": ["scan", "glass"],
	"clinic": ["scan", "stabilize"],
	"capsules": ["cradle", "lid", "capsule", "unseal"],
	"ring": ["guard", "block", "parry", "evade", "hit_cloth"],
	"range": ["hit_wood", "hit_metal", "hit_field", "stopper", "cool"],
	"smith": ["sword", "carbine", "sheath", "leather", "rack"]
}
var gate := GATE
var lift := LIFT
var press := PRESS
var _elapsed := 0.
var _yard := -1.
var _next_wash := 1.67
var _next_warm := 0.
var _wave := 0


func locate(court: Dictionary, slip: Dictionary) -> void:
	# Accept the actual mounted points without retaining the scene graph.
	var center: Variant = court.get("center")
	var hoist: Variant = slip.get("hoist")
	var ram: Variant = slip.get("press")
	gate = center if center is Vector3 and center.is_finite() else GATE
	lift = hoist if hoist is Vector3 and hoist.is_finite() else LIFT
	press = ram if ram is Vector3 and ram.is_finite() else PRESS


func reset() -> void:
	_elapsed = 0.
	_yard = -1.
	_next_wash = 1.67
	_next_warm = 0.
	_wave = 0


static func crossed(before: float, now: float, beat: float, period: float) -> bool:
	# Loading, remount and seek never create a burst of past strokes.
	return before >= 0. and now > before and now - before <= .35 and (
			floori((now - beat) / period) > floori((before - beat) / period))


func _warm(players: Players, eye: Vector3, fx: bool, air: bool, working: bool) -> void:
	if _elapsed < _next_warm:
		return
	_next_warm = _elapsed + .32
	if fx:
		for place: String in WARM:
			if eye.distance_squared_to(Site.at(place)) < 17. * 17.:
				for key: String in WARM[place]:
					players.bank.request(key)
	if air:
		if eye.distance_squared_to(lift) < 40. * 40.:
			players.bank.request("links")
			if working:
				players.bank.request("press")
		if eye.distance_squared_to(WATER) < 43. * 43.:
			players.bank.request("wash")


func tick(players: Players, shore: Node3D, eye: Vector3, dt: float, fx: bool,
		air: bool, working: bool, yard_seconds: float) -> void:
	_elapsed += dt
	var prev := _yard
	_yard = yard_seconds if is_finite(yard_seconds) and yard_seconds >= 0. else _elapsed
	var local := shore.to_local(eye)
	if not local.is_finite():
		return
	_warm(players, local, fx, air, working)
	if not air:
		return
	if local.distance_squared_to(gate) < 18. * 18.:
		players.bed("membrane", shore.to_global(gate), 18., .064, 1.)
	if local.distance_squared_to(lift) < 40. * 40.:
		# The free sling follows Loft.pose even when the press is idle.
		var u := fposmod(_yard, 11.) / 11.
		var rise := smoothstep(.06, .42, u) * (1. - smoothstep(.61, .96, u))
		var speed := sin(PI * rise)
		var pulley := shore.to_global(lift + Vector3.UP * (2.111 + 2.17 * rise))
		players.bed("hoist", pulley, 34., .039 + .073 * speed, .89 + .15 * speed)
		if crossed(prev, _yard, 1.44, 11.) or crossed(prev, _yard, 9.34, 11.):
			players.submit("links", "detail", pulley, 31., .132, .92 + .12 * rise)
		if working and crossed(prev, _yard, 1.48, 3.7):
			players.submit("press", "detail", shore.to_global(press + Vector3.UP * 1.19),
					36., .162, .98)
	if local.distance_squared_to(WATER) < 39. * 39.:
		var sea := shore.to_global(WATER)
		var tide := sin(.61 * _elapsed) + .41 * sin(1.034 * _elapsed)
		players.bed("current", sea, 38., .121 + .018 * tide, .96 + .028 * tide)
		if _elapsed >= _next_wash:
			var side := sin(2.39 * _wave)
			_wave = (_wave + 1) % 37
			_next_wash = _elapsed + 4.21 + 1.37 * side
			var foam := shore.to_global(WATER + Vector3(2.4 * side, .1, 1.3))
			players.submit("wash", "detail", foam, 25., .083, .96 - .08 * side)
