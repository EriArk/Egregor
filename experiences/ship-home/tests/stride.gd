# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run with SHIP_TEST_DESCRIPTOR pointing to an SDK avatar descriptor.
const Walker=preload("res://scripts/walker.gd")
const Kit=preload("res://scripts/field_kit.gd")
var w:=Walker.new()
var floor_body:=StaticBody3D.new()
var errors:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok and why not in errors:errors.append(why);push_error(why)
func frames(n:int) -> void:
 for i in n:await physics_frame
func foot(side:String) -> Vector3:
 var rig:=w.skeleton
 return rig.global_transform*rig.get_bone_global_pose(rig.find_bone("foot."+side)).origin-w.global_position
func sample(action:String,strength:float,clip:String,direction:Vector3,locked:=false) -> void:
 Input.action_press(action,strength)
 await frames(30)
 var player:AnimationPlayer=w.motion.player
 var cadence:=2.0*player.speed_scale/player.current_animation_length
 var label:=action+" "+clip
 print(label," speed=%.2f steps/s=%.2f"%[w.motor.actual_speed,cadence])
 check(w.motion.current==clip,label+" clip")
 check(w.motor.ground_velocity.normalized().dot(direction)>.99,label+" measured direction")
 if clip=="Sprint":check(cadence>4.2 and cadence<5.,label+" fast cadence")
 else:check(cadence>2.25 and cadence<4.1,label+" cadence")
 if clip=="Walk":check(w.motor.actual_speed>1.24,label+" mid-stick pace")
 var lo:=INF;var hi:=-INF
 for i in 60:
  await physics_frame
  check(w.is_on_floor(),label+" ground contact")
  var left:=foot("L");var right:=foot("R")
  var forward:=w.visual.global_basis.z.normalized()
  check(forward.dot(Vector3.FORWARD if locked else direction)>.99,label+" facing")
  check((right-left).dot(forward.cross(Vector3.UP))>0,label+" feet crossed")
  lo=minf(lo,left.dot(direction));hi=maxf(hi,left.dot(direction))
 print("  foot excursion=%.3f"%(hi-lo))
 check(hi-lo>.12,label+" foot sweep")
 Input.action_release(action)
func _initialize() -> void:run.call_deferred()
func prepare() -> bool:
 for a in ["walk_left","walk_right","walk_forward","walk_back","look_left","look_right","look_up","look_down","walk_key_left","walk_key_right","walk_key_forward","walk_key_back","suit_jump","suit_ward","suit_jet","suit_crouch"]:
  if not InputMap.has_action(a):InputMap.add_action(a)
 root.add_child(w)
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not FileAccess.file_exists(descriptor) or not w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))):
  push_error("Provide SHIP_TEST_DESCRIPTOR with a rigged avatar");quit(1);return false
 root.add_child(floor_body);floor_body.position=Vector3(90,-.1,90)
 var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(80,.2,80)
 shape.shape=box;floor_body.add_child(shape)
 w.position=Vector3(90,.01,90);w.yaw=0;w.require_neutral=false
 return true
func run() -> void:
 if not prepare():return
 await frames(10)
 await sample("walk_forward",.45,"Walk",Vector3.FORWARD)
 await sample("walk_forward",.56,"Jog_Fwd",Vector3.FORWARD)
 await sample("walk_forward",1,"Jog_Fwd",Vector3.FORWARD)
 w.field_sprinting=true
 await sample("walk_forward",1,"Sprint",Vector3.FORWARD)
 w.field_sprinting=false
 check(w.equipment.equip(Kit.IDS[1],Kit.Scanner,w.skeleton,w.guest_hand),"Equip scanner")
 await sample("walk_right",1,"Jog_Fwd",Vector3.RIGHT,true)
 await sample("walk_left",.45,"Walk",Vector3.LEFT,true)
 await sample("walk_back",1,"Jog_Fwd",Vector3.BACK,true)
 # Keep the torso on a rotating view when the stick crosses a diagonal.
 Input.action_press("walk_right");Input.action_press("walk_back")
 for i in 90:
  w.yaw+=.018
  await physics_frame
  var view:Vector3=-w.camera.global_basis.z
  view.y=0
  check(w.visual.global_basis.z.normalized().dot(view.normalized())>.98,"Camera tracking")
  check(w.motor.actual_speed<=w.motor.run_speed+.02,"Diagonal speed cap")
 Input.action_release("walk_right");Input.action_release("walk_back")
 w.yaw=0
 var seat:=Marker3D.new();root.add_child(seat)
 seat.set_meta("rest","bench");seat.set_meta("approach",Vector3.FORWARD)
 seat.position=w.position+Vector3.UP*.45
 w.equipment.unequip()
 w.rest_at(seat)
 check(w.transfer.active and w.motion.current=="Sitting_Enter","Play chair entry")
 await frames(44)
 var seated_foot:=foot("L")
 var knee:=w.skeleton.get_bone_global_pose(w.skeleton.find_bone("shin.L")).origin
 var hip:=w.skeleton.get_bone_global_pose(w.skeleton.find_bone("thigh.L")).origin
 check(absf(knee.y-hip.y)<(knee-hip).length()*.5,"Seat bends thighs towards horizontal")
 check(w.motion.current=="Sitting_Idle" and w.motor.actual_speed==0,"Seat interrupts travel")
 w.finish_rest()
 check(w.transfer.active and w.motion.current=="Sitting_Exit","Play chair exit")
 await frames(32)
 check(w.motion.current=="Idle","Stand upright")
 w.rest_at(seat)
 await frames(45)
 check(seated_foot.distance_to(foot("L"))<.001,"Same seated pose after running or standing")
 w.finish_rest()
 await sample("walk_right",1,"Jog_Fwd",Vector3.RIGHT)
 await frames(30)
 check(w.motion.current=="Idle" and w.motor.actual_speed<.01,"Idle on release")
 w.queue_free();await process_frame
 print("STRIDE: ", "PASS" if errors.is_empty() else "FAIL")
 quit(0 if errors.is_empty() else 1)
