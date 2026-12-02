# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var problems:Array[String]=[]

func check(ok:bool,message:String) -> void:
 if not ok:problems.append(message);push_error(message)

func frames(count:int) -> void:
 for i in count:await physics_frame

func button(index:int,down:bool) -> void:
 var event:=InputEventJoypadButton.new()
 event.button_index=index;event.pressed=down
 Input.parse_input_event(event);Input.flush_buffered_events()

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.disconnect_host()
 ship.store.directory="user://suit-test";ship._load_profile("pilot");ship._pause(false)
 var w=ship.walker
 var v=w.vitals
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():
  check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"SDK avatar loads")
 await frames(12)
 check(w.is_on_floor() and ship.suit_hud.visible,"Suit HUD on deck")
 button(JOY_BUTTON_A,true);await frames(3)
 check(w.position.y>0.08,"Ordinary jump with south face button")
 button(JOY_BUTTON_A,false);await frames(42)
 Input.action_press("walk_back");await frames(12)
 button(JOY_BUTTON_LEFT_SHOULDER,true);await frames(13)
 check(w.motor.gait=="slide" and w.motor.crouched,"Running crouch starts a slide")
 button(JOY_BUTTON_A,true);await frames(2)
 check(w.motor.gait=="bullet_jump" and is_equal_approx(v.energy,82),"Bullet jump accepted and billed once")
 if w.motion:check(w.motion.current=="mobility/bullet_jump","SDK bullet jump pose on active rig")
 button(JOY_BUTTON_A,false);button(JOY_BUTTON_LEFT_SHOULDER,false);Input.action_release("walk_back")
 button(JOY_BUTTON_RIGHT_SHOULDER,true);button(JOY_BUTTON_X,true);await frames(10)
 check(w.motor.gait=="jetpack" and v.energy<81 and ship.suit_hud.stance=="Jetpack","Held west button powers jets and HUD")
 button(JOY_BUTTON_X,false);button(JOY_BUTTON_RIGHT_SHOULDER,false);await frames(38)
 w.damage(75)
 check(v.shield==0 and is_equal_approx(v.health,80),"Shield absorbs first and armor mitigates hull impact")
 button(JOY_BUTTON_RIGHT_SHOULDER,true);button(JOY_BUTTON_A,true);await frames(2);button(JOY_BUTTON_A,false);button(JOY_BUTTON_RIGHT_SHOULDER,false)
 check(is_equal_approx(v.shield,25) and v.mana<31,"Shield pulse spends mana")
 var capture:=OS.get_environment("SHIP_SUIT_CAPTURE")
 if capture!="" and DisplayServer.get_name()!="headless":
  await process_frame;await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(capture)==OK,"Save Odin HUD capture")
 ship._open_quick();button(JOY_BUTTON_X,true);await frames(10)
 check(ship.quick.visible and not ship.suit_hud.visible and w.motor.gait!="jetpack","Station picker owns input")
 ship._close_quick();await frames(5)
 check(w.motor.gait!="jetpack","Closing a menu with thrust held requires release")
 button(JOY_BUTTON_X,false);await frames(2)
 check(ship.store.save(ship.rows),"Save suit with home")
 var saved:Dictionary=w.suit_state()
 ship._load_profile("second");check(v.health==100 and v.energy==100,"Separate owner gets own vitals")
 ship._load_profile("pilot");check(is_equal_approx(v.health,saved.health) and is_equal_approx(v.energy,saved.energy),"Suit survives owner switch")
 var bed:Node3D
 for anchor in get_nodes_in_group("ship_rest"):
  if anchor.get_meta("rest")=="bed":bed=anchor;break
 check(bed!=null,"Ship has a usable bunk")
 if bed:
  w.rest_at(bed);await frames(12)
  check(v.health>saved.health and ship.suit_hud.stance=="Resting","Bed restores health and HUD shows rest")
  w.finish_rest()
 w.damage(2000);check(v.health==v.max_health and w.position.distance_to(Vector3(0,0.08,-0.55))<0.1,"Defeat recovers at cabin entry")
 # Test a real landing on the exterior pad with depleted shields.
 ship.flight.reset(0);ship._outside(true);w.stop_maneuvers()
 w.position=Vector3(9.75,ship.flight.GROUND_Y+8,2);v.try_spend(&"energy",99)
 w.damage(50)
 await frames(75)
 check(w.is_on_floor() and v.health<100,"Hard landing damages the suit on a station pad")
 button(JOY_BUTTON_LEFT_SHOULDER,true);await frames(2);button(JOY_BUTTON_A,true);await frames(2)
 check(w.motor.gait!="bullet_jump" and v.energy>=0,"Insufficient energy rejects leap")
 button(JOY_BUTTON_A,false);button(JOY_BUTTON_LEFT_SHOULDER,false)
 ship.queue_free();await process_frame;await process_frame
 print("SUIT ","PASS" if problems.is_empty() else problems)
 quit(int(not problems.is_empty()))
