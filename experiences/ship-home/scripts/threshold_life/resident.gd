# SPDX-License-Identifier: GPL-3.0-or-later
extends "people/actor.gd"
## One named player rig from the portal to class. The timetable supplies
## metres and seconds. No input, camera, physics body or account is cloned.
const Art = preload("people/company_art.gd")
const IK = preload("res://addons/avatar/limb_ik.gd")
const Duties = preload("people/duties.gd")
const Gesture = preload("people/gesture.gd")
const SEAT_ALLOWANCE := .064
var visual: Art.Presenter
var look: Dictionary
var _ik := IK.new()
var _duties := Duties.new()
var _gesture: Gesture
var _waiting_help := false
var _stride := 0.
var _express := ""
var _blink := 0.
var _kit: MeshInstance3D
var _shadow: MeshInstance3D
var _time := 0.
var _prior := ""
var _next_word := 0.
var _open := false
var _reduced := false
var _nod := 0.
var _speaking := 0.
var _face_elapsed := 0.

func setup(person: Dictionary, art: Art) -> void:
	look = Art.Cast.look(person.id)
	identify(person,HEIGHT * float(look.size))
	cadence = look.tempo
	visual = art.present(self,look)
	rig = visual.get_node("Skeleton3D") as Skeleton3D
	player = visual.animation_player
	_ik.bind(rig)
	_duties.bind(_ik,role)
	if person.id in ["portal","reception"] and identity == "academy_day/" + person.id:
		_gesture = Gesture.new(_ik)
		visibility_changed.connect(_gesture_visibility)
	_stride = art.clips.walk_speed * visual.scale.y
	_shadow = rig.get_node("Trainer_Body") as MeshInstance3D
	_kit = rig.get_node("DutyKit") as MeshInstance3D
	_blink = 1.3 + fposmod(phase,3.8)
	_express = look.expression

# A cue belongs to this local speaker. There is no retargeting onto the
# player, a visiting actor or a borrowed cutscene model.
func point_out(world_point: Vector3, offer_hand := false) -> void:
	if not _gesture or not is_instance_valid(visual) or not is_instance_valid(rig) or _ik.rig != rig \
			or rig.get_parent() != visual or visual.get_parent() != self:
		return
	if not world_point.is_finite() or not is_visible_in_tree() or is_queued_for_deletion():
		_release_gesture()
		return
	_waiting_help = false
	_gesture.request(world_point,offer_hand)

func _gesture_visibility() -> void:
	if not is_visible_in_tree():
		_release_gesture()

func _release_gesture() -> void:
	if not _gesture or not _gesture.active():
		return
	_waiting_help = activity == "help"
	_gesture.clear()
	# A closing portrait can be followed immediately by a pause. Remove
	# the overlay even if the next company pose won't run this frame.
	if is_inside_tree() and is_instance_valid(player) and player.active and not _clip.is_empty():
		player.seek(player.current_animation_position,true)

func holding_chat(active: bool) -> void:
	# The first syllable may arrive before the next stage call. Set the
	# resting expression once, without cancelling a live mouth override.
	if active and not listening and _gesture and not _open and _express != "neutral":
		_express = "neutral"
		visual.set_expression(_express,1.,.12)
		visual.set_process(false)
	super.holding_chat(active)
	if not active:
		_release_gesture()

# Optional Talk.options.height for the existing non-Citizen portrait path.
func portrait_height() -> float:
	return visual.eye_height * visual.scale.y

func syllable(strength: float, seconds: float) -> void:
	if _speech <= .0 and not _reduced:
		_nod = .31
	super.syllable(strength,seconds)
	_speaking = _speech+.26
	# A long vowel and a short consonant need different mouth apertures.
	var wide := not (_gesture and listening) and _strength > .77 and _next_word > .5
	_next_word = fposmod(_next_word+.381,1.)
	_open = visual.set_mouth("laugh" if wide else "open",
			(.27+.68*_strength) * (.84 if wide else 1.),.0)
	visual.set_process(false)

func rest(seconds := 0.) -> void:
	super.rest(seconds)
	if _open:
		visual.clear_mouth_override(0.)
		visual.set_process(false)
		_open = false
	_nod = 0.

func park() -> void:
	super.park()
	visual.set_attention(Vector2.ZERO)
	visual.set_process(false)
	_duties.release()
	_face_elapsed = 0.
	_speaking = 0.

