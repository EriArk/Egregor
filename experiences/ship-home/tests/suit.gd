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

# Exercise both action maps. With a controller present, keyboard movement
# is read from walk_key_* so an idle pad cannot release a held key.
func walk_back(down:bool) -> void:
 var event:=InputEventKey.new()
 event.keycode=KEY_S;event.physical_keycode=KEY_S;event.pressed=down
 Input.parse_input_event(event);Input.flush_buffered_events()

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.disconnect_host()
 ship.store.directory="user://suit-test-"+str(Time.get_ticks_usec());ship._load_profile("pilot");ship._pause(false)
 var w=ship.walker
 var v=w.vitals
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():
  check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"SDK avatar loads")
 await frames(12)
 check(w.is_on_floor() and ship.suit_hud.visible,"Suit HUD on deck")
 var overlay=ship.suit_hud
 check(overlay.mouse_filter==Control.MOUSE_FILTER_IGNORE and overlay.readings==PackedInt32Array([100,50,100,40]),"Initial gauges and touch passthrough")
 v.configure(100,12);overlay.sync()
 check(overlay.armor==12 and overlay.capacity==PackedFloat32Array([100,0,0,0]),"A suit without secondary pools reserves no gauges")
 v.configure(100,25,50,100,40);overlay.sync()
 button(JOY_BUTTON_A,true);await frames(3)
 check(w.position.y>0.08,"Ordinary jump with south face button")
 button(JOY_BUTTON_A,false);await frames(42)
 walk_back(true);await frames(12)
 button(JOY_BUTTON_LEFT_SHOULDER,true);await frames(13)
 check(w.motor.gait=="slide" and w.motor.crouched,"Running crouch starts a slide")
 button(JOY_BUTTON_A,true);await frames(2)
 check(w.motor.gait=="bullet_jump" and is_equal_approx(v.energy,100),"Bullet jump keeps full energy")
 if w.motion:check(w.motion.current=="mobility/bullet_jump","SDK bullet jump pose on active rig")
 button(JOY_BUTTON_A,false);button(JOY_BUTTON_LEFT_SHOULDER,false);walk_back(false)
 ship.foot.ability=1
 button(JOY_BUTTON_RIGHT_SHOULDER,true);await frames(17)
 check(not w.pad_jet,"The modifier alone must never fire the jetpack")
 button(JOY_BUTTON_A,true);await frames(10)
 check(w.motor.gait=="jetpack" and v.energy==100 and ship.suit_hud.stance=="Jetpack","Held south button powers jets and HUD")
 button(JOY_BUTTON_A,false);check(not w.pad_jet,"Release south stops thrust");button(JOY_BUTTON_RIGHT_SHOULDER,false);await frames(38)
 w.damage(75)
 overlay.sync(.016)
 check(overlay.readings[1]==0 and overlay.readings[0]==80 and overlay.trail==Vector2(100,50),"Damage updates numbers immediately and holds both old levels")
 for step in 50:overlay.sync(.016)
 check(overlay.trail==Vector2(80,0) and overlay.impact==0,"Impact trace expires")
 check(v.shield==0 and is_equal_approx(v.health,80),"Shield absorbs first and armor mitigates hull impact")
 ship.foot.ability=0
 button(JOY_BUTTON_RIGHT_SHOULDER,true);await frames(24);button(JOY_BUTTON_RIGHT_SHOULDER,false)
 check(v.shield==0 and not w.pad_jet,"Previewing powers does not spend mana or fire jets")
 button(JOY_BUTTON_RIGHT_SHOULDER,true);button(JOY_BUTTON_X,true);await frames(2);button(JOY_BUTTON_X,false);button(JOY_BUTTON_RIGHT_SHOULDER,false)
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
 v.energy=0.;w.energy_delay=1.
 button(JOY_BUTTON_LEFT_SHOULDER,true);await frames(2);button(JOY_BUTTON_A,true);await frames(2)
 check(w.motor.gait=="bullet_jump" and v.energy==0.,"Empty suit can still leap")
 button(JOY_BUTTON_A,false);button(JOY_BUTTON_LEFT_SHOULDER,false)
 ship.queue_free();await process_frame;await process_frame
 print("SUIT ","PASS" if problems.is_empty() else problems)
 quit(int(not problems.is_empty()))
