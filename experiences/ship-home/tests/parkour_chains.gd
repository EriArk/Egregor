# SPDX-License-Identifier: GPL-3.0-or-later
extends "parkour.gd"
## Synthetic movement input, real capsule, SDK animation and suit energy.
func fresh() -> void:
 for key in ["walk_left","walk_forward","walk_back","run_key"]:Input.action_release(key)
 w.vitals.refill();w.field_sprinting=false;w.energy_delay=0.

func transfers() -> void:
 block(Vector3(100,1.65,90),Vector3(27,3.3,.5))
 block(Vector3(100,1.65,92.9),Vector3(27,3.3,.5))
 for sign_z in [-1.,1.]:
  fresh()
  if sign_z<0.:w.vitals.energy=0.;w.energy_delay=3.
  var energy:=w.vitals.energy
  await approach(90,91.45-.9*sign_z)
  await frames(20)
  check(w.parkour.mode=="wall_run","Establish wall run")
  Input.action_release("field_jump")
  await frames(3)
  var start:=w.position
  Input.action_press("field_jump")
  await frames(3)
  print("Kick ",w.parkour.mode," ",w.velocity," energy ",w.vitals.energy)
  check(w.parkour.mode=="wall_kick" and w.velocity.z*sign_z>4 and w.velocity.y>2.,"Push off wall into gap")
  check(w.vitals.energy==energy and w.motor.air_step_used,"Wall jump replaces one air step")
  await frames(24)
  print("Transfer ",w.position-start," ",w.parkour.mode," ",w.parkour.side)
  check(w.parkour.mode=="wall_run" and w.parkour.side==-sign_z and w.position.x>start.x+1.2,"Carry tangent to opposite wall")
  Input.action_release("field_jump");await frames(3);Input.action_press("field_jump")
  await frames(3)
  check(w.parkour.mode=="wall_kick" and w.velocity.z*sign_z< -4 and w.vitals.energy==energy,"Kick off the second wall")
  await frames(60)
  check(w.is_on_floor() and w.parkour.mode=="","No infinite wall chain")
 fresh()
 await approach(90,90.55);await frames(17)
 Input.action_release("field_jump");await frames(3)
 Input.action_press("field_jump");await frames(3);Input.action_release("field_jump")
 await frames(25)
 check(w.parkour.mode=="","Released jump does not transfer")

func launch() -> void:
 block(Vector3(97,.74,102),Vector3(2,1.48,4))
 for gap in [0,5]:
  fresh()
  await approach(94.8,102);await frames(19)
  Input.action_release("field_jump");Input.action_release("walk_right");await frames(4)
  check(w.parkour.mode=="hang","Grip before leap")
  var x:=w.position.x
  Input.action_press("field_crouch")
  if gap:await frames(gap)
  Input.action_press("field_jump");await frames(3)
  print("Leap ",gap," ",w.velocity," ",w.motor.gait," ",w.vitals.energy)
  check(w.motor.gait=="bullet_jump" and w.velocity.x< -17 and w.motion.current=="mobility/bullet_jump","Leap from grip including staggered press")
  Input.action_release("field_jump");Input.action_release("field_crouch")
  await frames(31)
  check(w.position.x<x-7.5 and w.vitals.energy==100,"Free launch without wall penetration")

