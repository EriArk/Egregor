# SPDX-License-Identifier: GPL-3.0-or-later
extends "stride.gd"

func run()->void:
 if not prepare():return
 for action in ["field_crouch","field_jump","field_jet","run_key"]:
  if not InputMap.has_action(action):InputMap.add_action(action)
 var seen:=[]
 w.performed.connect(func(act):seen.append(act))
 for mode in [false,true]:
  var key:="field_jump" if mode else "suit_jump"
  w.field_controls=mode
  w.require_neutral=false
  w.vitals.energy=0.;w.energy_delay=3.
  await frames(9)
  check(w.is_on_floor(),"Start grounded")
  Input.action_press(key)
  await frames(10)
  check(not w.motor.air_step_used and not w.is_on_floor(),"Holding jump does not repeat")
  Input.action_release(key);await frames(3)
  var point:=Walker.AirSeal.sole(w.skeleton,w.global_position)
  var before:=w.global_position.y
  Input.action_press(key);await frames(3)
  check(w.motor.air_step_used and w.velocity.y>2. and w.vitals.energy==0.,"Fresh second tap at zero charge")
  var seal:=w.get_node_or_null("AirSeal")
  check(seal!=null and seal.global_position.distance_to(point)<.044,"Under the lower foot before takeoff")
  Input.action_release(key);await frames(2)
  var velocity:=w.velocity.y
  Input.action_press(key);await frames(3)
  check(w.global_position.y>before+.20 and w.velocity.y<velocity and seen.count(&"air_step")==1,"No third impulse")
  check(seal!=null and seal.global_position.distance_to(point)<.044,"Imprint stays in world space")
  Input.action_release(key);await frames(43)
  check(w.is_on_floor() and not w.motor.air_step_used and not w.has_node("AirSeal"),"Rearm and release visual")
  seen.clear()
 print("DOUBLE JUMP ", "PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))
