# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Tavi's orange practice shell. Layer zero: it sees the course but cannot
## move a pupil, block a camera, hold inventory or reach the recorder.
const Track = preload("traverse.gd")
const Motor = Track.Motor
const Parkour = preload("res://addons/avatar/avatar_parkour.gd")
const HeldItem = preload("res://addons/avatar/held_item.gd")
const Shell = preload("res://addons/avatar/items/pressure_suit.gd")
const Markers = preload("markers.gd")
const P = Track.P
var id := ""
var error := false
var _track := Track.new()
var _rope := Markers.new()
var _motor: Motor
var _dash := Parkour.new()
var _dummy: CharacterBody3D
var _shell: Shell
var _tool: HeldItem
var _state := ""
var _time := 0.
var _stride := 0.
var _lit := 0.


func clear() -> void:
	_rope.erase()
	if is_instance_valid(_dummy):
		_dummy.hide()
		_dummy.queue_free()
	_dummy = null
	_motor = null
	_shell = null
	_tool = null
	_track = Track.new()
	_dash.reset()
	id = ""
	_state = ""
	_time = 0.
	_stride = 0.
	_lit = 0.


func begin(isle, w, move: String, in_room: bool, tool: HeldItem = null) -> void:
	clear()
	error = false
	id = move
	_tool = tool
	_dummy = CharacterBody3D.new()
	_dummy.name = "TaviDemonstrator"
	_dummy.collision_layer = 0
	_dummy.collision_mask = w.collision_mask
	isle.origin.add_child(_dummy)
	_motor = Motor.new()
	_dummy.add_child(_motor)
	for prop in ["standing_height","crouch_height","radius","walk_speed","run_speed","sprint_speed",
			"acceleration","braking","gravity","jump_speed","jet_acceleration","jet_climb_speed"]:
		_motor.set(prop,w.motor.get(prop))
	_motor.bind(_dummy)
	_track.bind(isle,_motor)
	_shell = Shell.new()
	_shell.fit(0)
	# Each SDK shell creates its own material bank. Only recolour this
	# instance, including the pale vertex-painted panels, for a clear cue.
	for ink: StandardMaterial3D in _shell.materials.values():
		if ink.vertex_color_use_as_albedo or ink.albedo_color == Shell.PEARL:
			ink.albedo_color = Color("ff9b41")
		elif ink.albedo_color == _shell.accent:
			ink.albedo_color = Color("ff661d")
	_shell.scale = Vector3.ONE*(w.AVATAR_EYE_HEIGHT/.802)
	_dummy.add_child(_shell)
	var start: Vector3 = P.start
	match id:
		"equip","power","tool":
			start = Track.Plan.Site.at("academy") + Vector3(-1.,0.,1.5) if in_room else P.start+Vector3.RIGHT*1.35
			if id == "equip":
				_shell.pack.hide()
		"boots","invert":
			start = P.boots
		"glide","touchdown":
			start = P.catch_mat+Vector3.RIGHT*2.
		"return_pad":
			start = P.landing
	if id in ["jump","dash","grapple"] and start.distance_to(isle.origin.to_local(w.global_position)) < 1.:
		start.z -= .94
	_dummy.position = start+Vector3.UP*.055
	_dummy.global_basis = Basis.IDENTITY
	_dummy.reset_physics_interpolation()
	var face := -_track.flat.z
	if id in ["equip","power","tool"]:
		face = (w.global_position-_dummy.global_position).slide(Vector3.UP)
		if id != "tool":
			face = -face
	_shell.rotation.y = atan2(face.x,face.z)
	_state = "find_floor"


func focus() -> Vector3:
	return _track.feet() if _track.valid() else Vector3.INF


func _walk(dt: float, goal: Vector3, epsilon: float) -> bool:
	var to := (goal-_track.feet()).slide(Vector3.UP)
	_motor.step(dt,_track.shore.global_basis * to.normalized() if to.length() > epsilon else Vector3.ZERO)
	return to.length() <= epsilon


