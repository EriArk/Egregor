# SPDX-License-Identifier: GPL-3.0-or-later
extends "companion.gd"
## Ordinary pilot camera and live processing, including the walk out through
## both doors of Lantern. No pose, photo mode or companion card required.
var forward:="walk_forward"

func alongside()->bool:
 if not link.shore.assigned or not link.fox.is_visible_in_tree():return false
 var head:Vector3=link.fox.head.global_position
 return w.global_position.distance_to(link.fox.global_position)<2.35 and w.camera.is_position_in_frustum(head) and link.shore.clear_between(w.camera.global_position,head)

func layers(expected:int):
 check((w.camera.cull_mask&expected)!=0,"Pilot sees the escort layer")
 for part in link.fox.find_children("*","VisualInstance3D",true,false):
  check(part.layers==expected,"Correct layer for "+part.name)
  if part is Light3D:check(part.light_cull_mask==expected,"Ring lights the same world as the fox")

func lantern():
 var f=home.flight
 f.reset(0);home.message_time=0.
 await frames(45)
 home._open_quick();home._visit("dock_lift")
 check(home.riding,"Leave the Wayfarer on the real lift")
 await frames(144)
 check(home.outside and home._station()=="dock_lift" and alongside(),"An unintroduced fox can follow on the default order")
 check(not link.memory.option_for("met"),"Disembarking does not accept a greeting")
 layers(1)
 var gate:Vector3=w.global_position
 w.yaw=PI;w.pitch=-.23
 await frames(12)
 var seen:=0
 var sprint:=false
 w.field_sprinting=true
 Input.action_press(forward)
 for i in 300:
  await physics_frame
  if alongside():seen+=1
  if i==39:
   sprint=w.velocity.length()>7. and alongside()
   w.field_sprinting=false
  if w.position.z>=14.9:break
 Input.action_release(forward)
 await frames(83)
 print("LANTERN ",w.position," / ",link.fox.position," seen ",seen," sprint ",sprint)
 check(sprint and w.position.z>14.85 and seen>150 and alongside(),"Sprint through the apron, cross both doors and stop in view")
 Input.action_press("field_jet")
 await frames(17)
 check(w.motor.gait=="jetpack" and link.fox.is_visible_in_tree() and link.shore.assigned,"Stay with the pilot during a jetpack jump")
 Input.action_release("field_jet")
 await frames(83)
 check(w.is_on_floor() and alongside(),"Return to the street")
 check(link.memory.save({"met":true,"order":"wait"}),"Wait here")
 await frames(6)
 var spot:Vector3=link.fox.global_position
 Input.action_press(forward)
 await frames(26);Input.action_release(forward)
 check(link.shore.staying and link.fox.global_position==spot and w.position.distance_to(spot)>1.2,"Hold the chosen spot")
 for order in [{"order":"nest"},{"order":"follow","presence":2},{"presence":3}]:
  check(link.memory.save(order),"Change order")
  await frames(4)
  check(not link.fox.is_visible_in_tree() and not link.shore.assigned,"Respect nest, headset and disabled mode")
 set_foot(gate+Vector3.UP*.03)
 check(link.memory.save({"presence":1}),"Gestures and text")
 await frames(25)
 check(alongside() and home._station()=="dock_lift","The lift retains priority")
 home.crew.bridge.guest=true;link._process(.05)
 check(not link.shore.assigned and not link.fox.is_visible_in_tree(),"No borrowed fox on a guest connection")
 home.crew.bridge.guest=false;link._process(.05)
 check(link.shore.assigned and link.fox.is_visible_in_tree(),"Restore the private escort")
 home._interact()
 await frames(141)
 check(not home.outside and link.fox.is_visible_in_tree() and not link.at_nest and not link.shore.assigned,"Return with the pilot")
 layers(home.Exterior.CABIN_LAYER)

func low_gravity():
 var f=home.flight
 f.reset(1);home.store.berth=1;home.step_onto_pier(1)
 w.yaw=0.;w.pitch=-.23
 await frames(34)
 check(home._station()=="ferry_pier" and alongside(),"Wait next to the ferry on Pier 03 without taking its prompt")
 var island=f.digs[0]
 var site:int=home.store.BERTH_KEYS.find(island.key)
 f.reset(site);home.store.berth=site
 home._outside(true)
 var point:int=island.circuit[island.laws.find(0)]
 set_foot(island.frame.to_global(island.nodes[point].p+Vector3.UP*.07))
 w.yaw=0.;w.pitch=-.23
 await frames(45)
 check(w.is_on_floor() and is_equal_approx(w.field_gravity,.42) and alongside(),"Walk on a real low gravity field")
 home._outside(false)
 set_foot(Vector3(0,.06,-.55))
 await frames(12)

func quays():
 var f=home.flight
 var port=home.harbour
 w.sit();await frames(14)
 f.reset(2);f.mode=f.Mode.FLYING
 f.location=a.position_of(f.Regions.BEACON)+Vector3(0.,0.,40.)
 a.select(f.Regions.BEACON)
 check(a.optical.answer(a),"Open the lightstream")
 a.update_traffic(1.6)
 check(port.begin(home),"Visit Lumi")
 if not port.active:return
 await frames(7)
 check(not link.shore.assigned and not link.fox.is_visible_in_tree(),"Skip the approach cinematic")
 port.use(port.cue())
 await frames(38)
 check(port.visiting and w.is_on_floor() and alongside(),"Lumi uses a different collision mask")
 layers(port.Port.LAYER)
 Input.action_press(forward)
 await frames(38);Input.action_release(forward)
 await frames(25)
 check(alongside() and port.cue()=="lumi/talk/0" and not link.can_talk(),"The trader keeps the interaction")
 port.finish()
 await frames(6)
 check(not link.shore.assigned and w.seated,"No fox left on the quays")

func run():
 if not Input.get_connected_joypads().is_empty():forward="walk_key_forward"
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://fox-streets-"+str(Time.get_ticks_usec())
 home._load_profile("solo");home._pause(false);home.training.dismiss_intro()
 w=home.walker;a=home.flight.avionics;link=home.companion
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"Install test pilot")
 await lantern()
 await low_gravity()
 await quays()
 print("COMPANION STREETS: ","PASS" if failures.is_empty() else failures)
 home.queue_free();await process_frame;quit(int(not failures.is_empty()))
