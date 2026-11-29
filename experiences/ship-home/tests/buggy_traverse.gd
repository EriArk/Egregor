# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var home
var rover
var w
var pc
var failed:=false
var shots:=OS.get_environment("BUGGY_SHOTS")

func _initialize() -> void:run.call_deferred()

func check(ok:bool,label:String) -> bool:
 if not ok:push_error(label);failed=true
 return ok

func press(key:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=key;event.pressed=down;root.push_input(event,true)

func choose(id:String) -> bool:
 var selected:int=pc.items.find_custom(func(row):return row.id==id)
 if not check(pc.visible and selected>=0,"Missing menu row "+id):return false
 while pc.index!=selected:press(JOY_BUTTON_DPAD_DOWN if selected>pc.index else JOY_BUTTON_DPAD_UP)
 if not check(pc.action.visible and not pc.action.disabled,"Action unavailable "+id+" "+pc.action.text):return false
 press(JOY_BUTTON_B);return true

func axis(id:JoyAxis,value:float) -> void:
 var event:=InputEventJoypadMotion.new();event.axis=id;event.axis_value=value;Input.parse_input_event(event)
 Input.flush_buffered_events()

func drive(target:Vector3) -> bool:
 for i in 1450:
  if rover.distance(target)<3.5:break
  var local:Vector3=rover.to_local(rover.get_parent().to_global(rover.origin()+target))
  var error:=atan2(-local.x,local.z)
  axis(JOY_AXIS_TRIGGER_RIGHT,0.65 if absf(error)>0.5 else 1.0)
  axis(JOY_AXIS_LEFT_X,clampf(error*2,-1,1))
  await physics_frame
 axis(JOY_AXIS_TRIGGER_RIGHT,0);axis(JOY_AXIS_LEFT_X,0)
 return check(rover.distance(target)<5,"Unreachable by buggy: "+str(rover.position-rover.origin())+" -> "+str(target))

func photo(id:String) -> void:
 if shots=="":return
 RenderingServer.render_loop_enabled=true
 for i in 4:await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(shots+"/"+id+".jpg",0.93)==OK,"Screenshot "+id)
 RenderingServer.render_loop_enabled=false

func bay() -> void:
 home.walker.position=home.studio.service.targets["buggy-bay"]+Vector3(0,-0.45,0.6)
 press(JOY_BUTTON_B)
 if not pc.visible:home._interact()

