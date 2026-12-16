# SPDX-License-Identifier: GPL-3.0-or-later
extends "stride.gd"
## Use the real movement actions, surface speed, collision capsule and suit.
func run() -> void:
 if not prepare():return
 if not InputMap.has_action("run_key"):InputMap.add_action("run_key")
 await frames(8)
 w.field_sprinting=true
 await frames(20)
 check(w.vitals.energy==100 and w.field_sprinting,"L3 at idle stays armed and free")
 Input.action_press("walk_forward")
 await frames(23)
 check(w.motor.gait=="sprint" and absf(w.motor.actual_speed-7.4)<.04,"Full sprint")
 var initial:=w.vitals.energy
 await frames(60)
 check(absf(initial-w.vitals.energy-16)<.02,"One second of powered stride")
 Input.action_release("walk_forward")
 initial=w.vitals.energy
 await frames(10)
 check(w.vitals.energy==initial,"Braking does not cost energy")
 var wall:=StaticBody3D.new();root.add_child(wall)
 var hit:=CollisionShape3D.new();hit.shape=BoxShape3D.new();hit.shape.size=Vector3(4,6,.1)
 wall.add_child(hit);wall.position=w.position+Vector3.FORWARD*.304
 Input.action_press("walk_forward")
 await frames(25)
 check(w.vitals.energy==initial and w.motor.actual_speed<.1,"Blocked sprint costs nothing")
 wall.position.z-=25;w.field_sprinting=false
 Input.action_press("run_key");w.vitals.energy=2.
 await frames(30)
 check(w.winded and w.motor.gait=="run" and w.vitals.energy<.27,"Tired runner returns to a jog")
 Input.action_release("walk_forward")
 await frames(60)
 check(w.vitals.energy<1,"Recovery delay")
 await frames(66)
 check(w.vitals.energy>7 and w.winded,"No stuttering as energy returns")
 Input.action_release("run_key")
 await frames(85)
 check(not w.winded and w.vitals.energy>=20,"Sprint available again")
 w.vitals.refill()
 var takeoff:=w.position
 Input.action_press("walk_forward");Input.action_press("suit_crouch");Input.action_press("suit_jump")
 await frames(2)
 check(w.motor.gait=="bullet_jump" and w.motor.actual_speed>18 and w.vitals.energy==82,"Immediate impulse and single debit")
 Input.action_release("suit_crouch");Input.action_release("suit_jump");Input.action_release("walk_forward")
 var peak:=0.
 for n in 55:
  await physics_frame
  peak=maxf(peak,w.position.y-takeoff.y)
  if w.is_on_floor():break
 var travel:=takeoff.z-w.position.z
 print("Leap %.2f m, apex %.2f m, touchdown %.2f m/s"%[travel,peak,w.motor.actual_speed])
 check(w.is_on_floor() and travel>9 and travel<10.5 and peak>.9 and peak<1.1,"Controlled landing at range")
 check(w.motor.actual_speed<9 and w.vitals.energy==82,"Coast into landing without repeat charge")
 await frames(30)
 wall.position=w.position+Vector3.FORWARD*1.7
 Input.action_press("walk_forward");Input.action_press("suit_crouch");Input.action_press("suit_jump")
 await frames(12)
 check(w.position.z>wall.position.z+.24 and w.motor.gait!="bullet_jump","Wall interrupts leap without tunnelling")
 Input.action_release("suit_crouch");Input.action_release("suit_jump");Input.action_release("walk_forward")
 w.queue_free();await process_frame
 if errors.is_empty():print("PASS: sprint budget, recovery, leap envelope and impact")
 quit(0 if errors.is_empty() else 1)
