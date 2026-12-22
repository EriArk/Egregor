# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Standalone consumer, no Ship Home scene or scripts.
const Presenter=preload("../avatar_presenter.gd")
const Scanner=preload("../items/field_scanner.tres")
const Rod=preload("../items/fishing_rod.tres")
const DT:=1.0/60
var behavior:=preload("../avatar_behavior.gd").new()
var motion:=preload("../avatar_locomotion.gd").new()
var kit:=preload("../character_equipment.gd").new()
var errors:Array[String]=[]
var avatar:Node3D
var rig:Skeleton3D
var full_span:=0.0
var used_id:=""
func check(ok:bool,label:String) -> void:
 if not ok and label not in errors:errors.append(label);push_error(label)
func point(name:String) -> Vector3:return behavior.point(behavior.bones[name])
func tick() -> void:
 motion.advance(DT,0,true)
 behavior.advance(DT,motion)
 check(absf(point("foot.L").distance_to(point("shin.L"))-full_span)<.0001,"leg length")
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var path:=""
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--descriptor="):path=arg.trim_prefix("--descriptor=")
 if not FileAccess.file_exists(path):push_error("Provide --descriptor");quit(1);return
 avatar=Presenter.from_descriptor(JSON.parse_string(FileAccess.get_file_as_string(path)))
 root.add_child(avatar);avatar.scale=Vector3.ONE*1.44
 root.add_child(motion);root.add_child(kit)
 if not motion.bind(avatar):push_error("Bind SDK skeleton");quit(1);return
 rig=motion.target;behavior.setup(avatar,rig)
 check_shoulders()
 full_span=point("foot.L").distance_to(point("shin.L"))
 var center:=0.0;var breath:=0.0;var slip:=0.0
 for i in 300:
  motion.advance(DT,0,true)
  var foot:=point("foot.L")
  var hip:=point("pelvis")
  var chest:=rig.get_bone_global_pose(behavior.bones.chest).basis
  behavior.advance(DT,motion)
  slip=maxf(slip,point("foot.L").distance_to(foot))
  center=maxf(center,absf(point("pelvis").x-hip.x))
  breath=maxf(breath,chest.get_rotation_quaternion().angle_to(rig.get_bone_global_pose(behavior.bones.chest).basis.get_rotation_quaternion()))
 check(center>.006 and center<.013 and breath>.02 and slip<.002,"idle shift, chest and planted feet")
 print("idle center=%.4f breath=%.4f slip=%.5f"%[center,breath,slip])
 var scale_before:=avatar.scale
 var partner:=Vector3(.2,1,-2)
 avatar.set_expression("sad",.5,0)
 behavior.greet(partner)
 var raised:=[false,false]
 for i in 85:
  if behavior.greeting():behavior.face(DT,Vector3.ZERO,true)
  tick()
  var height:=point("foot.L").y-point("foot.R").y
  if absf(height)>.018:raised[0 if height>0 else 1]=true
  check(point("foot.L").x>point("foot.R").x,"feet never cross")
 check(raised==[true,true] and absf(point("foot.L").y-point("foot.R").y)<.004,"alternating turn steps settle")
 check(avatar.basis.z.normalized().dot(Vector3(.2,0,-2).normalized())>.995 and not behavior.greeting(),"turn to partner and release")
 check(avatar.position.is_zero_approx() and avatar.scale.is_equal_approx(scale_before),"preserve origin and scale")
 for i in 120:avatar._process(DT)
 check(absf(avatar._face_values.mouth_frown-.5)<.001,"temporary smile restores resting face")
 behavior.attend(avatar.to_global(Vector3(1,.8,1)))
 check(avatar._attention.x>.4,"attend in local space")
 behavior.attend(avatar.to_global(Vector3(1,.8,-1)))
 check(avatar._attention.is_zero_approx(),"release behind shoulders")
 behavior.greet(partner);behavior.hurt()
 check(not behavior.greeting(),"reaction interrupts greeting")
 behavior.discover();behavior.reset()
 motion.gesture()
 for i in 12:tick()
 var target:=rig.to_global(Vector3(.13,.53,.24))
 var before:=rig.to_global(point("hand.L")).distance_to(target)
 behavior.interact(motion,target)
 check(rig.to_global(point("hand.L")).distance_to(target)<before*.4,"reach nearby panel")
 motion.cancel_gesture();tick()
 motion.balance_joints=true
 for clip in ["Crouch_Idle","Crouch_Fwd"]:
  motion.pose_at_rest(clip)
  behavior.advance(DT,motion)
  var up:=rig.get_bone_global_pose(behavior.bones.chest).basis.y
  check(atan2(up.z,up.y)<.94,"Relax crouch lean")
  var aligned:=behavior.carry_device("R",Basis.looking_at(avatar.global_basis.z.normalized()),0.0)
  var palm:=rig.get_bone_global_pose(behavior.bones["hand.R"])*behavior.palm_offset("R")
  check(palm.distance_to(point("hand.R"))>.02 and palm.distance_to(point("middle.01.R"))<.02,"Handle rests in palm")
  check(palm.y+.082<point("head").y and aligned.z.dot(-avatar.global_basis.z.normalized())>.99,"Device stays clear of the head")
 motion.pose_at_rest()
 kit.animate_switches=true
 kit.used.connect(func(id,_action):used_id=id)
 kit.equip("scan",Scanner,rig)
 check(kit.definition==Scanner and not kit._attachment.visible,"select before drawing")
 for i in 24:
  tick()
  var belt:=kit.advance_switch(DT)
  behavior.carry("R",rig.to_global(Vector3(-.13,.60,.23)) if kit.presented_item else null,belt)
 kit.orient_model(Basis.IDENTITY)
 var model:Node3D=kit._attachment.get_child(0)
 var socket:=rig.global_basis*rig.get_bone_global_pose(behavior.bones["hand.R"]).basis
 check(kit._attachment.visible and (socket*model.basis).z.normalized().dot(Vector3.BACK)>.999,"scanner faces view")
 kit.equip("rod",Rod,rig)
 for i in 3:kit.advance_switch(DT)
 kit.equip("other",Scanner,rig)
 check(kit._outgoing.visible and not kit._attachment.visible,"rapid switch keeps only one visible")
 kit.use_item()
 check(used_id=="other" and kit._outgoing==null and kit._attachment.visible,"immediate use completes draw")
 kit.unequip()
 check(not kit.use_item() and kit._outgoing.visible,"stowed item unavailable immediately")
 for i in 25:kit.advance_switch(DT)
 check(kit._outgoing==null and kit._attachment==null and kit.presented_item==null,"no stale attachments")
 print("AVATAR BEHAVIOR: ", "PASS" if errors.is_empty() else "FAIL")
 quit(0 if errors.is_empty() else 1)

