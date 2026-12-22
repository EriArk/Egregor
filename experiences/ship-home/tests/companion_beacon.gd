# SPDX-License-Identifier: GPL-3.0-or-later
extends "companion.gd"
## A pilot can remember an ordinary fishing pier without taking a job.
## Run on an imported project with a separate user directory.
var gps

func refresh_beacon():
 home.job_tracker._process(.6)
 gps._process(.6)

func check_pier(why:String):
 refresh_beacon()
 check(gps.pointing_pier and gps.visible and gps.marker.is_equal_approx(home._station_target("fish")) and gps.path.step==gps.Shore.t(home,"Fish from pier"),why)

func check_absent(why:String):
 refresh_beacon()
 check(not gps.pointing_pier and not gps.marker.is_finite(),why)

func priorities():
 var goal:int=a.target
 var before:Dictionary=home.store.companion.duplicate(true)
 var cash:int=a.world.captain_credits
 check_pier("Local pier using the normal shore action")
 check(not home.job_tracker.visible and gps.status=="" and not gps.path.manual,"No assignment or forced map route")
 ui.show();check_absent("Companion card");ui.hide()
 home._pause(true);check_absent("Start menu");home._pause(false)
 home.training.begin("scanner");check_absent("Scanner lesson")
 home.training.stop()
 home.kit.current_mark=Vector2(144.,90.);home.kit.current_warning=true
 check_absent("The scanner warning wins even before a target is selected")
 home.kit.current_mark=Vector2.INF;home.kit.current_warning=false
 home.kit.guide_to("sunbell")
 check(home.kit.guided_sample=="sunbell","Local field target")
 check_absent("Scanner guidance")
 home.kit.stow()
 home.store.tracked_job="missing/checkpoint"
 check_absent("A selected job still waiting for coordinates holds priority")
 check(gps.focused and home.job_tracker.current.is_empty(),"Unresolved assignment remains selected")
 home.store.survey_started=true;home.store.tracked_job=home.survey.FISH
 refresh_beacon()
 check(not gps.pointing_pier and gps.focused and gps.path.step=="Fishing pier" and gps.marker.is_finite(),"Existing survey owns even the same fishing pier")
 home.store.survey_started=false;home.store.tracked_job=""
 a.itinerary.set_stops(a.itinerary.rows_for([15]))
 check_absent("An existing route keeps priority")
 check(a.itinerary.next()==15 and a.target==goal and a.route<0,"The marker never plots, advances or clears a course")
 a.itinerary.clear()
 check(a.navigate_to(14),"Set an intersector course")
 check_absent("A jump already has a course")
 check(a.arrival_target==14 and a.route>=0,"Preserve the captain's destination")
 a.clear_course()
 check_pier("Free exploration restores the remembered pier")
 check(home.store.companion==before and a.world.captain_credits==cash and home.store.tracked_job=="" and home.job_tracker.current.is_empty(),"Guidance is read-only")

func walk_to_pier():
 w.yaw=0.
 var keys:=["walk_left","walk_right","walk_forward","walk_back"]
 # Since the rebuild of Pier 03, a straight route to the rod can bypass
 # Sella. Walk through their overlapping ranges before heading for the tip.
 var sella:Node3D=home.orchard.objects.get("met")
 check(is_instance_valid(sella),"Sella at Pier 03")
 if not is_instance_valid(sella):return
 var shared_at:Vector3=sella.global_position.lerp(gps.marker,.365)
 var shared_edge:=false
 for frame in 640:
  gps._process(.03)
  var point:Vector3=gps.marker
  if not point.is_finite():break
  if home._station()=="orchard/met" and point.distance_to(w.position)<2.6:
   shared_edge=true
   check(gps.pointing_pier,"Sella is still speaking, the pier is ahead")
  var toward:Vector3=point if shared_edge else shared_at
  var heading:=Vector2(toward.x-w.position.x,toward.z-w.position.z).normalized()
  for k in 4:
   var force:float=[-heading.x,heading.x,-heading.y,heading.y][k]
   if force>0:Input.action_press(keys[k],force)
   else:Input.action_release(keys[k])
  await physics_frame
 for id in keys:Input.action_release(id)
 await frames(5)
 check(shared_edge,"The approach crosses Sella's end of the pier")
 check_absent("The regular pier action replaces the marker")
 check(home._station()=="fish","Reach the fishing pier on foot · "+home._station()+" · "+str(w.position))
 if home._station()!="fish":return
 home._interact()
 check(home.fishing.phase==home.fishing.Phase.READY,"Only the pilot takes out the rod")
 check_absent("Fishing")
 home.fishing.close()

