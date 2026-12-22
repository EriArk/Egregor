# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
var menu
var coach

func walk(active:bool):
 for k in ["walk_forward","walk_key_forward"]:
  if active:Input.action_press(k)
  else:Input.action_release(k)

func exercise(c):
 var id:String=c.drill
 await frames(7)
 check(c.pilot.is_on_floor(),"Simulator floor · "+id)
 if c.choice!="trial" and id in ["grip","cross","sandbox"]:await shot("holo-"+id)
 walk(true)
 match id:
  "stride":
   tap(JOY_BUTTON_LEFT_STICK);await frames(23);key(JOY_BUTTON_LEFT_SHOULDER,true)
  "rail":
   await frames(43);key(JOY_BUTTON_A,true)
  "grip","spring":
   await frames(36);key(JOY_BUTTON_A,true);await frames(27)
   key(JOY_BUTTON_A,false);walk(false);await frames(7)
   if id=="spring":key(JOY_BUTTON_LEFT_SHOULDER,true)
   key(JOY_BUTTON_A,true)
  "dash":
   await frames(10);key(JOY_BUTTON_LEFT_SHOULDER,true);key(JOY_BUTTON_A,true);await frames(5)
   key(JOY_BUTTON_LEFT_SHOULDER,false);key(JOY_BUTTON_A,false);await frames(7)
   tap(JOY_BUTTON_LEFT_STICK);await frames(6);key(JOY_BUTTON_LEFT_SHOULDER,true)
  "cross":
   await frames(14);key(JOY_BUTTON_A,true);await frames(22)
   key(JOY_BUTTON_A,false);await frames(3);key(JOY_BUTTON_A,true)
 for i in 97:
  await physics_frame
  if c.complete or c.delay>0:break
 print(id," ",c.pilot.position," ",c.pilot.motor.gait," ",c.phase," ",c.complete," ",c.delay)
 walk(false);key(JOY_BUTTON_A,false);key(JOY_BUTTON_LEFT_SHOULDER,false)
 check(c.complete or c.delay>0,"Real traversal "+id)
 await frames(45)

func run():
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.appearance_changed.disconnect(h._appearance)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://academy-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false)
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="" and out!="":h.fitting.live_descriptor=JSON.parse_string(FileAccess.get_file_as_string(descriptor))
 w=h.walker;menu=h.menu;coach=h.training
 await frames(9)
 h._pause(true);menu.open_training();coach.begin("deck")
 var old=w.position;var suit=w.suit_state();var fuel=h.flight.avionics.fuel
 menu.switch_training(3);await frames(4);await shot("parkour")
 for id in coach.DRILLS:
  menu.begin_lesson(id)
  var c=menu.course
  check(paused and c.pilot.get_world_3d()!=w.get_world_3d(),"Pause and separate space")
  if id=="sandbox":
   await frames(7);await shot("holo-sandbox")
   c.pilot.position.y=-3;await frames(6)
   check(c.pilot.is_on_floor(),"Fall resets checkpoint")
  elif id=="trial":
   for i in c.RUN.size():
    if c.index!=i:break
    await exercise(c)
   check(c.complete and coach.record>0,"Time trial")
  else:await exercise(c)
  tap(JOY_BUTTON_START);await frames(2)
  check(menu.page=="training" and paused and coach.lesson=="deck","Leave restores menu and earlier lesson")
  check(w.position==old and w.suit_state()==suit and fuel==h.flight.avionics.fuel,"World isolated")
 coach._switch_pilot()
 check(coach.record>0 and coach.done.size()==7,"Profile progress")
 h._pause(false)
 print("ACADEMY: ","PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
