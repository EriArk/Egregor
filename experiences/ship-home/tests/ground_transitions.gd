# SPDX-License-Identifier: GPL-3.0-or-later
extends "stride.gd"

func height(name:String) -> float:
 return w.skeleton.to_global(w.behavior.point(w.behavior.bones[name])).y-w.global_position.y

func fall(x:float,move:bool,drop:float) -> bool:
 w.stop_maneuvers()
 w.position=Vector3(x,drop,90)
 if move:Input.action_press("walk_right")
 var rolled:=false
 for i in 110:
  await physics_frame
  if w.motor.landed:
   rolled=w.motor.gait=="roll"
   print("Fall %.2f m, speed %.2f, x %.2f, rolled "%[drop,w.motor.landing_speed,w.position.x],rolled)
   break
 Input.action_release("walk_right")
 return rolled

func run() -> void:
 if not prepare():return
 await frames(8)
 var rest:=height("pelvis")
 w.field_sprinting=true
 Input.action_press("walk_forward")
 await frames(30)
 Input.action_release("walk_forward")
 var lowest:=rest
 for i in 21:
  await physics_frame
  lowest=minf(lowest,height("pelvis"))
 check(lowest<rest-.05 and w.motor.actual_speed<.01,"Bend knees while braking")
 await frames(25)
 check(absf(height("pelvis")-rest)<.022,"Release brake")
 var origin:=w.position
 w.field_sprinting=false
 Input.action_press("walk_back")
 var arc:=0.
 for i in 30:
  var before:=w.visual.rotation.y
  await physics_frame
  arc=maxf(arc,absf(wrapf(w.visual.rotation.y-before,-PI,PI)))
 check(arc<.22 and w.visual.basis.z.normalized().dot(Vector3.BACK)>.997,"Step through a reversal")
 check(w.position.z>origin.z+1.,"Turning never locks movement")
 Input.action_release("walk_back")
 await frames(36)
 w.gesture_at(w.position+Vector3.BACK*.45,Node3D.new())
 await frames(17)
 print("Sample: hand %.3f, hips %.3f, feet %.3f %.3f"%[height("hand.L"),height("pelvis"),foot("L").y,foot("R").y])
 check(height("hand.L")<.20 and height("pelvis")<rest-.2 and w.sample_model.visible,"Reach the ground")
 check(foot("L").y>.04 and foot("R").y>.04,"Keep feet above the ground")
 await frames(43)
 check(not w.sample_model and absf(height("pelvis")-rest)<.025,"Release sample")
 check(await fall(90,true,3.),"Moving hard landing rolls")
 check(w.vitals.shield<50,"A roll does not bypass damage")
 var start:=w.position
 var count:=0
 var min_head:=INF
 for i in 42:
  await physics_frame
  if w.motion.current!="Roll":continue
  count+=1;min_head=minf(min_head,height("head"))
  check(height("pelvis")>.06 and height("hand.L")>-.01 and height("head")>.06,"Body above ground during roll")
 print("Roll %d frames, %.2f m, minimum head joint %.3f m"%[count,w.position.x-start.x,min_head])
 check(count>=25 and count<=30 and w.motion.current=="Idle" and not w.motor.crouched,"One roll and free movement")
 check(not await fall(90,false,3.),"No forced movement after a vertical drop")
 await frames(24)
 check(not await fall(90,true,.8),"Ordinary ledge keeps the landing clip")
 await frames(24)
 check(not await fall(128,true,2.5),"No forced roll off a cliff")
 await frames(20)
 check(w.is_on_floor(),"No loss of footing at cliff")
 w.queue_free();await process_frame
 if errors.is_empty():print("PASS: ground transitions")
 quit(0 if errors.is_empty() else 1)
