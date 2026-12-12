# SPDX-License-Identifier: GPL-3.0-or-later
class_name TrainerAvatarLocomotion
extends Node
## Retarget CC0 locomotion onto the existing SDK skeleton, never its identity.
## Match arm/hand reference silhouettes before transferring world-space motion.
## Keep the SDK bind pose, skin weights, body shape and joint lengths unchanged.
const PACK = preload("animations/UAL1_Standard.glb")
const MOBILITY = preload("animations/mobility.tres")
const LOOP_CLIPS := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd", "Jump"]
var stride_speed: Dictionary = {}
var grounded := true
var sole_height := 0.0
var source_sole_height := 0.0
var donor: Node3D
var source: Skeleton3D
var target: Skeleton3D
var player: AnimationPlayer
var mapping: Dictionary = {}
var order: Array[int] = []
var rest: Dictionary = {}
var reference: Dictionary = {}
var alignment := Quaternion.IDENTITY
var height_ratio := 1.0
var current := ""
var one_shot:=""
var _gesture:=false
var _air_time:=0.0
var _fall_speed:=0.0
var _landing:=0.0
var _recovery:=0.0
var _launch:=0.0
var run_clearance_limit:=INF
## Optional short-stride profile for compact avatars. Keep original clips for other games.
var compact_stride := false
## Spread baked torso bends and limit roll around the shin's own axis.
var balance_joints := false
var _back:=Vector3i()
var _arms:Array[Vector2i]=[]
var _stride_axis := Vector2.DOWN
var _swing := 1.0
var _leg_bones := {}
var _legs: Array[Vector3i] = []
var _source_inverse := {}
var _reference_local := {}
var ready_to_animate := false

func skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:return node
	for child in node.get_children():
		var found := skeleton(child)
		if found!=null:return found
	return null

func bind(presenter: Node3D) -> bool:
	if presenter==null:return false
	target=skeleton(presenter)
	if target==null:return false
	donor=PACK.instantiate();add_child(donor);donor.hide()
	source=skeleton(donor);player=donor.find_child("AnimationPlayer",true,false)
	if source==null or player==null:return false
	player.add_animation_library(&"mobility", MOBILITY)
	var pairs := {"pelvis":"pelvis","spine":"spine_01","chest":"spine_03","neck":"neck_01","head":"Head"}
	var limbs := {"clavicle":"clavicle","upper_arm":"upperarm","forearm":"lowerarm","hand":"hand","thigh":"thigh","shin":"calf","foot":"foot","toes":"ball"}
	for side in ["L","R"]:
		for part in limbs:pairs[part+"."+side]=limbs[part]+"_"+side.to_lower()
	for name in pairs:
		var to := target.find_bone(name);var from := source.find_bone(pairs[name])
		if to<0 or from<0:return false
		mapping[to]=from
	# Fingers must follow the hand's calibrated reference, not remain frozen
	# in the SDK rest pose while the donor closes its palm.
	for side in ["L","R"]:
		for finger in ["thumb","index","middle","ring","pinky"]:
			for joint in range(1,4):
				var to := target.find_bone("%s.%02d.%s"%[finger,joint,side])
				var from := source.find_bone("%s_%02d_%s"%[finger,joint,side.to_lower()])
				if to>=0 and from>=0:mapping[to]=from
	var sleft := source.get_bone_global_rest(source.find_bone("thigh_l")).origin
	var sright := source.get_bone_global_rest(source.find_bone("thigh_r")).origin
	var tleft := target.get_bone_global_rest(target.find_bone("thigh.L")).origin
	var tright := target.get_bone_global_rest(target.find_bone("thigh.R")).origin
	var a := sleft-sright;var b := tleft-tright
	alignment=Quaternion(Vector3.UP,atan2(b.x,b.z)-atan2(a.x,a.z))
	height_ratio=absf(target.get_bone_global_rest(target.find_bone("pelvis")).origin.y/source.get_bone_global_rest(source.find_bone("pelvis")).origin.y)
	for side in ["L","R"]:
		_arms.append(Vector2i(target.find_bone("forearm."+side),target.find_bone("hand."+side)))
		var leg := Vector3i(target.find_bone("thigh."+side),target.find_bone("shin."+side),target.find_bone("foot."+side))
		_legs.append(leg)
		for joint in [leg.x,leg.y,leg.z,target.find_bone("toes."+side)]:_leg_bones[joint]=true
	_back=Vector3i(target.find_bone("pelvis"),target.find_bone("spine"),target.find_bone("chest"))
	for root in target.get_parentless_bones():visit(root)
	for bone in order:
		_reference_local[bone]=target.get_bone_rest(bone).basis.get_rotation_quaternion()
		rest[bone]=target.get_bone_global_rest(bone).basis.get_rotation_quaternion()
		reference[bone]=rest[bone]
		if mapping.has(bone):
			_source_inverse[bone]=source.get_bone_global_rest(mapping[bone]).basis.get_rotation_quaternion().inverse()
			var name: String=target.get_bone_name(bone)
			if name.begins_with("upper_arm.") or name.begins_with("forearm.") or name.begins_with("hand.") or name.get_slice(".",0) in ["thumb","index","middle","ring","pinky"]:
				# SDK arms rest down; UAL is a T-pose. Match their reference
				# silhouettes before applying motion, without editing bind/skin.
				var from: Vector3=target.get_bone_global_rest(bone).basis.y.normalized()
				var to: Vector3=alignment*source.get_bone_global_rest(mapping[bone]).basis.y.normalized()
				reference[bone]=Quaternion(from,to)*rest[bone]
	if presenter.animation_player!=null:presenter.animation_player.stop()
	target.reset_bone_poses()
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in LOOP_CLIPS:
		if not player.has_animation(clip):return false
		player.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	sole_height=minf(target.get_bone_global_rest(target.find_bone("foot.L")).origin.y,target.get_bone_global_rest(target.find_bone("toes.L")).origin.y)
	source_sole_height=minf(source.get_bone_global_rest(source.find_bone("foot_l")).origin.y,source.get_bone_global_rest(source.find_bone("ball_l")).origin.y)
	ready_to_animate=true
	_calibrate_stride()
	current=""
	return true