func run():
 var locale:=OS.get_environment("DECK_LANG")
 if locale in L.LANGS:
  L.choose(L.LANGS.find(locale))
  if ResourceLoader.exists("res://title/bindings.gd"):root.get_node("GameDisplay").bindings=load("res://title/bindings.gd").new()
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.appearance_changed.disconnect(home._appearance)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://companion-pier-"+str(Time.get_ticks_usec())
 home._load_profile("solo");home._pause(false);home.training.dismiss_intro()
 w=home.walker;a=home.flight.avionics;pc=home.computer;link=home.companion;ui=link.panel;gps=home.beacons
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if shots!="" and descriptor!="":check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"Clothed pilot")
 var f=home.flight
 f.reset(1);home.store.berth=1;home.message_time=0.
 await frames(7)
 link.set_process(false);step(.72)
 check(link.memory.save({"pier":1,"met":true}),"Save a remembered pier")
 check_absent("No fishing marker in the cabin")
 home._open_quick();home._visit("dock_lift")
 for i in 150:
  await physics_frame
  if home.outside and not home.riding:break
 w.yaw=0.;w.pitch=-.18
 await frames(5)
 check(home.outside and link.pier_goal(),"Walk ashore at the remembered island")
 check_pier("Show the marker beside the lift")
 for top in [94.,211.,265.,476.]:
  var button:=Rect2(452.,top,336.,44.)
  var mark:Vector2=gps.clear_pier(Vector2(640.,top+3.),button,240.,Vector2(1280.,720.))
  var label:=Rect2(mark+Vector2(-129.,-44. if mark.y>190. else 20.),Vector2(258.,26.))
  check(not button.grow(3.).intersects(label) and not button.grow(23.).has_point(mark),"Leave the interaction clear of the pier pin")

 step(1.1);link._process(.05)
 print("GESTURE 1.15 s · ",link.shore.pointed," · ",link.fox.reach)
 check(link.shore.pointed and link.fox.reach>.5 and gps.pointing_pier,"Point once toward the pier from the landing")
 await take("pier-gesture")
 step(1.8);link._process(.05)
 print("GESTURE 3.00 s · ",link.fox.reach)
 check(link.shore.pointed and link.fox.reach<.05 and gps.pointing_pier,"Rest again while the marker stays")

 var gate:Vector3=w.position
 priorities()
 print("PIER ",L.current()," · ",gps.path.step," · ",gps.marker)
 if failures.is_empty():await walk_to_pier()
 set_foot(gate);await frames(5)
 check_pier("The choice persists after fishing")
 home._load_profile("other");home._pause(false);home.training.dismiss_intro()
 f.reset(1);home.store.berth=1;home._outside(true);set_foot(gate)
 check_absent("Another pilot at the same landing has no mark")
 check(link.memory.option_for("pier")==-1,"No borrowed memory")
 home._load_profile("solo");home._pause(false);home.training.dismiss_intro()
 f.reset(3);home.store.berth=3;home._outside(true)
 check_absent("A different fishing island cannot inherit the mark")
 home._outside(false);f.reset(1);home.store.berth=1;home._outside(true);set_foot(gate)
 check_pier("The original pilot finds their marked pier after reload")
 check(link.memory.save({"pier":-1}),"Forget the mark")
 check_absent("Clearing the pier removes only the local marker")
 print("COMPANION BEACON: ","PASS" if failures.is_empty() else failures)
 home.queue_free();await process_frame;quit(int(not failures.is_empty()))
