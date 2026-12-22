# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var failures:Array[String]=[]
func check(ok:bool,label:String) -> void:
 if not ok:failures.append(label);push_error(label)
func press(key:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=key;event.pressed=down;root.push_input(event,true)
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://rescue-test-"+str(Time.get_ticks_usec());home._load_profile("captain");home._pause(false)
 preload("cargo_fixture.gd").fit(home)
 var f=home.flight;var a=f.avionics;var panel=home.instruments;var pod:int=a.Rescue.POD
 # Use the local terminal at the helm and the real limited stock.
 home.walker.position=Vector3(0,0.08,-2.4);press(JOY_BUTTON_X)
 await preload("helm_wait.gd").settle(home.walker)
 press(JOY_BUTTON_BACK);press(JOY_BUTTON_B);press(JOY_BUTTON_B)
 var pc=home.computer
 check(pc.page==pc.BOARD,"Station services reached from the dock")
 for i in pc.items.size():
  if pc.items[pc.index].id.begins_with("freight-"):break
  press(JOY_BUTTON_DPAD_DOWN)
 check(pc.visible and pc.items[pc.index].get("operation")=="load" and pc.action.text=="Accept","Freight offered at the local board")
 press(JOY_BUTTON_B);var order:String=a.world.manifest()
 check(order!="","Load consignment with controller")
 press(JOY_BUTTON_A);press(JOY_BUTTON_A);press(JOY_BUTTON_A);home._leave_pilot()
 home._load_profile("captain");home._pause(false)
 check(order!="" and a.world.manifest()==order,"Cargo manifest survives profile reload")
 home.walker.sit();f.mode=f.Mode.FLYING
 a.select(pod);f.location=a.position_of(pod)+Vector3.RIGHT*150
 check(not a.bodies[pod].find_children("*","MeshInstance3D",true,false).is_empty(),"Donor escape capsule renders real geometry")
 panel.open("Contact");press(JOY_BUTTON_B)
 check(a.world.rescue_story=="answered","Hail finds Lark survivors")
 press(JOY_BUTTON_B);check(a.world.rescue_story=="answered","Outside transfer range the crew stay aboard")
 f.location=a.position_of(pod)+Vector3.RIGHT*16;f.velocity=Vector3.RIGHT*9
 press(JOY_BUTTON_B);check(a.world.rescue_story=="answered","A moving ship cannot board")
 f.velocity=Vector3.ZERO;press(JOY_BUTTON_B)
 check(a.world.rescue_story=="aboard" and pod not in a.contacts() and a.target==a.Rescue.INFIRMARY,"Board once and track clinic")
 home._load_profile("other");check(a.world.rescue_story=="silent" and a.world.manifest()=="","Separate captain starts independently")
 home._load_profile("captain");home._pause(false);check(a.world.rescue_story=="aboard","Passengers survive relaunch")
 check(not a.story_action("land"),"Landing at the wrong station does not finish the story")
 home.walker.sit();f.mode=f.Mode.FLYING;a.select(a.Rescue.INFIRMARY)
 f.location=f.BERTHS[f.destination]+Vector3.UP*10;f.sync_view()
 press(JOY_BUTTON_B);press(JOY_BUTTON_B)
 for i in 680:
  if f.mode==f.Mode.BERTH:break
  await physics_frame
 check(f.mode==f.Mode.BERTH and a.world.rescue_story=="delivered","Normal clearance and touchdown deliver the passengers")
 home._load_profile("captain");check(a.world.rescue_story=="delivered" and not a.story_action("land"),"Completion persists exactly once")
 check(a.world.record.count("rescue")==1 and a.world.record.totals.rescue.units==2,"Lark has one permanent rescue receipt")
 home.computer.open(home.computer.LOGBOOK)
 var has_log:=false
 for row:Dictionary in home.computer.items:
  if row.id=="lark" and row.measure=="Crew ashore":has_log=true
 check(has_log,"Station outcome readable on the computer")
 home.computer.close()
 f.reset(2);a.select(a.Regions.VEIL_RAY);f.location=a.position_of(a.target)+Vector3.RIGHT*30
 a.scan_contact()
 check(home.store.field_scans.get("veil-ray")==1,"Ship sensors add the real region to the field atlas")
 home._load_profile("other");home._pause(false);home.walker.sit();f.mode=f.Mode.FLYING
 a.select(pod);f.location=a.position_of(pod)+Vector3.RIGHT*30;panel.open("Contact");press(JOY_BUTTON_B)
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_B)
 check(a.world.rescue_story=="declined" and not a.story_action("board"),"Decline records a different ending")
 f.reset(4);f.mode=f.Mode.FLYING;a.select(a.Cat.CACHE);f.location=a.position_of(a.target)+Vector3.RIGHT*20;panel.open("Contact")
 press(JOY_BUTTON_B);check(a.world.cat_story=="found","Thermal scanner finds life in the cargo case")
 press(JOY_BUTTON_B);check(a.world.cat_story=="aboard" and a.route==1,"Take cat aboard and plot Prism Shoal")
 home._load_profile("other");home._pause(false);home.walker.sit();f.reset(2);f.mode=f.Mode.FLYING
 a.select(a.Cat.CALLER);f.location=a.position_of(a.target)+Vector3.RIGHT*20;panel.open("Contact")
 press(JOY_BUTTON_B);press(JOY_BUTTON_B)
 check(a.world.cat_story=="returned" and a.Cat.CALLER not in a.contacts(),"Answer mysterious courier and return the cat through the airlock")
 home._load_profile("other");check(a.world.cat_story=="returned","Cat's ending survives restart")
 if failures.is_empty():print("PASS: Black Cat, freight and Lark rescue via gamepad, two outcomes, clinic landing, field scan and profile reload.")
 quit(0 if failures.is_empty() else 1)
