# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
var t
var pc

func tick() -> void:t._process(.12)

func station(id:String) -> void:
 h._open_quick()
 if id=="dock_lift":h.quick.exit_tile.grab_focus()
 else:h.quick.destinations[id].grab_focus()
 tick();tap(JOY_BUTTON_B);await frames(6);tick()

func done(id:String) -> void:
 check(t.lesson=="" and id in t.done,"Expected "+id+" completion, got "+str(t.cue))

func bay(id:String) -> void:
 await station("computer")
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_DPAD_RIGHT);tap(JOY_BUTTON_B);tick()
 check(pc.page==pc.DECK,"Reach the bay controls from Systems")
 var index:int=pc.items.find_custom(func(row):return row.get("field_op","")==id)
 check(index>=0 and pc.visible,"Bay entry from ship computer")
 if index<0:return
 pc.select(index);tick();tap(JOY_BUTTON_B);await frames(5);tick()
 check(h._station()==id and pc.visible and pc.engineering.visible and pc.access.device==id,"Arrive at "+id)
 tap(JOY_BUTTON_B);await frames(6);tick()

func wait_for_controls(vehicle) -> void:
 check(h.bay.actor==vehicle and h.bay.view.current,"Deploy on the guided carriage")
 for i in 456:
  if not h.bay.active:break
  if i==54 or i==247:
   tick()
   check(not t.visible and not t.operations.travelled,"Sled motion cannot earn a flight or drive")
  await physics_frame
 check(not h.bay.active and vehicle.camera.current,"Release controls after the guide clears")
 await frames(4);tick()
 check(t.step==2 and t.visible and not t.operations.travelled,"Start measuring at handoff")

func open_damaged_unit() -> void:
 tap(JOY_BUTTON_X)
 # A dressed pilot reaches out before the contact screen opens.
 for i in 45:
  await physics_frame
  if pc.engineering.visible:break
 check(pc.engineering.visible,"Contact animation opens the drive controls")
 tap(JOY_BUTTON_RIGHT_SHOULDER);await frames(10)
 check(h.eva.active and not h.eva.calibrating,"Repair tool active at the damaged drive")

