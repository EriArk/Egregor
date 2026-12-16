# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
var e
func axis(id:int,amt:float) -> void:
 var event:=InputEventJoypadMotion.new();event.axis=id;event.axis_value=amt
 Input.parse_input_event(event);Input.flush_buffered_events()

func keyboard(code:int,down:bool) -> void:
 var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=down
 Input.parse_input_event(event);Input.flush_buffered_events()

func aim(site:Dictionary,d:float) -> void:
 var n:Vector3=site.at.normalized()
 e.at=site.at+n*(site.radius+d);e.speed=Vector3.ZERO
 var rot:=Basis.looking_at(-n).get_euler()
 e.turn=Vector2(rot.y,rot.x);e.update_view();e.refresh()

func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://eva-qa-"+str(Time.get_ticks_usec());h._load_profile("pilot");h._pause(false)
 w=h.walker;r=h.echoes;e=h.eva
 var f=h.flight;var a=f.avionics;var p=a.plant
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":h._appearance(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 f.reset(0);await frames(10)
 check(not e.launch() and not e.in_space(),"No spacewalk at berth")
 f.mode=f.Mode.FLYING;f.location+=Vector3.UP*165.;f.sync_view()
 await frames(6)
 tap(JOY_BUTTON_BACK);await frames(4)
 check(h.quick.visible and h.quick.exit_tile.visible and h.quick.exit_tile.text.contains("Spacewalk"),"Stations offers airlock")
 h.quick.exit_tile.grab_focus();tap(JOY_BUTTON_B);await frames(6)
 check(e.phase==e.Phase.LOCKER,"Reach suit locker")
 if not e.active:
  print("station ",h._station()," mode ",f.mode," reason ",e.blocker()," ",h.quick.visible," position ",w.position);quit(1);return
 check(e.style==0 and e.suit.sealed() and h.store.eva_kit=="Dawn","First pilot has a sealed starter suit")
 await shot("dawn")
 e.suit.helmet.hide()
 check(not e.launch() and e.phase==e.Phase.LOCKER,"No EVA with open helmet")
 e.suit.helmet.show()
 tap(JOY_BUTTON_A);await frames(2)
 check(not e.active and w.visible and not a.airlock_busy,"Cancel in locker")
 f.velocity=Vector3.LEFT*8.;e.open();check(not e.active,"Cannot launch at speed")
 f.velocity=Vector3.ZERO;a.cruise=true;e.open();check(not e.active,"No EVA in cruise")
 a.cruise=false;tap(JOY_BUTTON_X);await frames(4)
 tap(JOY_BUTTON_RIGHT_SHOULDER);await frames(6)
 check(e.style==1 and e.suit.sealed(),"Switch flight kit");await shot("tide")
 tap(JOY_BUTTON_X);await frames(6)
 check(e.phase==e.Phase.SPACE and e.camera.current and a.airlock_busy,"Launch")
 if e.phase!=e.Phase.SPACE:quit(1);return
 check(a.blocker("jump")!="" and h.fighter.blocker()!="","Protect pilot outside")
 var original:Vector3=f.location
 axis(JOY_AXIS_LEFT_X,1.);await frames(72);axis(JOY_AXIS_LEFT_X,0.);await frames(14)
 check(e.at.distance_to(e.HATCH)>4 and f.location.is_equal_approx(original),"Independent movement")
 tap(JOY_BUTTON_START);var frozen:Vector3=e.at;await frames(4)
 check(h.paused and frozen==e.at,"Pause during spacewalk")
 tap(JOY_BUTTON_START);await frames(4)
 check(not e.neutral and not h.paused,"Rearm after pause with released controls")
 var actual:Vector3=e.at
 trigger(JOY_AXIS_TRIGGER_LEFT,1.);await frames(25)
 check(Input.get_action_strength("field_aim")>.9,"Left trigger stays active")
 trigger(JOY_AXIS_TRIGGER_LEFT,0.);await frames(14)
 check(e.at.y<actual.y-1.,"Jet descent %s -> %s"%[actual,e.at])
 var old_path=e.path.duplicate()
 e.turn=Vector2(-PI*.5,.42);await frames(3);await shot("eva")
 axis(JOY_AXIS_LEFT_Y,1.);await frames(72);await shot("jet");axis(JOY_AXIS_LEFT_Y,0.)
 tap(JOY_BUTTON_BACK);await frames(76)
 check(not e.active and w.visible and w.camera.current and not a.airlock_busy and old_path.size()>4,"Retrieve by trail")
 a.hull=66.;p.health[p.PORT]=42.
 tap(JOY_BUTTON_X);await frames(3);tap(JOY_BUTTON_X);await frames(18)
 check(e.phase==e.Phase.SPACE and e.style==1 and h.store.eva_kit=="Tide","Re-enter with the last flown suit")
 if e.phase!=e.Phase.SPACE:quit(1);return
 e.turn=Vector2(PI,.76);await frames(4)
 check(e.task.get("id")=="hull","Select hull port")
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(52);await shot("repair")
 await frames(76);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(3)
 check(a.hull==100.,"Repair hull")
 # Walk the full set of external hardpoints without bypassing occlusion.

 for id in p.PARTS:
  p.health[id]=42.
  aim(e.repair_site(id,e.ports[id]),1.9);await frames(3)
  check(e.task.get("id")==id,"Reach exterior port "+id)
  p.health[id]=100.
 p.health[p.PORT]=42.
 aim(e.repair_site(p.PORT,e.ports[p.PORT]),2.38);await frames(3);e.message_time=0.
 check(e.task.get("id")==p.PORT,"Drive mender")
 h.store.writable=false
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(126);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(3)
 check(p.health[p.PORT]==42. and not e.beam.visible,"Failed save rolls back repair")
 h.store.writable=true;e.message_time=0.
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(55);check(e.beam.visible and e.equipment.definition==e.Mender,"Mender active");await shot("drive");await frames(71);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(3)
 check(p.health[p.PORT]==100.,"Repair drive")
 var sites:Array=e.field.sites.duplicate(true)
 for site in sites:
  if h.store.ore.has(site.sku):continue
  aim(site,5.);await frames(3);tap(JOY_BUTTON_X)
  check(not h.store.ore.has(site.sku),"No distant harvest")
  e.message_time=0.;aim(site,2.1);await frames(4);await shot(site.sku)
  check(not h.store.ore.has(site.sku),"No automatic harvest")
  h.store.writable=false;tap(JOY_BUTTON_X);await frames(2);h.store.writable=true
  check(e.field.remaining(site.sku),"Retain target when save fails")
  tap(JOY_BUTTON_X);await frames(3);tap(JOY_BUTTON_X)
  check(not e.field.remaining(site.sku) and h.store.ore[site.sku].days.size()==1,"Manual sample "+site.sku)
 check(h.store.ore.size()==2,"Rock and wreck")
 e.at=e.HATCH;await frames(3);tap(JOY_BUTTON_X);await frames(4)
 check(not e.active and w.can_explore(),"Board safely")
 h._load_profile(h.profile);h._pause(false);await frames(4)
 check(h.store.ore.size()==2 and p.health[p.PORT]==100. and a.hull==100.,"Cargo and repair persisted")
 f.reset(2)
 check(a.hostile_id>=0,"Prism has a hostile contact")
 if a.hostile_id>=0:
  var hit:Vector3=a.position_of(a.hostile_id)
  a.hit_hostile(120.)
  check(a.debris.get(a.sector)==hit,"Wreckage at the disabled contact")
  f.mode=f.Mode.FLYING;f.location=hit+Vector3.UP*44.;f.sync_view()
  a.advance(31.)
  var debris=e.Field.new();h.add_child(debris);debris.populate(h)
  check(debris.sites.any(func(item):return item.title=="Drive wreckage" and item.at.distance_to(f.to_global(hit))<.1),"Real debris survives contact recovery")
  debris.queue_free()
  check(h.approach_station("dock_lift"),"Reach the airlock after a change of region")
  await frames(3)
  var use:=KEY_E if h.desktop_input else KEY_F
  var recall:=KEY_TAB if h.desktop_input else KEY_M
  keyboard(use,true);keyboard(use,false);await frames(3)
  check(e.phase==e.Phase.LOCKER and e.style==1,"Keyboard locker restores the pilot’s flight kit after reload")
  keyboard(use,true);keyboard(use,false);await frames(6)
  keyboard(KEY_D,true);await frames(32);keyboard(KEY_D,false);await frames(6)
  check(e.phase==e.Phase.SPACE and e.at.distance_to(e.HATCH)>1.,"Keyboard jetpack")
  keyboard(recall,true);keyboard(recall,false);await frames(25)
  check(not e.active and not a.airlock_busy,"Keyboard retrieval")
 if errors.is_empty():print("PASS: airlock, suit seal, jets, recall, repairs, inventory and reload")
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
