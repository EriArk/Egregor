# SPDX-License-Identifier: GPL-3.0-or-later
extends "stride.gd"

func approach(sprint:bool) -> void:
 for action in ["walk_forward","field_crouch","field_jump"]:
  Input.action_release(action)
 w.stop_maneuvers()
 w.position=Vector3(90,.01,90)
 w.field_sprinting=sprint
 await frames(6)
 Input.action_press("walk_forward")
 await frames(22)
 check(w.is_on_floor(),"Run-up stays on flat ground")

func leap(second:bool) -> void:
 await approach(false)
 await process_frame
 var start:=w.position
 var peak:=0.
 var first_peak:=0.
 Input.action_press("field_jump")
 for i in 90:
  await physics_frame
  Input.action_release("field_jump")
  peak=maxf(peak,w.position.y-start.y)
  if second and first_peak==0. and w.velocity.y<=0. and not w.is_on_floor():
   first_peak=peak
   Input.action_press("field_jump")
  if w.motor.landed:break
 var reach:=start.z-w.position.z
 print("REACH jump second=",second," height=%.3f range=%.3f extra=%.3f"%[peak,reach,peak-first_peak])
 check(w.is_on_floor(),"Return to ground")
 check(peak-first_peak>=.59 and peak-first_peak<.9,"Each takeoff clears a low obstacle")
 if second:check(first_peak>=.69,"Second jump follows the first apex")
 check(reach>=(3.05 if second else 1.80),"Forward reach while jogging")

func slide(sprint:bool) -> void:
 await approach(sprint)
 await process_frame
 var start:=w.position.z
 Input.action_press("field_crouch")
 for i in 3:
  await physics_frame
  if w.motor.gait=="slide":break
  start=w.position.z
 check(w.motor.gait=="slide","Slide starts on the crouch edge")
 var speed:=w.motor.actual_speed
 var last:=w.position.z
 for i in 58:
  await physics_frame
  if w.motor.gait!="slide":break
  last=w.position.z
 var reach:=start-last
 print("REACH slide sprint=",sprint," entry=%.3f range=%.3f"%[speed,reach])
 check(speed>=(7.3 if sprint else 6.),"Positive slide entry without losing sprint speed")
 check(reach>=(3.35 if sprint else 2.65) and reach<4.,"Slide reach")
 check(w.motor.gait!="slide" and w.is_on_floor(),"Slide ends under control")

func run() -> void:
 if not prepare():return
 for action in ["field_crouch","field_jump","field_jet","run_key"]:
  if not InputMap.has_action(action):InputMap.add_action(action)
 w.field_controls=true
 w.vitals.energy=0.;w.energy_delay=20.
 await leap(false)
 await leap(true)
 await slide(false)
 await slide(true)
 check(w.vitals.energy==0.,"Traversal with an empty energy bar")
 print("MOVEMENT REACH ", "PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))