func _pose(path: Walk, target: Vector3, dt: float, fresh: bool, reduced: bool) -> void:
	_reduced = reduced
	if fresh or activity != _prior:
		_time = 0.
		_prior = activity
		_waiting_help = false
	_time += dt
	_nod = maxf(0.,_nod-dt)
	_speaking = maxf(0.,_speaking-dt) if listening else 0.
	_kit.visible = _detail > 0
	_shadow.lod_bias = 2.5 if _detail == 2 else .72
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _detail == 2 \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.position = Vector3.ZERO
	if _gesture and _gesture.active():
		if _detail != 2 or activity not in ["help","duty","greet","salute"] \
				or (not listening and _observer.is_finite() and position.distance_squared_to(_observer) > 3.8*3.8):
			_gesture.clear()
		else:
			_gesture.advance(dt,reduced,listening)
	var pose := _select(path,reduced)
	_play(pose,path,dt,fresh)
	if activity == "meal":
		_sit(path)
	if _detail == 2:
		# Waiting on the mat keeps the crouch. Let the automatic help
		# reach settle too, until another answer or a change of duty.
		_duties.apply(path,"rest" if _waiting_help else activity,_beat,dt,listening,fresh,reduced)
		if _gesture and _gesture.active():
			_gesture.apply(activity == "help",reduced)
		_watch(path,target,reduced)
	else:
		_duties.release()
	_face_step(dt)

func _select(path: Walk, reduced: bool) -> StringName:
	if activity == "meal":
		if path.age < Walk.RISE:
			return &"Sitting_Enter"
		return &"Sitting_Exit" if path.left < Walk.RISE else &"Sitting_Idle"
	if activity == "help" or (activity == "steady" and path.age < 1.4):
		return &"Crouch_Idle"
	if _gesture and _gesture.active():
		return &"Idle"
	if listening:
		return &"Idle_Talking" if not reduced and _speaking > 0. else &"Idle"
	if activity == "walk":
		return &"Walk"
	if activity == "fall":
		return &"Crouch_Idle" if reduced else &"Jump"
	if not reduced:
		match activity:
			"greet","salute","thank":
				if _time < (3. if activity == "thank" else 1.66):
					return &"Wave"
			"welcome","handover","signal","arrive":
				if fposmod(_beat,9.6) < 3.04:
					return &"Wave"
			"inspect","check","measure","fit","file","pack","unpack":
				if fposmod(_beat,6.1) < 1.46:
					return &"PickUp_Table"
			"report","study","sketch","read":
				if fposmod(_beat,7.6) < 2.:
					return &"Interact"
	return &"Idle"

func _play(pose: StringName, path: Walk, dt: float, fresh: bool) -> void:
	var clip := player.get_animation(pose)
	var t := fposmod(_beat,clip.length)
	match pose:
		&"Walk":
			# Distance along the same eased polyline drives the ankle sweep.
			# Pause, time skip and a lower update rate cannot drift the feet.
			t = fposmod(path.travel/_stride + fposmod(phase,.5)*clip.length,clip.length)
		&"Sitting_Enter":
			t = clip.length * clampf(path.age/Walk.RISE,0.,1.)
		&"Sitting_Exit":
			t = clip.length * (1.-clampf(path.left/Walk.RISE,0.,1.))
		&"Wave":
			if activity in ["greet","salute","thank"]:
				t = _time * (1. if activity == "thank" else 1.83)
			else:
				t = fposmod(_beat,9.6)
		&"PickUp_Table":
			t = clip.length * fposmod(_beat,6.1)/1.46
		&"Interact":
			t = fposmod(_beat,7.6)
		&"Jump":
			t = clip.length * clampf(.21+.61*path.age/Walk.FALL,0.,1.)
	if pose != _clip or fresh:
		_clip = pose
		player.play(pose,0. if fresh else .16)
	player.advance(minf(dt,.26))
	player.seek(clampf(t,0.,clip.length),true)

func _sit(path: Walk) -> void:
	# Pin the real animated pelvis over the cushion. Preserve the clear aisle
	# at both ends, and step over the backless bench one boot at a time.
	var hip := _ik.point(_ik.bones.pelvis)
	var seat := Vector3(0.,Walk.CUSHION+SEAT_ALLOWANCE*visual.scale.y,.05 if path.backrest else -.028)
	visual.position = (seat - hip*visual.scale.y)*path.seat
	if path.backrest or _detail < 2 or path.seat <= 0. or path.seat >= 1.:
		return
	var scale_y := visual.scale.y
	for side: String in ["L","R"]:
		var sign_x := 1. if side == "L" else -1.
		var progress := smoothstep(.02,.89,path.seat+sign_x*.094)
		var lift := sin(progress*PI)
		var ankle := Vector3(.088*sign_x*scale_y,.071*scale_y+.466*lift,
				.90*progress - Walk.AISLE*path.seat)
		var pole := global_basis*Vector3(.43*sign_x,0.,1.)
		var shin: int = _ik.bones["shin."+side]
		var foot: int = _ik.bones["foot."+side]
		var boot := rig.get_bone_global_pose(foot).basis
		_ik.reach(_ik.bones["thigh."+side],shin,foot,to_global(ankle),pole)
		# The shin has just turned to clear the seat. Keep the boot angle
		# from the actual walk-in clip, including the roll onto the sole.
		var local := rig.get_bone_global_pose(shin).basis.inverse()*boot
		rig.set_bone_pose_rotation(foot,local.get_rotation_quaternion().normalized())