func air() -> void:
 fresh()
 await approach(88,78);await frames(5)
 Input.action_release("field_jump");Input.action_release("walk_right")
 Input.action_press("walk_forward");Input.action_press("run_key")
 var start:=w.position
 await frames(4)
 print("Dash ",w.parkour.mode," ",w.velocity," ",w.vitals.energy)
 check(w.parkour.mode=="air_dash" and w.velocity.z< -12. and w.vitals.energy==100,"Directional air dash is free")
 Input.action_release("run_key");await frames(11)
 print("Dash travel ",w.position-start)
 check(w.position.z<start.z-2. and w.position.z>start.z-2.7,"Brief burst")
 Input.action_press("run_key");await frames(3)
 check(w.vitals.energy==100 and w.parkour.mode=="","One dash per flight")
 Input.action_release("run_key");Input.action_press("field_jump");await frames(3)
 check(w.velocity.y>2. and w.vitals.energy==100 and w.motor.air_step_used,"Preserve free second jump after dash")
 fresh()
 await approach(88,78);await frames(4)
 w.vitals.energy=0.;w.energy_delay=2;Input.action_press("run_key");await frames(3)
 check(w.parkour.mode=="air_dash" and w.vitals.energy==0.,"Air dash with empty suit")
 fresh()
 block(Vector3(90.78,1.7,73),Vector3(.2,3.4,4))
 await approach(88,73);await frames(4)
 Input.action_press("run_key");await frames(10)
 check(w.position.x<90.46 and w.parkour.mode=="","Sweep against a wall")
 fresh()
 await approach(88,68);await frames(5)
 Input.action_release("field_jump");Input.action_press("run_key");await frames(8)
 Input.action_press("field_crouch")
 for i in 40:
  await physics_frame
  if w.is_on_floor():break
 print("Touchdown ",w.motor.gait," ",w.motion.current," ",w.velocity)
 check(w.motor.gait=="slide" and w.motion.current=="mobility/slide","Dash to steering slide")
 Input.action_release("run_key");Input.action_release("field_crouch");await frames(48)
 check(w.motor.gait=="run" and not w.motor.crouched,"Resume running from slide")

func descent(x:float,slide:bool) -> void:
 fresh()
 for key in ["field_jump","field_crouch","walk_right"]:Input.action_release(key)
 w.stop_maneuvers();w.position=Vector3(x,3.,60.)
 await frames(4)
 Input.action_press("walk_right")
 if slide:Input.action_press("field_crouch")
 else:Input.action_press("run_key")
 for i in 43:
  await physics_frame
  if w.motor.landed:break
 print("Fall ",x," ",w.position," ",w.motor.gait," ",w.vitals.shield)
 check(w.motor.landed and w.vitals.shield<50,"Damage still applies")
 if x>120.:check(w.motor.gait not in ["roll","slide"],"Cliff blocks slide and roll")
 elif slide:check(w.motor.gait=="slide","Intentional slide outranks roll")
 else:check(w.motor.gait=="roll","Free fall still rolls after dash")

func cancel_and_resume() -> void:
 fresh()
 await approach(94.8,102);await frames(19)
 Input.action_release("field_jump");Input.action_release("walk_right");await frames(4)
 w.vitals.energy=0.;w.energy_delay=2.
 Input.action_press("field_crouch");Input.action_press("field_jump")
 await frames(4)
 check(w.motor.gait=="bullet_jump" and w.velocity.x< -15. and w.vitals.energy==0.,"Launch from grip at zero energy")
 Input.action_release("field_crouch");Input.action_release("field_jump")
 fresh()
 await approach(90,90.55);await frames(16)
 Input.action_release("field_jump");await frames(2)
 check(w.parkour.can_kick(),"Short re-press window")
 w.field_aiming=true;await frames(2);w.field_aiming=false
 check(not w.parkour.can_kick(),"Aim cancels contact window")
 fresh()
 await approach(90,69);await frames(4)
 Input.action_press("run_key");await frames(3)
 check(w.motor.gait=="air_dash","Dash begins")
 w.walking=false;await frames(2)
 check(w.parkour.mode=="" and not w.wake.visible,"Pause clears traversal and trail")
 w.walking=true
 await frames(28)
 check(not w.parkour.dash_used,"Floor renews dash")
 Input.action_release("field_jump");await frames(4)
 Input.action_press("field_jump");await frames(9)
 check(not w.parkour.dash_used and w.velocity.y>0.,"Holding sprint through takeoff never spends a dash")
 Input.action_release("field_jump")
 fresh()
 await approach(90,92.35);await frames(18)
 await process_frame
 check(w.camera.current and w.camera_occludes_avatar and not w.visual.visible,"Active spring arm hides close head")
 var observer:=Camera3D.new()
 root.add_child(observer);observer.make_current()
 await frames(3);await process_frame
 check(w.visual.visible and not w.camera_occludes_avatar,"Inactive spring arm cannot hide body from observer")
 w.camera.make_current();observer.queue_free()

func run() -> void:
 if not prepare():return
 for action in ["field_crouch","field_jump","field_jet","run_key"]:
  if not InputMap.has_action(action):InputMap.add_action(action)
 w.field_controls=true
 await transfers()
 await launch()
 await air()
 await descent(90.,true)
 await descent(128.,true)
 await descent(90.,false)
 await cancel_and_resume()
 print("PARKOUR CHAINS: ","PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))
