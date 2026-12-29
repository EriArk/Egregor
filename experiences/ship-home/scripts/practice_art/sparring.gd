# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One soft cuff and one local observer. No contacts with NPCs. The caller
## may send a single response from Action.defend before the next physics tick.
const Ring = preload("ring.gd")
const WIND := .72
const STROKE := .36
const END := WIND+STROKE
const PERIOD := 2.28
const DRAW := 1.36
const CUFF_Y := .804
const CONTACT := .173+.25
var arm: MeshInstance3D
var _enabled := false
var _clock := 0.
var _side := 1.
var _hit := false
var _answer := false
var _reaction := ""
var _angle := 0.
var _when := 0.


func enable(state: bool) -> void:
	if state == _enabled:
		return
	_enabled = state
	_reset()


func _reset() -> void:
	_clock = 0.
	_side = 1.
	_hit = false
	_answer = false
	_reaction = ""
	arm.rotation.y = Ring.REST


func reply(result: Dictionary) -> bool:
	if not _answer:
		return false
	_answer = false
	if not result.get("ok",false) or result.get("reaction","") not in ["parry","block","evade"]:
		return false
	_reaction = result.reaction
	return true


func _pose(t: float) -> float:
	# Parry reverses travel immediately. A held guard arrests the cuff,
	# then the drive unwinds. On an evade the paddle travels through.
	if _reaction == "parry" or _reaction == "block":
		var parried := _reaction == "parry"
		var dt := t-_when
		var stop := _angle+_side*(.36 if parried else .07)
		var brake := .11 if parried else .21
		if dt < brake:
			return lerpf(_angle,stop,smoothstep(0.,brake,dt))
		return lerpf(stop,_side*Ring.REST,smoothstep(brake,brake+.53,dt))
	if t < WIND:
		return _side*lerpf(Ring.REST,DRAW,smoothstep(.13,WIND,t))
	if t <= END:
		return _side*lerpf(DRAW,-DRAW,smoothstep(WIND,END,t))
	return -_side*lerpf(DRAW,Ring.REST,smoothstep(END,END+.41,t))


func tick(dt: float, feet: Vector3) -> Dictionary:
	_answer = false
	if not _enabled:
		return {}
	if absf(feet.z-28.) > 3.54 or feet.x < 23.15 or feet.x > 29.9 or absf(feet.y-3.) > 1.34:
		enable(false)
		return {}
	var offset := feet-Ring.PIVOT
	if dt > .32 or (_clock == 0. and (offset.x > -.48 or offset.x < -2.98 or absf(offset.z) > 1.96)):
		# Starting outside the reach lines or resuming after a long pause
		# requires a new visible wind-up, never an instant strike.
		_reset()
		return {}
	var old := _clock
	_clock += dt
	if _clock >= PERIOD:
		if _reaction != "parry" and _reaction != "block": _side = -_side
		_hit = false
		_reaction = ""
		_clock = 0.
	arm.rotation.y = _pose(_clock)
	if _hit or old > END or _clock < WIND:
		return {}
	var high := Ring.PIVOT.y-CUFF_Y-feet.y
	if high < -.173 or high > 1.473:
		return {}
	# Intersect the angular sector crossed this step, not only the final pose.
	var a := _pose(maxf(WIND,old))
	var b := _pose(minf(END,_clock))
	var theta := clampf(atan2(offset.z,-offset.x),minf(a,b),maxf(a,b))
	var radial := Vector3.LEFT.rotated(Vector3.UP,theta)
	var along := clampf(offset.dot(radial),Ring.INNER,Ring.OUTER)
	offset.y = 0.
	if offset.distance_squared_to(radial*along) > CONTACT*CONTACT:
		return {}
	_hit = true
	_answer = true
	_when = _clock
	_angle = theta
	arm.rotation.y = theta
	return {"origin":Ring.PIVOT-Vector3.UP*CUFF_Y,"power":12.,
			"position":Ring.PIVOT-Vector3.UP*CUFF_Y+radial*along}
