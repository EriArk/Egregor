# SPDX-License-Identifier: GPL-3.0-or-later
extends "stride.gd"

func block(pos:Vector3,size:Vector3) -> StaticBody3D:
 var body:=StaticBody3D.new()
 var shape:=CollisionShape3D.new()
 var box:=BoxShape3D.new();box.size=size;shape.shape=box
 body.add_child(shape);root.add_child(body);body.position=pos
 return body

func approach(x:float,z:=90.,leap:=false) -> void:
 for key in ["walk_right","field_crouch","field_jump","field_jet"]:Input.action_release(key)
 w.stop_maneuvers();w.position=Vector3(x,.01,z);w.visual.rotation.y=PI*.5
 await frames(6)
 Input.action_press("walk_right")
 await frames(14)
 if leap:Input.action_press("field_crouch")
 Input.action_press("field_jump")
 await physics_frame

func ledges() -> void:
 block(Vector3(90.16,.31,90),Vector3(.32,.62,3))
 block(Vector3(97,.74,90),Vector3(2,1.48,3))
 await approach(88.8)
 await frames(3)
 check(w.parkour.mode=="vault","Jump at a rail starts a vault")
 Input.action_release("field_jump")
 var peak:=0.
 for i in 31:
  await physics_frame
  peak=maxf(peak,w.position.y)
  check(w.position.x<89.99 or w.position.x>90.33 or w.position.y>.62,"Feet clear the rail")
 check(w.position.x>90.6 and w.is_on_floor() and w.parkour.mode=="","Complete the vault after releasing jump")
 print("Vault peak ",peak," finish ",w.position)
 check(w.equipment.equip(Kit.IDS[1],Kit.Scanner,w.skeleton,w.guest_hand),"Equip scanner")
 await approach(94.8)
 await frames(22)
 check(w.parkour.mode=="hang","Hold jump to catch a high ledge")
 var at:=w.global_position
 Input.action_release("field_jump");Input.action_release("walk_right")
 await frames(25)
 check(at.distance_to(w.global_position)<.01 and not w.is_on_floor(),"Hold without direction or jump")
 check(not w.equipment.equipped_model().is_visible_in_tree(),"Hands free")
 for hand in ["hand.L","hand.R"]:
  var wrist:=w.skeleton.to_global(w.behavior.point(w.behavior.bones[hand]))
  print(hand," grip ",wrist)
  check(absf(wrist.x-96.)<.06 and absf(wrist.y-1.48)<.07,"Wrist on lip "+hand)
 var energy:float=w.vitals.energy
 Input.action_press("field_jump")
 await frames(3)
 Input.action_release("field_jump")
 check(w.parkour.mode=="mantle" and not w.motor.air_step_used,"Jump from hang pulls up instead of air step")
 await frames(38)
 check(w.position.x>96.28 and absf(w.position.y-1.48)<.01 and w.is_on_floor(),"Climb finishes on top")
 check(w.equipment.equipped_model().is_visible_in_tree() and w.equipment.definition==Kit.Scanner,"Tool restored")
 check(w.vitals.energy==energy,"No air step charge")
 w.equipment.unequip()
 await approach(94.8);await frames(20)
 Input.action_press("field_crouch")
 await frames(2);Input.action_release("field_crouch")
 await frames(19)
 check(w.parkour.mode=="" and w.is_on_floor() and w.position.x<96.,"Drop without immediately regrabbing")
 await approach(94.8);await frames(20)
 w.walking=false
 check(w.parkour.mode=="" and w.velocity.is_zero_approx(),"Walker reset releases grip")
 w.walking=true

func clearance() -> void:
 var step:=block(Vector3(97,.50,98),Vector3(2,1.,3))
 await approach(94.8,98);await frames(53)
 print("Mid-height step finish ",w.position)
 check(w.position.x>96.3 and absf(w.position.y-1.)<.02,"Mantle an intermediate step")
 step.position.y=.98
 var roof:=block(Vector3(97,2.27,98),Vector3(1.99,.13,3))
 await approach(94.8,98)
 for i in 45:
  await physics_frame
  check(w.parkour.mode=="","Reject ledge with low ceiling")
 roof.queue_free()
 await approach(94.8,98);await frames(18)
 check(w.parkour.mode=="hang","Open ledge can be caught")
 step.queue_free();await frames(3)
 check(w.parkour.mode=="" and w.velocity.y<0,"Removed support releases grip")
 var facade:=block(Vector3(96.08,.74,98),Vector3(.16,1.48,3))
 var top:=block(Vector3(96.96,.74,98),Vector3(1.6,1.48,3))
 await approach(94.8,98);await frames(19)
 check(w.parkour.mode=="hang","Grip a separate facade")
 top.queue_free();await frames(13)
 check(w.parkour.mode=="" and w.velocity.y<0,"Release when only the top despawns")
 facade.queue_free()
 var raised:=block(Vector3(96,.3,105),Vector3(.28,.6,3))
 var landing:=block(Vector3(97.4,.95,105),Vector3(1.6,1.9,3))
 await approach(94.8,105);await frames(3)
 check(w.parkour.mode=="" and w.velocity.y>0,"Obstructed runout gives an ordinary jump")
 raised.queue_free();landing.queue_free()

func walls() -> void:
 block(Vector3(111,1.5,90),Vector3(12,3,.5))
 for side in [-1.,1.]:
  await approach(105,90+side*.55)
  await frames(14)
  var start:=w.position
  check(w.parkour.mode=="wall_run" and w.parkour.side==side,"Correct wall side")
  check(w.motion.current=="Jog_Fwd","Wall run cycles the legs")
  await frames(30)
  check(w.position.x-start.x>2. and w.position.y>.3 and not w.is_on_floor(),"Advance along wall")
  print("Wall side ",side," travel ",w.position-start)
  await frames(27)
  check(w.parkour.mode=="" and w.is_on_floor(),"Wall run expires with button held")
 await approach(105,90.55);await frames(10);Input.action_release("field_jump")
 await frames(3)
 check(w.parkour.mode=="","Release ends the wall run")
 Input.action_press("field_jump");await frames(3)
 check(w.motor.air_step_used and w.velocity.y>0,"Air step still available away from grip")

func priority() -> void:
 await approach(88.8,90.,true)
 await physics_frame
 print("Leap ",w.motor.gait," ",w.motor.started_mobility," ",w.velocity," ",w.position)
 check(w.motor.gait=="bullet_jump" and w.parkour.mode=="","Bullet jump wins at a rail")
 await approach(94.8);Input.action_press("field_jet");await frames(11)
 check(w.motor.gait=="jetpack" and w.parkour.mode=="","Jetpack wins at a ledge")
 await approach(94.8);Input.action_release("field_jump");await frames(20)
 check(w.parkour.mode=="","Tap jump does not grab")
 await approach(94.8);await frames(8)
 Input.action_release("field_jump");await frames(2)
 Input.action_press("field_jump");await frames(12)
 check(w.parkour.mode=="mantle","Buffer a quick pull during catch")

func run() -> void:
 if not prepare():return
 for a in ["field_jump","field_crouch","field_jet"]:
  if not InputMap.has_action(a):InputMap.add_action(a)
 w.field_controls=true
 await ledges()
 await clearance()
 await walls()
 await priority()
 print("PARKOUR: ","PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))