func visit(bone: int) -> void:
	order.append(bone)
	for child in target.get_bone_children(bone):visit(child)

## State comes from the game's motor/simulation, never global input or a profile.
## Start a stationary pose without carrying a moving stride or one-shot into a seat.
func pose_at_rest(clip: String = "Idle") -> void:
	if not ready_to_animate or not is_instance_valid(target) or not player.has_animation(clip):return
	_stride_axis=Vector2.DOWN
	_swing=1.0
	one_shot=""
	_gesture=false
	reset_air()
	grounded=true
	current=clip
	player.speed_scale=1.0
	player.play(clip,0.0)
	player.seek(0.0,true)
	apply_pose(0.0)

func action(clip:String) -> void:
	if ready_to_animate and player.has_animation(clip):
		_swing=1.0;_stride_axis=Vector2.DOWN
		_gesture=false
		one_shot=clip;player.play(clip,.07);player.speed_scale=1;current=clip

## Gestures are visual feedback only. Movement always takes precedence.
func gesture(pickup:bool=false) -> void:
	var clip:="PickUp_Table" if pickup else "Interact"
	if not ready_to_animate or not player.has_animation(clip):return
	action(clip)
	_gesture=true
	player.speed_scale=player.get_animation(clip).length/(.85 if pickup else .54)
	player.seek(0.0,false)

func gesturing() -> bool:
	return _gesture

func cancel_gesture() -> void:
	if _gesture:
		one_shot=""
		_gesture=false

func reset_air() -> void:
	_air_time=0
	_fall_speed=0
	_launch=0
	_landing=0

# Sample actual air time rather than assuming a fixed arc. A fall from a ledge
# skips takeoff. Short breaks in contact on a crest don't play a landing.
func _air_clip(delta:float,vertical:float,speed:float,enabled:bool,gait:String) -> String:
	if not enabled or is_nan(vertical):
		reset_air()
		return ""
	var special:=gait in ["roll","slide","jetpack","bullet_jump"]
	if not grounded:
		_landing=0
		if _air_time==0 and vertical>1.0 and not special:
			_launch=clampf(vertical*.045,.12,.24)
		_air_time+=delta
		_fall_speed=maxf(_fall_speed,-vertical)
		if special:_launch=0
		if _air_time<_launch and vertical>0:return "Jump_Start"
	elif _air_time>0:
		# On touchdown the caller can provide the signed approach to the slope.
		if vertical<0:_fall_speed=-vertical
		if _air_time>.11 and _fall_speed>1.85 and (not special or gait=="bullet_jump"):
			_recovery=lerpf(.16,.30,clampf((_fall_speed-2.0)/7.0,0,1))
			_landing=_recovery
		_air_time=0
		_fall_speed=0
		_launch=0
	elif special:
		_landing=0
	if _landing>0:
		_landing=maxf(0.0,_landing-delta)
		if speed>.2 and _recovery-_landing>.09:_landing=0
		if _landing>0:return "Jump_Land"
	return ""

