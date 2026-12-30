# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Evidence for *ordinary* Walker ticks, bracketed by before/after. No input
## history survives a discontinuity, a free transfer or a change of owner.
const Track = preload("traverse.gd")
const Plan = Track.Plan
var problem := ""
var flying := false
var _dt := 0.
var _last := Vector3.INF
var _from := Vector3.INF
var _place := ""
var _planted := false
var _jump := false
var _rise := 0.
var _lifting := false
var _dash := Vector3.ZERO
var _burst := 0.
var _jet := 0.
var _drift := 0.
var _departed := false
var _crossed := false
var _settling := false
var _returning := false
var _homeward := 0.


func _air_reset() -> void:
	flying = false
	_departed = false
	_crossed = false
	_jet = 0.
	_drift = 0.
	_lifting = false
	_dash = Vector3.ZERO
	_burst = 0.


func reset() -> void:
	_air_reset()
	_last = Vector3.INF
	_from = Vector3.INF
	_place = ""
	_settling = false
	_returning = false
	_homeward = 0.
	problem = ""


func on_return() -> bool:
	return _returning


func approaching() -> bool:
	return flying or _settling


func launched_over_ring() -> bool:
	return _departed and not _crossed


func begin(track: Track, dt: float, place: String, jump: bool) -> void:
	var p := track.feet()
	if _place != place or _last.distance_to(p) > .045:
		reset()
	_place = place
	_dt = dt
	_from = p
	_planted = track.body.is_on_floor()
	_jump = _planted and (jump or track.motor.jump_buffer > 0.) and track.floor_hit()
	problem = ""


func finish(track: Track, w, place: String, returning: bool, flight_open: bool) -> Array[String]:
	var events: Array[String] = []
	var p := track.feet()
	var shift := p - _from
	var measured: Vector3 = track.shore.global_basis.inverse() * w.get_position_delta()
	if not _from.is_finite() or place != "court" or _place != place or _dt <= 0. \
			or shift.distance_to(measured) > .035 or shift.length() > _dt*26.+.05:
		reset()
		return events
	_last = p
	_from = Vector3.INF
	var m := track.motor
	var ground: bool = w.is_on_floor()
	if not flight_open:
		# A normal take-off has no started_mobility. Require the impulse,
		# separation and lift. Stepping off a ledge never qualifies.
		if _jump and not ground and w.velocity.y > m.jump_speed*.72 \
				and m.started_mobility in [&"",&"bullet_jump"] and w.parkour.mode == "" \
				and m.gait != "jetpack":
			_lifting = true
			_rise = 0.
		if _lifting:
			if ground or m.gait == "jetpack" or m.started_mobility == &"air_step":
				_lifting = false
			elif shift.y > 0.:
				_rise += shift.y
				if _rise >= .16:
					events.append("jump")
					_lifting = false
		if m.started_mobility == &"air_dash" and not _planted and w.parkour.dash_used:
			_dash = w.parkour.facing
			_burst = 0.
		if not _dash.is_zero_approx():
			if m.gait == "air_dash":
				_burst += maxf(0.,(track.shore.global_basis*shift).dot(_dash))
				if _burst >= .68:
					events.append("dash")
					_dash = Vector3.ZERO
			if not _dash.is_zero_approx() and (m.gait != "air_dash" or w.parkour.mode == ""):
				problem = "dash"
				_dash = Vector3.ZERO
		# An early flight cannot steer the coach or prime the next landing.
		return events
	var planar := Vector2(shift.x,shift.z).length()
	if not ground:
		_settling = false
		# Count thrust actually moving the capsule, then lateral travel.
		# Holding aim alone, falling, and firing into a ceiling give no lift.
		if m.gait == "jetpack" and not w.is_on_ceiling() and shift.y > .001:
			_jet += shift.y
			_departed = true
		# A short burst can carry the pilot across after the button is
		# released. Count ordinary airborne travel, never a wall move or dash.
		if _departed and (m.gait in ["jetpack","idle","walk","run","sprint"] or m.gliding):
			# A burst entirely over the pad after walking up the ramp
			# does not cross to it. Either side and any take-off are fine.
			var offset: Vector3 = p-Plan.POINTS.landing
			if maxf(absf(offset.x),absf(offset.z)) > Plan.LAND_HALF:
				_crossed = true
			_drift += planar
			if not flying and _crossed and _jet >= .22 and _drift >= .62:
				flying = true
				events.append("glide")
	elif not _planted:
		# A soft arrival is valid. The motor reports the air-to-floor
		# transition even at very low speed. Confirm support again below.
		var settled: bool = m.landed and shift.y <= .002 \
				and m.gait not in ["vault","hang","mantle","wall_run"] and not w.diving
		_settling = flying and _crossed and settled and track.pad() == "landing"
		if launched_over_ring():
			problem = "takeoff"
		elif _departed and not _settling:
			problem = "landing" if flying else "glide"
		_air_reset()
	elif _settling:
		_settling = false
		if track.pad() == "landing" and not w.diving and m.gait != "jetpack":
			events.append("touchdown")
			_returning = true
			_homeward = 0.
		else:
			problem = "landing"
	if returning and _returning:
		# Only the continuous trip from an actual landing can earn the
		# optional return. A saved receipt or a rescue at start cannot.
		_homeward += planar
		if _homeward >= .45 and ground and track.pad() == "start":
			events.append("return_pad")
			_returning = false
	return events
