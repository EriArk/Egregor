# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One shift worker. Resolve both tools at the actual SDK palms after IK.
const Worker := preload("../frontier_art/worker.gd")
const SOCKET := Vector3(.0,.043,.054)
const JAW := Vector3(.0,.207,.0)
const STANCE := Vector3(-.03,.0,.52)
var person := Worker.new()
var spanner: MeshInstance3D
var fitting: MeshInstance3D
var _right: int
var _left: int
var _attend := .0
var _pace := 1.
var _elapsed := .0
var _greeting := .0
var _visiting := false
var _face := Vector2.ZERO
var raised := .0


func mount(parent: Node3D, key: String, uniform: Color, wrench: MeshInstance3D, nut: MeshInstance3D) -> void:
	parent.add_child(person)
	person.position = STANCE
	person.outfit(key + "/copper/fitter", "fitter", uniform)
	_pace = .91 + .22 * fposmod(person.clock, 1.)
	_right = person.rig.find_bone("Wrist.R")
	_left = person.rig.find_bone("Wrist.L")
	spanner = wrench
	fitting = nut
	for item: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Keep the stitched hem at desk distance and the fingers detailed
		# at every working angle. Boots can use the lower index set sooner.
		if item.name=="smock":
			item.lod_bias = .27
		elif item.name.begins_with("shoe_"):
			item.lod_bias = .126
		else:
			item.lod_bias = .39


func palm(left: bool) -> Vector3:
	var joint := person.rig.get_bone_global_pose(_left if left else _right)
	return (person.transform * person.rig.transform) * (joint * Worker.PALM)


func pose(dt: float, time: float, eye: Vector3, working: bool) -> void:
	_elapsed += dt
	var q := eye - STANCE - Vector3.UP * .919
	var far := q.length_squared()
	if dt > .0 and _elapsed < (.146 if far > 90. else (.073 if far > 24. else .032)):
		return
	var step := _elapsed
	_elapsed = .0
	var t := time * _pace + person.clock
	var interest := (1. - smoothstep(2.6,5.8,sqrt(far))) * smoothstep(.01,1.28,q.z)
	var amount := 1. if step == .0 else 1. - exp(-6.43 * step)
	_attend = lerpf(_attend, interest, amount)
	# A single salute for each approach. Hysteresis keeps the spanner
	# on the coupling when the pilot lingers at the edge of the bench.
	if _visiting:
		_visiting = far < 25. and q.z > .0
	elif far < 19.4 and q.z > .4:
		_visiting = true
		_greeting = .0
	_greeting += step
	var hello := smoothstep(.01,.37,_greeting) * (1. - smoothstep(1.11,1.78,_greeting))
	raised = lerpf(raised, hello if _visiting else .0, amount)
	var returning := smoothstep(1.47,2.21,_greeting) * smoothstep(.14,.99,-cos(t*1.27))
	var glance := _attend * (1. - .67 * returning)
	var gaze := Vector2(.475+.043*sin(t*2.73),.036*cos(t))
	gaze = gaze.lerp(Vector2(-clampf(atan2(q.y,maxf(.27,q.z)),-.24,.38),
			clampf(atan2(q.x,maxf(.04,q.z)),-.86,.86)), glance)
	_face = _face.lerp(gaze, amount)
	var lean := .118 - .102*glance + .034*raised
	person.look_at_work(time, _face.x + .053*sin(t*3.73)*raised, _face.y, lean)
	person.head.emote(time+person.clock,.0,.402 + .213*_attend + (.097 if working else .0))
	var service := sin(4.18*t) * (.64 if working else 1.)
	var coupling := STANCE + Vector3(.111,.57+.012*service,.178)
	coupling += raised * Vector3(.084,.061,.018)
	person.hold_at(true, coupling, -1.31,-.12)
	fitting.position = palm(true)
	# Withdraw along the socket, swing outside the cheek and only then
	# turn the open jaws up. Reverse the same arc to engage the coupling.
	var start := -1.521+.273*service
	var withdraw := smoothstep(.0,.67,raised)
	var lift := smoothstep(.32,1.,raised)
	var grip := fitting.position + SOCKET - Basis(Vector3.BACK,start) * JAW
	var tool := grip.lerp(STANCE + Vector3(-.314,.572,.203),withdraw)
	tool.y = lerpf(tool.y,STANCE.y+.706,lift)
	tool.z += .048*sin(PI*withdraw)
	var angle := lerpf(start,.357+.128*sin(6.02*t),smoothstep(.42,.94,raised))
	var turn := Basis(Vector3.RIGHT,.363*sin(PI*lift)+.131*lift)*Basis(Vector3.BACK,angle)
	person.hold_at(false,tool,-1.36-.354*raised,.17)
	spanner.transform = Transform3D(turn,palm(false))
