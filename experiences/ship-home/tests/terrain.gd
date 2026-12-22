# SPDX-License-Identifier: GPL-3.0-or-later
extends "stride.gd"

func ramp(degrees:float) -> void:
 floor_body.rotation.z=deg_to_rad(degrees)
 floor_body.position=Vector3(90,0,90)-floor_body.basis.y*.1
 w.stop_maneuvers()
 w.position=Vector3(90,.08,90)
 w.visual.rotation.y=PI
 await frames(25)
 check(w.is_on_floor(),"Settle on ramp")

func clearance(side:String) -> float:
 var rig:=w.skeleton
 var toes:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("toes."+side)).origin)
 return (toes-floor_body.position).dot(floor_body.basis.y)-.1-w.motion.sole_height*rig.global_basis.y.length()

func traverse(angle:float) -> float:
 await ramp(angle)
 var start:=w.position
 await frames(15)
 check(w.position.distance_to(start)<.01,"No idle drift")
 print("grade ",angle," toe clearance ",clearance("L")," / ",clearance("R"))
 for side in ["L","R"]:
  check(absf(clearance(side))<.028,"Plant "+side+" foot on "+str(angle))
 Input.action_press("walk_right")
 await frames(35)
 print("speed along floor ",w.motor.surface_speed)
 check(absf(w.motor.surface_speed-w.motor.run_speed)<.08,"Keep surface pace on "+str(angle))
 check(w.is_on_floor() and w.motion.current=="Jog_Fwd","No false jump")
 Input.action_press("suit_crouch")
 await frames(17)
 var slide:float=w.motor.surface_speed
 check(w.motor.gait=="slide" and w.motion.current=="mobility/slide","Slide on grade")
 Input.action_release("walk_right")
 Input.action_press("walk_forward")
 await frames(10)
 check(w.motor.ground_velocity.z<-.08,"Steer slide")
 Input.action_release("walk_forward")
 Input.action_release("suit_crouch")
 await frames(42)
 check(w.motor.gait=="idle" and not w.motor.crouched,"Recover from slide")
 return slide

func run() -> void:
 if not prepare():return
 var uphill:=await traverse(22)
 var downhill:=await traverse(-22)
 print("slide speeds uphill / downhill ",uphill," / ",downhill)
 check(downhill>uphill+.6 and downhill<6.1,"Bounded slope response")
 await ramp(42)
 w.field_sprinting=true
 Input.action_press("walk_right");await frames(25)
 check(w.motor.gait=="sprint" and absf(w.motor.surface_speed-w.motor.sprint_speed)<.1,"Sprint follows the incline")
 w.field_sprinting=false;Input.action_release("walk_right")
 await ramp(0)
 Input.action_press("suit_jump")
 await frames(2)
 Input.action_release("suit_jump")
 check(w.motion.current=="Jump_Start" and w.velocity.y>0,"Takeoff")
 for i in 25:
  await physics_frame
  if w.motion.current=="Jump":break
 check(w.motion.current=="Jump" and not w.is_on_floor(),"Airborne loop")
 for i in 35:
  await physics_frame
  if w.is_on_floor():break
 check(w.motion.current=="Jump_Land" and w.is_on_floor(),"Landing")
 await frames(22)
 check(w.motion.current=="Idle","Landing releases")
 w.position.y+=.65
 var clips:={}
 for i in 38:
  await physics_frame
  clips[w.motion.current]=true
 check(not clips.has("Jump_Start") and clips.has("Jump_Land"),"Step off a ledge without takeoff")
 w.gesture_at(w.position+Vector3.LEFT,Node3D.new())
 await frames(22)
 check(w.motion.current=="PickUp_Table" and w.sample_model.visible,"Show sample")
 Input.action_press("walk_right");await frames(2)
 check(w.sample_model==null and w.motion.current!="PickUp_Table","Moving cancels gesture")
 Input.action_release("walk_right")
 w.queue_free();await process_frame
 print("TERRAIN: ","PASS" if errors.is_empty() else "FAIL")
 quit(0 if errors.is_empty() else 1)
