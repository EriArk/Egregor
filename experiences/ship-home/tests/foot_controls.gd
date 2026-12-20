# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]
func check(ok:bool,text:String) -> void:
 if not ok:errors.append(text);push_error(text)
func key(button:int,down:bool) -> void:
 var e:=InputEventJoypadButton.new();e.button_index=button;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
func tap(button:int) -> void:
 key(button,true);key(button,false)
func frames(n:int) -> void:
 for i in n:await physics_frame
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://foot-test-"+str(Time.get_ticks_usec());h._load_profile("foot");h._pause(false)
 var w:ShipWalker=h.walker;await frames(12)
 tap(JOY_BUTTON_LEFT_STICK);await frames(2)
 check(w.field_sprinting,"L3 stays armed at neutral")
 Input.action_press("walk_key_back");Input.action_press("walk_back");await frames(9);tap(JOY_BUTTON_LEFT_SHOULDER);await frames(2)
 check(w.motor.gait=="roll","Brief LB rolls");Input.action_release("walk_back");Input.action_release("walk_key_back");await frames(38)
 key(JOY_BUTTON_DPAD_DOWN,true);await frames(2)
 check(h.foot.wheel and h.foot.visible and w.gear_open,"Gear wheel owns stick")
 Input.action_press("walk_key_forward");Input.action_press("walk_forward");await frames(2);Input.action_release("walk_key_forward");Input.action_release("walk_forward");key(JOY_BUTTON_DPAD_DOWN,false)
 check(h.editing and not h.foot.wheel,"Wheel enters decoration");h._edit(false)
 key(JOY_BUTTON_DPAD_DOWN,true);tap(JOY_BUTTON_Y);key(JOY_BUTTON_DPAD_DOWN,false)
 check(h.kit.slot==h.kit.WAND and not h.foot.wheel,"Draw the wand on deck")
 tap(JOY_BUTTON_DPAD_UP);check(is_instance_valid(h.foot.marker),"Tap sets marker")
 key(JOY_BUTTON_DPAD_UP,true);await frames(32);key(JOY_BUTTON_DPAD_UP,false)
 check(h.foot.marker==null,"Hold clears marker")
 w.position=Vector3(0,.08,-2.4);tap(JOY_BUTTON_X)
 await preload("helm_wait.gd").settle(w)
 check(w.seated,"West uses helm")
 tap(JOY_BUTTON_B);check(h.flight.mode==h.flight.Mode.DEPARTING,"East launches from helm")
 h._leave_pilot();await preload("helm_wait.gd").settle(w);h.flight.reset(1);h._outside(true)
 w.position=h.flight.to_global(h.flight.landing_point(1))+Vector3(5,0,0)
 tap(JOY_BUTTON_Y);check(h.kit.slot==3,"North equips weapon")
 tap(JOY_BUTTON_RIGHT_STICK);check(h.kit.pulses==9,"R3 fires charged pulse")
 if h._station()=="":tap(JOY_BUTTON_X);check(h.kit.recharge>0,"Context reload")
 key(JOY_BUTTON_Y,true);await frames(29);key(JOY_BUTTON_Y,false)
 check(h.kit.slot==3,"Hold and release at centre cancels")
 key(JOY_BUTTON_Y,true);await frames(3)
 check(h.foot.wheel and h.foot.choices.size()==6 and h.kit.badge.visible==false,"Tool-only wheel")
 Input.action_press("look_up");await frames(3);key(JOY_BUTTON_Y,false);Input.action_release("look_up")
 check(h.kit.slot==0,"Up on the tool wheel stows gear")
 for i in 3:tap(JOY_BUTTON_Y)
 check(h.kit.slot==h.kit.WAND and w.equipment.equipped_model()!=null,"Reach the wand from empty hands on a fresh landing")
 h.kit.stow()
 key(JOY_BUTTON_DPAD_DOWN,true);tap(JOY_BUTTON_Y);key(JOY_BUTTON_DPAD_DOWN,false)
 check(h.kit.slot==h.kit.WAND and not h.foot.wheel,"Instant wand shortcut on shore")
 check(not h.paused,"Gameplay buttons did not open Start")
 h.queue_free();await process_frame;print("FOOT CONTROLS: ","PASS" if errors.is_empty() else str(errors));quit(int(not errors.is_empty()))