func _watch(path: Walk, target: Vector3, reduced: bool) -> void:
	var pitch := 0.
	var turn := 0.
	var glance := 0.
	if listening or activity == "help" or activity == "duty" or activity == "greet":
		var destination := target + Vector3.UP*(.62 if activity == "help" else Art.EYE_HEIGHT)
		var local := rig.to_local(get_parent_node_3d().to_global(destination))
		var ray := local - _ik.point(_ik.bones.head) - Vector3.UP*.083
		pitch = clampf(-atan2(ray.y,maxf(.12,Vector2(ray.x,ray.z).length())),-.23,.32)
		turn = clampf(atan2(ray.x,ray.z),-.51,.51) if ray.z > 0. else 0.
		if not listening and not reduced and activity == "duty":
			turn += .09*sin(_beat*.7)
	elif activity == "meal":
		var bite := smoothstep(.1,.92,sin(_beat*1.24))
		pitch = .26 - .22*bite
		if neighbour.is_finite() and not reduced:
			var side := signf((neighbour-path.p).dot(basis.x))
			turn = side*.63*smoothstep(-.1,.68,sin(_beat*.68))*(1.-bite)
	elif activity == "walk" and not reduced and _observer.is_finite():
		var toward := basis.inverse()*(_observer-position)
		if toward.z > 0. and toward.length_squared() < 12.25:
			glance = clampf(atan2(toward.x,toward.z),-.63,.63)
			turn = glance * (1.-smoothstep(2.,3.5,toward.length()))
	elif activity in ["stir","bake","measure","pack","unpack","fit","inspect","sketch","read","study"]:
		pitch = .26
	if _gesture and _gesture.active():
		turn += _gesture.glance.x
		pitch += _gesture.glance.y
	if not reduced:
		pitch += .13*sin(PI*_ack/.56) + .047*sin(PI*_nod/.31) + .014*sin(_beat*1.8)
	# The rest basis of this head is not the world basis. Express the desired
	# +Z look in parent coordinates after the chest, gait and reach have run.
	var head: int = _ik.bones.head
	var neck := rig.get_bone_global_pose(rig.get_bone_parent(head)).basis
	var tilt := .0 if reduced else .027*sin(_beat*.96)
	var wanted := Basis.from_euler(Vector3(pitch,turn,tilt))*rig.get_bone_global_rest(head).basis
	var relative := (neck.inverse()*wanted).get_rotation_quaternion().normalized()
	var weight := 1. if listening or activity == "help" else .82
	rig.set_bone_pose_rotation(head,rig.get_bone_pose_rotation(head).slerp(relative,weight))
	var eyes := Vector2(turn*.66+glance*.23,-pitch*1.25)
	if listening and not reduced:
		eyes.x += sin(_beat*1.17)*.043
	visual.set_attention(eyes.snapped(Vector2(.04,.04)))

func _face_step(dt: float) -> void:
	if _open and _speech <= 0.:
		rest()
	var expression: String = look.expression
	if _gesture and listening:
		expression = "neutral"
	elif _clip == &"Wave":
		expression = "delighted"
	elif activity == "help":
		expression = "worried"
	elif listening and expression in ["tired","worried","focused","skeptical","curious","relieved"]:
		expression = "happy"
	if _express != expression and not _open:
		_express = expression
		visual.set_expression(expression,.54,.14 if _detail == 2 else 0.)
	if _detail == 2:
		_blink -= dt
		if _blink <= 0.:
			_blink = 2.76 + fposmod(phase + _beat*.17,2.23)
			visual.blink()
	else:
		visual.set_attention(Vector2.ZERO)
	_face_elapsed += dt
	# A glance redraws the skinned iris in Compatibility. Keep voice events
	# immediate and blinks smooth even when eye tracking runs at 20 Hz.
	if _detail == 2 and not visual._cpu_faces.is_empty() and _face_elapsed < .05 \
			and visual._blink_time <= 0. and not listening:
		visual.set_process(false)
		return
	# Exactly one face clock, also on the compatibility renderer. Finish
	# a blink on demotion so a distant person is never frozen eyes shut.
	if visual.is_processing() or _detail == 2 or visual._blink_time > 0.:
		visual._process(maxf(_face_elapsed,.22) if _detail < 2 else _face_elapsed)
	_face_elapsed = 0.
	visual.set_process(false)