func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.appearance_changed.disconnect(h._appearance)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://ops-test-"+str(Time.get_ticks_usec());h._load_profile("pilot");h._pause(false)
 w=h.walker;r=h.echoes;pc=h.computer;t=h.training
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 var f=h.flight;var a=f.avionics;var p=a.plant
 f.reset(0);await frames(12);tick()
 h._pause(true);h.menu.open_training()
 tap(JOY_BUTTON_DPAD_LEFT)
 check(h.menu.training_tab==t.SCHOOL_TAB and t.section(t.SCHOOL_TAB).size()==7,"Wrap from Flight to Academy")
 tap(JOY_BUTTON_DPAD_LEFT)
 check(h.menu.training_tab==4 and t.section(4).size()==7,"Reach Missions from Academy")
 tap(JOY_BUTTON_DPAD_LEFT);tap(JOY_BUTTON_DPAD_LEFT)
 check(h.menu.training_tab==2 and t.section(2).size()==7,"Reach Operations")
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 check(h.menu.training_tab==3,"Open Parkour")
 tap(JOY_BUTTON_RIGHT_SHOULDER);tap(JOY_BUTTON_RIGHT_SHOULDER)
 check(h.menu.training_tab==t.SCHOOL_TAB,"Reach Academy with the shoulder button")
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 check(h.menu.training_tab==0,"Wrap back to Flight")
 tap(JOY_BUTTON_LEFT_SHOULDER)
 tap(JOY_BUTTON_LEFT_SHOULDER);tap(JOY_BUTTON_LEFT_SHOULDER)
 tap(JOY_BUTTON_LEFT_SHOULDER);tap(JOY_BUTTON_B)
 check(t.lesson=="engineering" and not h.paused,"Start from the new tab")
 var enabled=a.enabled.duplicate()
 await station("switchboard")
 check(pc.engineering.visible and t.step==1,"Find the distribution panel")
 for i in 3:tap(JOY_BUTTON_DPAD_DOWN);tick()
 check(t.step==3,"Inspect the breakers")
 tap(JOY_BUTTON_A);await frames(4);tick()
 done("engineering")
 check(a.enabled==enabled,"Lessons never switch equipment off")
 t.begin("repair");await station("switchboard")
 check(pc.engineering.calibration_available(),"Healthy hull has safe practice")
 tap(JOY_BUTTON_RIGHT_SHOULDER);await frames(10)
 check(h.eva.calibrating,"Test the tool at the actual panel")
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(20);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(4)
 check(t.lesson=="repair" and h.eva.progress==0,"An interrupted test earns nothing")
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(130);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(6)
 done("repair")
 check(p.health[p.BUS]==100. and not h.eva.active,"Integrity unchanged")
 p.health[p.PORT]=44.
 t.begin("repair");await station("switchboard")
 check(not pc.engineering.calibration_available(),"Do not bypass a real fault")
 tap(JOY_BUTTON_A);await frames(4);tick()
 check(h.approach_station(p.PORT),"Reach damaged drive")
 await frames(5);await open_damaged_unit()
 h.store.writable=false
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(130);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(4)
 check(t.lesson=="repair" and p.health[p.PORT]==44.,"Failed repair save is not credited")
 h.store.writable=true;await open_damaged_unit()
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(131);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(4)
 done("repair");check(p.health[p.PORT]==75.,"Actual repair respects the internal limit")
 t.begin("spacewalk");tick()
 f.mode=f.Mode.FLYING;f.location+=Vector3.UP*175.;f.sync_view();await frames(7)
 await station("dock_lift")
 check(h.eva.phase==h.eva.Phase.LOCKER and t.step==1,"Airlock locker")
 tap(JOY_BUTTON_X);await frames(6);tap(JOY_BUTTON_BACK);await frames(25)
 check(t.lesson=="spacewalk","Reeling in immediately does not count")
 tap(JOY_BUTTON_X);await frames(7);tap(JOY_BUTTON_X);await frames(9)
 trigger(JOY_AXIS_LEFT_X,1.);await frames(75);trigger(JOY_AXIS_LEFT_X,0.);await frames(9);tick()
 check(t.step==3 and h.eva.active,"Fly away from airlock")
 tap(JOY_BUTTON_BACK);await frames(80);done("spacewalk")
 f.reset(0);await frames(5)
 t.begin("fighter");await bay("fighter-bay")
 check(h.fighter.active,"Kite active")
 await wait_for_controls(h.fighter)
 trigger(JOY_AXIS_TRIGGER_LEFT,.8);await frames(42);trigger(JOY_AXIS_TRIGGER_LEFT,0.);await frames(8)
 check(t.lesson=="fighter" and t.step==3,"Thrust and recover")
 tap(JOY_BUTTON_B)
 for i in 540:
  if not h.fighter.active:break
  await physics_frame
 check(not h.fighter.active and not h.bay.active,"Kite secured after recovery")
 done("fighter")
 f.reset(1);await frames(8)
 t.begin("buggy");await bay("buggy-bay")
 check(h.rover.driving and h.rover.touring(),"Free drive")
 await wait_for_controls(h.rover)
 trigger(JOY_AXIS_TRIGGER_RIGHT,.9);await frames(66);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);tick()
 check(t.lesson=="buggy" and t.step==3,"Drive before stowing")
 tap(JOY_BUTTON_Y);await frames(6);done("buggy")
 check(not h.outside and not h.rover.touring(),"Buggy stowed")
 t.begin("wand");h._outside(true);await frames(8)
 w.global_position=r.global_position+Vector3(.1,.27,2.25);w.velocity=Vector3.ZERO;w.yaw=0;w.pitch=-.12
 await frames(20)
 h.kit.select_slot(h.kit.WAND);await frames(20);tick()
 check(t.step==2,"Wand equipped")
 tap(JOY_BUTTON_DPAD_RIGHT);await frames(9)
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(10);h.kit.cancel_cast();trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(12)
 check(t.lesson=="wand","Cancelled cast")
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(69);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(6);done("wand")
 h._outside(false)
 # The encounter is far from the ship. Return to the actual deck before lifting off.
 w.position=Vector3(0,.08,-.55);w.velocity=Vector3.ZERO;w.reset_physics_interpolation()
 await frames(10)
 check(w.is_on_floor(),"Begin jet training on deck")
 t.begin("survival")
 w.vitals.energy=0.;w.energy_delay=4.
 key(JOY_BUTTON_RIGHT_SHOULDER,true);key(JOY_BUTTON_A,true);await frames(21)
 tick()
 check(t.step==1 and not w.is_on_floor() and w.vitals.energy==0.,"Lift off with empty suit")
 key(JOY_BUTTON_A,false);key(JOY_BUTTON_RIGHT_SHOULDER,false)
 await frames(2);tick()
 check(t.step==1 and not w.is_on_floor(),"Cutting thrust alone is insufficient")
 for i in 90:
  await physics_frame
  if w.is_on_floor():break
 tick()
 check(t.step==2 and w.is_on_floor() and w.vitals.energy==0.,"Land without waiting on suit energy")
 for bed in get_nodes_in_group("ship_rest"):
  if bed.get_meta("rest")=="bed" and h.cabin.is_ancestor_of(bed):
   w.global_position=bed.to_global(bed.get_meta("approach"))+Vector3.UP*.08;w.velocity=Vector3.ZERO;w.reset_physics_interpolation()
   await frames(6)
   tap(JOY_BUTTON_X);await frames(65);tick()
   check(w.resting_in_bed and t.step==3,"Rest in the actual bunk")
   tap(JOY_BUTTON_X);await frames(8);tick()
   break
 done("survival")
 h._load_profile("other");tick();check(t.done.is_empty(),"Pilot isolation")
 h._load_profile("pilot");tick();check(t.done.size()==7,"Reload all seven operations")
 h.queue_free();await process_frame
 print("OPERATIONS TRAINING: ","PASS" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
