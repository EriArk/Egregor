# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Retarget on one real player skeleton using the same compact walk and
## joint balance as Walker. After this pass the donor and its player go
## away. Actors have independent clocks over a single animation library.
const Motion = preload("res://addons/avatar/avatar_locomotion.gd")
const Presenter = preload("res://addons/avatar/avatar_presenter.gd")
const SAMPLES := {"Idle":12, "Walk":30, "Idle_Talking":18, "Crouch_Idle":12,
		"Sitting_Enter":24, "Sitting_Idle":12, "Sitting_Exit":24, "Jump":16,
		"Interact":18, "PickUp_Table":24}
const REPEAT := ["Idle","Walk","Idle_Talking","Crouch_Idle","Sitting_Idle","Jump"]
const TARGET := "Skeleton3D:"
var library := AnimationLibrary.new()
var walk_speed := 0.
var sole := 0.

func build(host: Node3D, model: Node3D) -> bool:
	var temp := Presenter.new()
	var motion := Motion.new()
	motion.compact_stride = true
	motion.balance_joints = true
	temp.hide()
	host.add_child(temp)
	temp.add_child(model)
	temp.add_child(motion)
	temp.animation_player = model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	var ok := temp.animation_player != null and motion.bind(temp)
	if ok:
		sole = motion.sole_height
		ok = _wave(temp.animation_player,motion.target)
	if ok:
		for key: String in SAMPLES:
			if not motion.player.has_animation(key):
				push_error("Missing SDK movement " + key)
				ok = false
				break
			_sample(motion,key,SAMPLES[key])
	# No donor, second visible mannequin, callbacks or clip writer survive.
	temp.remove_child(model)
	temp.free()
	return ok and walk_speed > 0.

static func _track(clip: Animation, kind: Animation.TrackType, bone: String) -> int:
	var i := clip.add_track(kind)
	clip.track_set_path(i,NodePath(TARGET + bone))
	return i

func _wave(native: AnimationPlayer, rig: Skeleton3D) -> bool:
	if not native.has_animation(&"Wave"):
		return false
	var clip := native.get_animation(&"Wave").duplicate() as Animation
	clip.loop_mode = Animation.LOOP_NONE
	var included := {}
	for i in range(clip.get_track_count()-1,-1,-1):
		var path := clip.track_get_path(i)
		if clip.track_get_type(i) != Animation.TYPE_ROTATION_3D:
			clip.remove_track(i)
			continue
		if path.get_subname_count() != 1:
			return false
		var bone := str(path.get_subname(0))
		if rig.find_bone(bone) < 0:
			return false
		included[bone] = true
		clip.track_set_path(i,NodePath(TARGET+bone))
	# A constant channel can be removed on import. Always reset those joints
	# before adding an arm gesture, including every finger and shoulder cap.
	for i in rig.get_bone_count():
		var bone := str(rig.get_bone_name(i))
		if not included.has(bone):
			var t := _track(clip,Animation.TYPE_ROTATION_3D,bone)
			clip.rotation_track_insert_key(t,0.,rig.get_bone_rest(i).basis.get_rotation_quaternion())
	var hips := _track(clip,Animation.TYPE_POSITION_3D,"pelvis")
	clip.position_track_insert_key(hips,0.,rig.get_bone_rest(rig.find_bone("pelvis")).origin)
	return included.has("upper_arm.R") and library.add_animation(&"Wave",clip) == OK

func _sample(motion: Motion, key: String, hz: int) -> void:
	var rig := motion.target
	var player := motion.player
	motion.pose_at_rest(key)
	if key == "Walk":
		# Let the SDK settle its stride, including the 1.14 compact swing.
		# The resulting speed is in rig metres per second of playback.
		motion.advance(.12,1.,true,false,true,"walk")
		walk_speed = 1. / (player.speed_scale*rig.global_basis.get_scale().y)
		player.speed_scale = 1.
	var clip := Animation.new()
	clip.length = player.get_animation(key).length
	if key in REPEAT:
		clip.loop_mode = Animation.LOOP_LINEAR
	var count := ceili(clip.length * hz)
	var pelvis := rig.find_bone("pelvis")
	for i in rig.get_bone_count():
		_track(clip,Animation.TYPE_ROTATION_3D,rig.get_bone_name(i))
	var hip := _track(clip,Animation.TYPE_POSITION_3D,"pelvis")
	for sample in count + 1:
		var t := clip.length * sample / count
		player.seek(0. if sample == count and key in REPEAT else t,true)
		motion.apply_pose(0.)
		for i in rig.get_bone_count():
			clip.rotation_track_insert_key(i,t,rig.get_bone_pose_rotation(i).normalized())
		clip.position_track_insert_key(hip,t,rig.get_bone_pose_position(pelvis))
	library.add_animation(key,clip)