func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://buggy-qa-"+str(Time.get_ticks_usec())
 home._load_profile("sample");home._pause(false)
 var descriptor:=OS.get_environment("BUGGY_AVATAR")
 if descriptor!="":home._appearance(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 rover=home.rover;w=home.flight.avionics.world;pc=home.computer
 if shots!="":RenderingServer.render_loop_enabled=false
 await process_frame
 home.flight.reset(6);home.store.berth=6;home.step_onto_pier(1)
 home.walker.global_position=home.flight.lab.to_global(home.flight.lab.FIELD_OFFICE+Vector3(0,-0.61,0.8))
 press(JOY_BUTTON_X)
 if not choose("field-traverse"):quit(1);return
 var meadow:=OS.get_environment("BUGGY_COAST")==""
 if meadow and not choose("field-status"):quit(1);return
 check(w.expedition.rover.pad==("meadow" if meadow else "coast") and w.passengers()==2,"Choose meadow with both scientists aboard")
 pc.close();home._outside(false)
 var flight=home.flight
 flight.reset(1);flight.destination=1;flight.avionics.target=1;flight.assisted=meadow
 flight.mode=flight.Mode.FLYING;flight.location=flight.landing_point(1)+Vector3.UP*6;flight.interact()
 if not check(flight.mode==flight.Mode.LANDING,"Landing clearance"):quit(1);return
 for i in 140:
  if flight.mode==flight.Mode.BERTH:break
  flight.tick(0.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
 home.store.berth=flight.berth;home.receive_arrivals()
 check(home.flight.location==home.flight.BERTHS[1]+(home.flight.coast.MEADOW_PAD if meadow else Vector3.ZERO),"Land at selected berth")
 bay()
 if not choose("hangar") or not check(rover.driving,"Launch from buggy bay · "+pc.notice.text):quit(1);return
 home.flight.interact();check(home.flight.mode==home.flight.Mode.BERTH,"Ship waits for its buggy")
 press(JOY_BUTTON_X)
 check(not rover.driving and rover.data().cargo=="hangar" and w.expedition.phase=="field","Early return stows buggy without completing charter")
 bay()
 if not choose("hangar"):quit(1);return
 for i in 8:await physics_frame
 axis(JOY_AXIS_TRIGGER_LEFT,1)
 for i in 12:await physics_frame
 check(rover.speed<0,"Left trigger reverses buggy");axis(JOY_AXIS_TRIGGER_LEFT,0)
 if not await drive(rover.clearing()):quit(1);return
 await photo("survey-drive")
 home.store.writable=false;press(JOY_BUTTON_X)
 check(rover.driving and rover.data().cargo=="instruments","Failed unloading keeps equipment aboard")
 home.store.writable=true;press(JOY_BUTTON_X)
 if not check(not rover.driving and home.field_camp.visible and rover.data().cargo=="sampling","Set up inland camp"):quit(1);return
 var camp=home.field_camp
 for i in w.Trip.KEYS.size():
  if not int(w.expedition.need)&(1<<i):continue
  var marker:Vector3=camp.markers[i].global_position
  home.walker.global_position=marker+Vector3(0,-0.50,1.75)
  home.kit.select_slot(1);home.walker.camera.global_position=marker+Vector3(0,0.36,1.25);home.walker.camera.h_offset=0;home.walker.camera.look_at(marker)
  var trigger:=InputEventJoypadMotion.new();trigger.axis=JOY_AXIS_TRIGGER_RIGHT;trigger.axis_value=1;root.push_input(trigger,true)
  home.kit.tick(2);trigger.axis_value=0;root.push_input(trigger,true)
 home.walker.global_position=camp.to_global(camp.DESK+Vector3(0,-0.6,0.95))
 press(JOY_BUTTON_X)
 if not choose("field-status") or not check(w.expedition.phase=="packed","Seal both samples"):quit(1);return
 pc.close();home.expedition_action("load");check(w.expedition.phase=="packed","No remote loading")
 if shots!="":
  var lens:=Camera3D.new();camp.add_child(lens)
  lens.position=Vector3(-6.3,3.0,11.4);lens.look_at(camp.to_global(Vector3(0,0.85,3.7)));lens.fov=57
  lens.make_current();home.game_hud.hide();await photo("survey-camp")
  home.walker.camera.make_current();home.game_hud.show();lens.queue_free()
 var saved:Vector3=rover.position
 home._load_profile("sample");home._pause(false);w=home.flight.avionics.world;bay()
 if not choose("hangar") or not check(rover.driving and rover.position.distance_to(saved)<0.2,"Restore buggy and sealed payload"):quit(1);return
 if not await drive(rover.garage()):quit(1);return
 home.store.writable=false;press(JOY_BUTTON_X)
 check(rover.driving and rover.data().cargo=="samples" and w.passengers()==0,"Failed return keeps buggy and samples")
 home.store.writable=true;press(JOY_BUTTON_X)
 check(not rover.driving and not home.outside and w.passengers()==2 and rover.data().cargo=="hangar","Stow buggy and load crew: %s · distance %.2f · driving %s · outside %s · seats %d · prompt %s · store %s"%[str(w.expedition),rover.distance(rover.garage()),rover.driving,home.outside,w.passengers(),rover.prompt(),home.store.error])
 home.flight.reset(6);home.store.berth=6;home.receive_arrivals();home.step_onto_pier(1)
 check(home.expedition_action("file").contains("paid") and w.captain_credits==w.Trip.TRAVERSE_FEE,"Single survey payment")
 check(w.valid_save(JSON.parse_string(JSON.stringify(w.snapshot()))),"Valid finished save")
 if not failed:print("PASS: buggy charter, landing choice, driving both ways, field instruments, scanner, cargo, save/restart, rollback and payment.")
 root.remove_child(home);home.free();quit(1 if failed else 0)