## Actual speed after collision. Local travel is (local X, local Z), +Z forward.
func advance(delta: float, speed: float, enabled: bool, crouched := false, on_ground := true, gait := "", local_travel := Vector2.DOWN, vertical_speed := NAN) -> void:
	if not ready_to_animate or not is_instance_valid(target):return
	grounded=on_ground
	var air_clip:=_air_clip(delta,vertical_speed,speed,enabled,gait)
	if _gesture and (speed>.16 or crouched or not enabled or not on_ground):cancel_gesture()
	if one_shot!="":
		if enabled and on_ground and gait not in ["roll","slide","bullet_jump","jetpack"] and player.is_playing():
			player.advance(delta);apply_pose(delta);return
		one_shot=""
		_gesture=false
	var clip := "Idle"
	if air_clip!="":clip=air_clip
	elif enabled and gait in ["slide","jetpack","bullet_jump"]:clip="mobility/"+gait
	elif gait=="roll" and enabled:clip="Roll"
	elif not on_ground:clip="Jump"
	elif crouched:clip="Crouch_Fwd" if speed>0.08 and enabled else "Crouch_Idle"
	elif speed>0.08 and enabled:
		clip="Sprint" if gait=="sprint" else "Jog_Fwd" if gait=="run" or (gait.is_empty() and speed>3.2) else "Walk"
	if clip!=current:
		var cycle:=0.0
		var inherit_phase:=stride_speed.has(current) and stride_speed.has(clip) and player.current_animation_length>0
		if inherit_phase:cycle=fposmod(player.current_animation_position/player.current_animation_length,1.0)
		var blend:=.12
		if clip in ["Jump_Start","Jump_Land"]:blend=.055
		elif current in ["Jump_Land","Jump_Start","mobility/slide"]:blend=.08
		player.play(clip,0.0 if current.is_empty() else blend);current=clip
		if inherit_phase:player.seek(cycle*player.get_animation(clip).length,false)
	# The stride is measured on this retargeted skeleton. Uniform scene scaling
	# changes stride length, not the shared rig or the user's saved appearance.
	var scale_factor := target.global_basis.get_scale().y
	player.speed_scale=speed/maxf(0.01,float(stride_speed[clip])*scale_factor) if stride_speed.has(clip) else 1.0
	if stride_speed.has(clip):
		# Keep the donor's support phase, shortening the reach as cadence rises.
		# A constant step rate would slide the feet during acceleration.
		var stride := 1.0
		if compact_stride:
			match clip:
				"Walk": stride=1.14
				"Jog_Fwd": stride=clampf(player.speed_scale*.80,.42,.70)
				"Sprint": stride=clampf(player.speed_scale*.86,.64,.76)
		var axis := local_travel.normalized() if not local_travel.is_zero_approx() else Vector2.DOWN
		_stride_axis=_stride_axis.move_toward(axis,delta*12.0)
		_swing=move_toward(_swing,stride,delta*4.0)
		player.speed_scale/=_swing
	elif clip in ["Idle","Crouch_Idle"]:
		_stride_axis=_stride_axis.move_toward(Vector2.DOWN,delta*12.0)
		_swing=move_toward(_swing,1.0,delta*6.0)
	else:
		_stride_axis=Vector2.DOWN
		_swing=1.0
	if clip=="Roll":player.speed_scale=player.get_animation(clip).length/.46
	if clip=="Jump_Start":player.speed_scale=player.get_animation(clip).length/_launch
	if clip=="Jump_Land":player.speed_scale=player.get_animation(clip).length/_recovery
	player.advance(delta)
	apply_pose(delta)

