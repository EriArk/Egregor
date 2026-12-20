# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run against Ship Home or a packaged desktop project with isolated user data.
var ship
var coach
var failures:Array[String]=[]

func _initialize() -> void:run.call_deferred()

func check(condition:bool,message:String) -> void:
 if not condition:
  failures.append(message);push_error(message)

func pad(key:int) -> void:
 for pressed in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=key;event.pressed=pressed
  root.push_input(event,true)

func tick() -> void:coach._process(.1)
func advance(seconds:float) -> void:
 for i in ceili(seconds*20):ship.flight.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,false)
 tick()

func arrive() -> void:
 for i in 5000:
  if not ship.flight.autopilot.active():break
  ship.flight.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
 tick()
 check(not ship.flight.autopilot.active(),"Approach finished")

func run() -> void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 var id:="school-"+str(Time.get_ticks_usec())
 ship.store.directory="user://"+id;ship._load_profile(id);ship._pause(false)
 coach=ship.training
 var f=ship.flight
 var a=f.avionics
 var h=ship.instruments
 var w=ship.walker
 var menu=ship.menu
 tick()
 check(coach.intro and coach.lesson=="","Intro offers a choice")
 var desktop=root.get_node_or_null("GameDisplay")
 if desktop and desktop.bindings:
  desktop.request_training=true;tick()
  check(not desktop.request_training and menu.page=="training","Title opens lessons once")
  menu.back();ship._pause(false)
 pad(JOY_BUTTON_START)
 for i in 4:pad(JOY_BUTTON_DPAD_DOWN)
 pad(JOY_BUTTON_B)
 check(paused and menu.page=="training" and menu.highlighted==0,"Training in pause")
 pad(JOY_BUTTON_B);tick()
 check(not paused and coach.lesson=="walk" and coach.step==0,"Begin walking")
 w.mouse_look(Vector2(180,0));tick()
 check(coach.step==1,"Real camera movement")
 pad(JOY_BUTTON_START);menu.open_training();menu.begin_lesson("walk")
 check(coach.step==1,"Resume step after pause")
 ship._pause(true);menu.open_training();menu.stop_training();ship._pause(false)
 check(coach.lesson=="" and not coach.visible and coach.done.is_empty(),"Stop without credit")
 coach.begin("walk");w.yaw+=.5;tick()
 w.is_moving=true;w.position.x+=1.25;tick()
 check(coach.step==2,"Walk before jumping")
 w.is_moving=false;w.velocity.y=2;tick();w.velocity=Vector3.ZERO
 check("walk" in coach.done,"Jump after walking")
 coach.begin("deck")
 ship._open_quick();ship._visit("computer");tick();ship.computer.close()
 check(coach.step==1,"Visit ship computer")
 ship._open_quick();ship._visit("pilot");tick()
 check(w.seated and "deck" in coach.done,"Reach pilot seat")
 coach.begin("power");pad(JOY_BUTTON_RIGHT_STICK);tick()
 pad(JOY_BUTTON_A);pad(JOY_BUTTON_DPAD_DOWN);tick()
 check(coach.step==2 and h.page=="Power","Scope and power panel")
 pad(JOY_BUTTON_DPAD_RIGHT);tick();pad(JOY_BUTTON_A)
 check("power" in coach.done,"Power actually moved")
 coach.begin("flight");tick()
 if desktop and desktop.bindings:
  ship.prompts.gamepad=false
  var original:Array=desktop.bindings.slots[1].duplicate()
  check(desktop.bindings.bind(1,15,KEY_K),"Rebind pilot action")
  tick();check(coach.cue[0]=="K","Coach follows remapped pilot key")
  check(desktop.bindings.save(1,original),"Restore pilot key")
 pad(JOY_BUTTON_B);advance(2)
 for i in 20:f.tick(.05,Vector2(.9,0),0,0,Vector2.ZERO,false)
 tick()
 f.throttle=.25;advance(.45)
 check(coach.step==3,"Thrust follows turn")
 Input.action_press("pilot_brake")
 for i in 35:f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,true)
 tick();Input.action_release("pilot_brake")
 check("flight" in coach.done,"Full stop required")
 f.reset(0)
 coach.begin("local");tick()
 check(coach.destination<0 and coach.step==0,"Default target cannot pass the route lesson")
 pad(JOY_BUTTON_DPAD_UP);tick();pad(JOY_BUTTON_B);tick()
 check(h.page=="Local","Explore the atlas")
 h.chart.focus=0;pad(JOY_BUTTON_B);tick()
 check(coach.destination<0,"Same pad rejected")
 pad(JOY_BUTTON_DPAD_UP);pad(JOY_BUTTON_B);h.chart.focus=1;pad(JOY_BUTTON_B);tick()
 check(coach.destination==1 and coach.step==1,"Set course to an island")
 pad(JOY_BUTTON_B);advance(2)
 check(f.mode==f.Mode.FLYING and coach.step==2,"Launch and wait for flight")
 pad(JOY_BUTTON_B);advance(2)
 check(f.autopilot.active(),"Autopilot engaged")
 pad(JOY_BUTTON_B);tick()
 check(not f.autopilot.active() and coach.destination==1,"Take over without losing the lesson")
 pad(JOY_BUTTON_B);arrive()
 check(f.in_approach(1) and a.permit<0 and coach.step==3,"Island approach needs no clearance")
 pad(JOY_BUTTON_B);tick()
 check(h.page=="Landing" and f.mode==f.Mode.FLYING,"Choose an approach without completing the lesson")
 pad(JOY_BUTTON_B);advance(.4);pad(JOY_BUTTON_B);tick()
 check(f.mode==f.Mode.FLYING and not "local" in coach.done,"Aborted landing cannot count")
 pad(JOY_BUTTON_B);pad(JOY_BUTTON_B);advance(12)
 check("local" in coach.done and f.berth==1,"Island touchdown")
 coach.begin("region")
 pad(JOY_BUTTON_DPAD_UP);pad(JOY_BUTTON_DPAD_RIGHT);pad(JOY_BUTTON_B)
 check(h.chart.region==1 and h.page=="Local","Select another region")
 h.chart.focus=2;pad(JOY_BUTTON_B);tick()
 check(a.arrival_target==2 and coach.destination==2,"Plot route to Prism Anchorage")
 pad(JOY_BUTTON_A);pad(JOY_BUTTON_A);pad(JOY_BUTTON_B);advance(2)
 pad(JOY_BUTTON_B);arrive()
 if a.charge>0:advance(6)
 check(a.sector==1 and coach.destination==2 and a.permit<0 and f.guiding_to_pad(),"Flight across regions")
 pad(JOY_BUTTON_B);tick()
 check(a.permit==2 and f.mode==f.Mode.FLYING,"Request pad before docking")
 if not f.in_approach(2):pad(JOY_BUTTON_B);arrive()
 f.assisted=false;tick()
 check(coach.step==3 and not f.clearance().is_empty(),"Manual touchdown still needs a close approach")
 f.assisted=true;tick()
 pad(JOY_BUTTON_B);pad(JOY_BUTTON_B);advance(12)
 check(f.berth==2 and "region" in coach.done,"Touchdown at the plotted station")
 coach.begin("scanner");tick()
 check(coach.lesson=="scanner" and coach.step==0,"No scanner credit from cockpit")
 ship._leave_pilot();await preload("helm_wait.gd").settle(w);ship._outside(true);tick()
 if OS.has_environment("SHIP_TEST_DESCRIPTOR"):
  var appearance=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR")))
  appearance["profile"]=id;ship._appearance(appearance)
  ship.kit.select_slot(1);tick()
  w.field_aiming=true;tick();tick()
  check(coach.step==3 and not "scanner" in coach.done,"Equipping and focusing alone cannot pass")
  ship.kit.locked="orchard-pier";ship.kit.held=true;tick()
  ship.kit.record("orchard-pier");ship.kit.held=false;tick()
  check("scanner" in coach.done and ship.store.field_scans.has("orchard-pier"),"Field reading saved")
 ship._load_profile(id+"-other");tick()
 check(coach.done.is_empty() and coach.lesson=="","Profile change clears active lesson and badges")
 ship._load_profile(id);tick()
 check("local" in coach.done and "region" in coach.done and not coach.intro,"Completion persists per pilot")
 ship.queue_free();await process_frame
 print("PILOT TRAINING: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