func check_shoulders() -> void:
 for side in ["L","R"]:
  rig.reset_bone_poses()
  var sign_side:=1. if side=="L" else -1.
  var upper:int=behavior.bones["upper_arm."+side]
  var lower:int=behavior.bones["forearm."+side]
  var clav:=rig.get_bone_parent(upper)
  var cap:int=behavior.bones["shoulder_blend."+side]
  var origin:=point("upper_arm."+side)
  var collar:=point("clavicle."+side)
  var span:=origin.distance_to(collar)
  var previous:=origin
  for step in 81:
   rig.reset_bone_poses()
   var angle:=lerpf(.26,2.52,step/80.)
   var axis:=Vector3(sign_side*sin(angle),-cos(angle),0)
   behavior.aim(upper,lower,origin+axis)
   behavior.guide_shoulder(side)
   behavior.shoulder_cap(side)
   var socket:=point("upper_arm."+side)
   check(socket.distance_to(previous)<.005,"continuous shoulder arc")
   previous=socket
   check(absf(socket.distance_to(collar)-span)<.0001,"constant clavicle length")
   check(rig.get_bone_global_pose(cap).origin.distance_to(socket)<.0001,"cap follows socket")
   check(rig.get_bone_global_pose(upper).basis.y.dot(axis)>.9999,"preserve upper-arm direction")
  check(previous.y>origin.y+.025,"girdle rises during overhead motion")
  rig.reset_bone_poses()
  var goal:=rig.to_global(origin+Vector3(0,-.05,.20))
  behavior.carry(side,goal,0)
  var reached:=point("upper_arm."+side)
  check(reached.z>origin.z+.008,"shoulder travels forward during reach")
  var first:=rig.get_bone_pose_rotation(clav)
  for i in 12:behavior.carry(side,goal,0)
  check(first.is_equal_approx(rig.get_bone_pose_rotation(clav)),"stationary grip does not accumulate rotation")
  check(rig.to_global(point("hand."+side)).distance_to(goal)<.001,"wrist on target after socket motion")
 rig.reset_bone_poses()