func _calibrate_stride() -> void:
	# In-place clips: measure the backwards foot sweep during the low stance
	# phase. The upper stance plateau excludes near-zero lift/plant frames,
	# especially in running clips. Do this once per binding, never per frame.
	for clip in ["Walk","Jog_Fwd","Sprint","Crouch_Fwd"]:
		player.play(clip,0)
		var duration := player.get_animation(clip).length
		var tracks: Array = [[],[]]
		for frame in 61:
			player.seek(duration*frame/60.0,true);player.advance(0);apply_pose(1.0)
			target.force_update_all_bone_transforms()
			for side in 2:tracks[side].append(target.get_bone_global_pose(target.find_bone("foot."+["L","R"][side])).origin)
		var rates: Array[float]=[]
		for points in tracks:
			var low := INF;var high := -INF
			for p in points:low=minf(low,p.y);high=maxf(high,p.y)
			for i in 60:
				var rate: float=(points[i].z-points[i+1].z)/(duration/60.0)
				if rate>0.02 and points[i].y<low+(high-low)*0.45:rates.append(rate)
		if not rates.is_empty():
			rates.sort();stride_speed[clip]=rates[mini(rates.size()-1,int(rates.size()*0.8))]
		else:stride_speed[clip]=1.0
	player.stop();target.reset_bone_poses()

# Move the foot sweep into the local travel direction while the torso tracks a
# separate heading. Rotate the thigh and counter-rotate the ankle, retaining
# the donor knee bend. Keep each foot on its own side.
func _direct_step(rotations: Dictionary) -> void:
	for leg in _legs:
		var thigh: Quaternion=rotations[leg.x]
		var shin: Quaternion=rotations[leg.y]
		var reach: Vector3=thigh*target.get_bone_rest(leg.y).origin+shin*target.get_bone_rest(leg.z).origin
		var sign_side := 1.0 if leg==_legs[0] else -1.0
		var step := reach
		step.z=reach.z*_stride_axis.y
		var lateral := reach.z*_stride_axis.x
		var spread := absf(_stride_axis.x)*reach.length()*.24
		step.x=sign_side*maxf(-.04*reach.length(),sign_side*(reach.x+lateral*.58)+spread)
		var pivot := Quaternion(reach.normalized(),step.normalized())
		var parent: Quaternion=rotations[target.get_bone_parent(leg.x)]
		target.set_bone_pose_rotation(leg.x,(parent.inverse()*pivot*thigh).normalized())
		# Forward toe-off would point the leading foot down when backing up.
		var foot: Quaternion=rotations[leg.z]
		var flatten := .64*maxf(0.0,-_stride_axis.y)+.26*absf(_stride_axis.x)
		foot=foot.slerp(rest[leg.z],flatten)
		target.set_bone_pose_rotation(leg.z,((pivot*shin).inverse()*foot).normalized())

func _balance_joints(rotations: Dictionary) -> void:
	# Donor spine_01 follows the pelvis almost rigidly. Share the change in
	# heading along our shorter spine, keeping the final chest basis intact.
	var hips: Quaternion=rotations[_back.x]*rest[_back.x].inverse()
	var chest: Quaternion=rotations[_back.z]*rest[_back.z].inverse()
	var back: Quaternion=hips.slerp(chest,.43)*rest[_back.y]
	target.set_bone_pose_rotation(_back.y,(rotations[_back.x].inverse()*back).normalized())
	target.set_bone_pose_rotation(_back.z,(back.inverse()*rotations[_back.z]).normalized())
	for leg in _legs:
		# Counter-rotate at the ankle to retain the authored sole direction.
		var shin:=target.get_bone_pose_rotation(leg.y)
		var change: Quaternion=_reference_local[leg.y].inverse()*shin
		var spin:=wrapf(2*atan2(change.y,change.w),-PI,PI)
		var excess:=spin-clampf(spin,-.26,.26)
		if absf(excess)<.0001:continue
		var undo:=Quaternion(Vector3.UP,excess)
		target.set_bone_pose_rotation(leg.y,(shin*undo.inverse()).normalized())
		target.set_bone_pose_rotation(leg.z,(undo*target.get_bone_pose_rotation(leg.z)).normalized())
	# The short rig lacks the donor's twist chain. Limit roll around the
	# forearm without changing its flexion or moving the wrist joint.
	for arm in _arms:
		var forearm:=target.get_bone_pose_rotation(arm.x)
		var change:Quaternion=_reference_local[arm.x].inverse()*forearm
		var spin:=wrapf(2*atan2(change.y,change.w),-PI,PI)
		var excess:=spin-clampf(spin,-1.31,1.31)
		if absf(excess)>.0001:
			target.set_bone_pose_rotation(arm.x,(forearm*Quaternion(Vector3.UP,-excess)).normalized())
		var hand:=target.get_bone_pose_rotation(arm.y)
		var neutral:Quaternion=_reference_local[arm.y]
		var angle:=hand.angle_to(neutral)
		if angle>1.36:target.set_bone_pose_rotation(arm.y,neutral.slerp(hand,1.36/angle))