func advance(dt: float, reduced: bool) -> void:
	if id.is_empty():
		return
	if not _track.valid() or _time > 12.:
		error = true
		clear()
		return
	_time += dt
	var p := _track.feet()
	var forward := -_track.flat.z
	if _state == "find_floor":
		_motor.step(dt,Vector3.ZERO)
		if _dummy.is_on_floor():
			_state = "go"
	elif _state == "finish":
		clear()
		return
	elif id in ["equip","power","tool"]:
		_motor.step(dt,Vector3.ZERO)
		if _time >= .45 and _state == "go":
			_shell.pack.show()
			if id == "tool" and _tool:
				var model: Node3D = _tool.model.instantiate()
				_shell.hands[0].add_child(model)
				model.transform = _tool.grip
			_state = "show"
		if _time >= 3.:
			_state = "finish"
	elif id in ["jump","dash"]:
		var burst := id == "dash" and _state == "lift" and _dummy.velocity.y < 3.8
		var request := &"air_dash" if burst else &""
		if not _dash.step(_motor,dt,forward,false,false,false,true,request):
			_motor.step(dt,forward,false,false,_state == "go")
		if _state == "go":
			_state = "lift"
		elif _dummy.is_on_floor():
			_state = "finish"
	elif id == "grapple":
		if _state == "go":
			var eye := _track.socket()
			if not _track.cast(eye,eye.direction_to(_track.shore.to_global(P.anchor)),false):
				error = true
				clear()
				return
			_state = "pull"
		if _state == "pull" and _track.pull(dt,Vector3.ZERO):
			_rope.cable(_track.shore,_track.shore.to_local(_track.socket()),_track.hook)
			if _track.line_taken > 3.8:
				_state = "drop"
		else:
			_track.unhook()
			_rope.erase()
			_motor.step(dt,Vector3.ZERO)
			if _dummy.is_on_floor():
				_state = "finish"
	elif id in ["boots","invert"]:
		if _state == "go" and _track.engage():
			_state = "bend"
		if not _track.ride(dt,forward):
			error = true
			clear()
			return
		if _track.inverted() and _track.feet().x <= P.landing.x:
			_state = "finish"
	elif id in ["glide","touchdown"]:
		var offset: Vector3 = (P.landing-p).slide(Vector3.UP)
		var direction := _track.shore.global_basis*offset.normalized() if offset.length() > .36 else Vector3.ZERO
		if _state == "go" and p.y >= P.landing.y+.28:
			_state = "coast"
		_motor.step(dt,direction,false,false,false,true,false,&"jetpack" if _state == "go" else &"",true)
		if _state == "coast" and _dummy.is_on_floor():
			error = _track.pad() != "landing"
			_state = "finish"
	elif id == "return_pad":
		if _state == "go":
			if _walk(dt,P.ramp_foot,.32):
				_state = "back"
		elif _walk(dt,P.start,.46):
			_state = "finish"
	_pose(dt,reduced)


func _pose(dt: float, reduced: bool) -> void:
	var local := _dummy.global_basis.inverse() * _motor.ground_velocity
	if local.length_squared() > .012:
		_shell.rotation.y = lerp_angle(_shell.rotation.y,atan2(local.x,local.z),1.-exp(-dt*14.))
	_stride += dt*_motor.surface_speed*3.2
	_lit = move_toward(_lit,1. if _motor.gait == "jetpack" or _motor.gliding else 0.,dt*7.)
	_shell.pose(0. if reduced else _time,_lit,1. if _motor.gait == "jetpack" else 0.,
			1. if _track.hooked or id == "tool" else 0.)
	if _dummy.is_on_floor():
		var swing := sin(_stride)*minf(.52,_motor.surface_speed*.18)
		_shell.legs[0].rotation.x = swing
		_shell.legs[1].rotation.x = -swing
