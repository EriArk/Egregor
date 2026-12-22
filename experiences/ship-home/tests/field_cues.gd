# SPDX-License-Identifier: GPL-3.0-or-later
extends "eva.gd"
## Exercise the HUD through the viewport, including release after a target change.
var p
var output:=OS.get_environment("SHIP_SCENERY_SHOTS")

func capture(label:String) -> void:
 if output=="" or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(output.path_join(label+".jpg"),.95)==OK,label)

func touch(down:bool,index:=1) -> void:
 var event:=InputEventScreenTouch.new()
 event.pressed=down;event.index=index;event.position=p.bubble.get_global_rect().get_center()
 root.push_input(event,true)

func cue(key:String) -> void:
 check(p.focus_id==key and p.bubble.is_visible_in_tree(),"Prompt "+key+" got "+p.focus_id)
 check(p.get_global_rect().encloses(p.bubble.get_global_rect()),"Prompt in bounds")
 if p.strip.visible:check(not p.bubble.get_global_rect().intersects(p.strip.get_global_rect()),"Clear of controls")

func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://cues-"+str(Time.get_ticks_usec());h._load_profile("pilot");h._pause(false)
 w=h.walker;r=h.echoes;e=h.eva;p=h.prompts
 var f=h.flight;var a=f.avionics;var plant=a.plant
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":h._appearance(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 f.reset(0);await frames(10)
 plant.health[plant.SHIELD]=32.
 check(h.approach_station(plant.SHIELD),"Walk to shield")
 await frames(6)
 check("Repair options" in p.bubble.text,"Damaged generator announces repair")
 tap(JOY_BUTTON_X)
 for i in 45:
  await physics_frame
  if h.computer.engineering.visible:break
 check(h.computer.engineering.can_patch(),"Repair console ready")
 tap(JOY_BUTTON_RIGHT_SHOULDER);await frames(8)
 cue("eva/mend/"+plant.SHIELD)
 touch(true);await frames(25)
 check(e.progress>0. and e.beam.visible,"Touch starts mender")
 touch(false);await frames(3)
 check(e.progress==0. and plant.health[plant.SHIELD]==32.,"Release cancels")
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(55)
 await capture("shield")
 await frames(75);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(6)
 check(plant.health[plant.SHIELD]==plant.FIELD_LIMIT and not e.active,"Field patch")
 f.mode=f.Mode.FLYING;f.location+=Vector3.UP*165.;f.sync_view()
 check(h.approach_station("dock_lift"),"Reach airlock")
 await frames(6);tap(JOY_BUTTON_X);await frames(5)
 cue("eva/launch");await capture("locker")
 var bindings=h.desktop_input
 if bindings:
  # Exercise a real swap, in memory only. Never write settings to disk.
  var original:Array=bindings.slots[2].duplicate()
  bindings.slots[2][0]=JOY_BUTTON_X;bindings.slots[2][2]=JOY_BUTTON_A
  bindings.apply();await frames(3)
  check(p.mark.text==p.button_name(JOY_BUTTON_A) and p.glyph(e.locker_back(true))==p.button_name(JOY_BUTTON_X),"Remapped exit and back stay distinct")
  bindings.slots[2]=original;bindings.apply();await frames(3)
 touch(true);touch(false);await frames(10)
 if e.phase!=e.Phase.SPACE:check(false,"Launch via cue");quit(1);return
 plant.health[plant.PORT]=42.
 var port:Dictionary=e.repair_site(plant.PORT,e.ports[plant.PORT])
 aim(port,2.35);await frames(7)
 cue("eva/mend/"+plant.PORT)
 touch(true);await frames(24);touch(false,2);await frames(3)
 check(e.progress>0.,"Another finger cannot release a hold")
 h._pause(true);await frames(3);h._pause(false);await frames(6)
 check(not e.beam.visible and e.progress==0. and p.pointer_target=="","Pause cancels")
 touch(false);touch(true);await frames(23)
 aim(e.repair_site(plant.SHIELD,e.ports[plant.SHIELD]),2.)
 await frames(7);touch(false)
 check(plant.health[plant.PORT]==42. and e.progress==0.,"Cannot transfer a hold")
 aim(port,2.35);await frames(7)
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(44)
 check(p.mark.text==p.trigger(false),"Active pad trigger")
 await capture("drive")
 trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(4)
 keyboard(KEY_G,true);await frames(34)
 check(p.mark.text=="LMB" and e.progress>0.,"Mouse binding available")
 await capture("keyboard")
 keyboard(KEY_G,false);await frames(4)
 if bindings:
  var original:Array=bindings.slots[0].duplicate()
  bindings.slots[0][10]=KEY_U;bindings.slots[0][19]=KEY_N;bindings.slots[0][20]=KEY_T
  bindings.apply();keyboard(KEY_U,true);await frames(13)
  check(e.progress>0. and p.mark.text=="U" and h.kit.wand_keys()==["T","N","U"],"Shared remapped tool bindings")
  keyboard(KEY_U,false);bindings.slots[0]=original;bindings.apply();await frames(4)
 touch(true);await frames(127);touch(false);await frames(4)
 check(plant.health[plant.PORT]==100.,"Touch repairs to full outside")
 var site:Dictionary=e.field.sites[0]
 aim(site,5.);e.message_time=0.;await frames(4)
 check(e.approach.get("key")==site.key and p.focus_id=="","Approach without false offer")
 await capture("approach")
 aim(site,2.1);await frames(4)
 cue(e.loot_id())
 check("Inventory" in h.store.drift.destination(h,site),"Daily sample preview")
 touch(true);aim(e.field.sites[1],2.1);await frames(4);touch(false)
 check(h.store.ore.is_empty(),"Cannot pick up a different target")
 aim(site,2.1);tap(JOY_BUTTON_RIGHT_SHOULDER);await frames(5)
 await capture("sample")
 touch(true);touch(false);await frames(3)
 check(h.store.ore.has(site.sku) and not e.field.available(site),"Touch picks up once")
 e.at=e.HATCH;e.speed=Vector3.ZERO;e.message_time=0.;await frames(5)
 cue("eva/board");touch(true);touch(false);await frames(6)
 check(not e.active and not a.airlock_busy,"Board from HUD")
 if output!="":await frames(342) # Allow the first-find card to clear before moving on.
 f.reset(1);h._outside(true);await frames(10)
 var first=h.hare.tracks.values()[0]
 var destination:Vector3=first.global_position
 h.kit.select_slot(1)
 w.global_position=destination+Vector3(0,.4,-3.4)
 await frames(32)
 var point:=destination+Vector3.UP*.05
 var axis_right:Vector3=w.pivot.global_position.direction_to(point).cross(Vector3.UP).normalized()
 var direction:Vector3=w.pivot.global_position.direction_to(point-axis_right*w.camera.h_offset)
 w.yaw=atan2(-direction.x,-direction.z);w.pitch=asin(direction.y);await frames(8)
 cue("field/scan/"+first.key)
 await capture("tracks")
 touch(true);await frames(14);touch(false);await frames(3)
 check(not first.identified and h.kit.progress==0,"Lift to stop reading tracks")
 touch(true);await frames(40);touch(false);await frames(4)
 check(first.identified and p.focus_id=="","One scan enters the journal")
 h.kit.select_slot(3);h.kit.pulses=2;await frames(6)
 cue("field/reload");touch(true);touch(false);await frames(3)
 check(h.kit.recharge>0. and p.focus_id=="","Reload only while low")
 h._outside(false);f.reset(0);await frames(8)
 h.hide();await process_frame
 h.queue_free();await process_frame;await process_frame
 if errors.is_empty():print("FIELD CUES: PASS")
 quit(int(not errors.is_empty()))