func apply_pose(delta: float) -> void:
	source.force_update_all_bone_transforms()
	var globals: Dictionary = {}
	for bone in order:
		var parent := target.get_bone_parent(bone)
		var parent_rotation: Quaternion=globals.get(parent,Quaternion.IDENTITY)
		var local: Quaternion=_reference_local[bone]
		if mapping.has(bone):
			var from: int=mapping[bone]
			var src_pose := source.get_bone_global_pose(from).basis.get_rotation_quaternion()
			var change: Quaternion=alignment*src_pose*_source_inverse[bone]*alignment.inverse()
			if _swing!=1.0 and _leg_bones.has(bone):
				change=Quaternion.IDENTITY.slerp(change,_swing)
			local=parent_rotation.inverse()*change*reference[bone]
		local=local.normalized() # AnimationPlayer already blends; a second lag causes skating.
		target.set_bone_pose_rotation(bone,local);globals[bone]=parent_rotation*local
	if not _stride_axis.is_equal_approx(Vector2.DOWN):_direct_step(globals)
	if balance_joints:_balance_joints(globals)
	# SDK shoulder cap is a sibling helper, not another upper-arm joint.
	# Native SDK clips give it half the upper arm's LOCAL rest-relative rotation.
	for side in ["L","R"]:
		var upper := target.find_bone("upper_arm."+side)
		var helper := target.find_bone("shoulder_blend."+side)
		if helper>=0:
			var upper_rest := target.get_bone_rest(upper).basis.get_rotation_quaternion()
			var helper_rest := target.get_bone_rest(helper).basis.get_rotation_quaternion()
			var delta_rotation := upper_rest.inverse()*target.get_bone_pose_rotation(upper)
			target.set_bone_pose_rotation(helper,helper_rest*Quaternion.IDENTITY.slerp(delta_rotation,0.5))
	var hips := target.find_bone("pelvis");var source_hips := source.find_bone("pelvis")
	var bob := (source.get_bone_global_pose(source_hips).origin.y-source.get_bone_global_rest(source_hips).origin.y)*height_ratio
	var position := target.get_bone_rest(hips).origin
	# Local parent orientation may be reversed, so convert the vertical offset.
	var parent := target.get_bone_parent(hips)
	var parent_rotation: Quaternion=globals.get(parent,Quaternion.IDENTITY)
	position+=parent_rotation.inverse()*Vector3(0,bob,0)
	target.set_bone_pose_position(hips,position)

	# Preserve anatomical offsets while lowering the pelvis with a crouch. The
	# previous +/-10 cm clamp kept bent legs suspended above the ground.
	if grounded:
		target.force_update_all_bone_transforms()
		var low := INF
		for name in ["foot.L","foot.R","toes.L","toes.R"]:
			low=minf(low,target.get_bone_global_pose(target.find_bone(name)).origin.y)
		# Running has a flight phase even while the physics capsule follows the
		# ground. Pinning the lowest foot here erased take-off and sank the hips.
		var clearance := 0.0
		var clip := str(player.current_animation)
		if clip in ["Jog_Fwd","Sprint"]:
			var source_low := INF
			for name in ["foot_l","foot_r","ball_l","ball_r"]:
				source_low=minf(source_low,source.get_bone_global_pose(source.find_bone(name)).origin.y)
			clearance=minf(run_clearance_limit,maxf(0.0,source_low-source_sole_height)*height_ratio)
		position+=parent_rotation.inverse()*Vector3(0,sole_height+clearance-low,0)
		target.set_bone_pose_position(hips,position)
