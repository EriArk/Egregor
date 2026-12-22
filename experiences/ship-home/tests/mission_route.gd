# SPDX-License-Identifier: GPL-3.0-or-later
extends "voyage_route.gd"
## Ordinary board, no training required. Follow the marker on foot, without
## changing actor positions to cross the airlocks or the collection counter.
const Entries=preload("res://scripts/journal_entries.gd")
var gps
var w
var f
var pc
var stops:={}

func frames(count:int):
 for i in count:await physics_frame

func refresh():
 ship.job_tracker._process(1.)
 gps._process(.5)

func follow(destination:String):
 var keys:=["walk_left","walk_right","walk_forward","walk_back"]
 var room=f.station_rooms.get(f.berth,f)
 w.yaw=0.
 for i in 1100:
  if ship._station()==destination:break
  gps._process(.03)
  var point:Vector3=gps.marker
  if not point.is_finite():break
  var target:Vector3=room.to_local(point)
  if gps.path.step=="Airlock":stops[roundi(target.z)]=true
  var heading:=Vector2(point.x-w.position.x,point.z-w.position.z).normalized()
  for k in 4:
   var force:float=[-heading.x,heading.x,-heading.y,heading.y][k]
   if force>0:Input.action_press(keys[k],force)
   else:Input.action_release(keys[k])
  await physics_frame
 for key in keys:Input.action_release(key)
 await frames(4);refresh()
 check(ship._station()==destination,"Walk to %s, reached %s at %s, marker %s"%[destination,ship._station(),str(room.to_local(w.global_position)),str(room.to_local(gps.marker))])

func finish():
 print("MISSION ROUTE: ","PASS" if failures.is_empty() else str(failures))
 ship.queue_free();await process_frame;quit(int(not failures.is_empty()))

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var host=ship.avatar_client
 host.appearance_changed.disconnect(ship._appearance)
 host.unavailable.disconnect(ship._identity_lost);host.disconnect_host()
 ship.store.directory="user://ordinary-route-"+str(Time.get_ticks_usec())
 ship._load_profile("pilot");ship._pause(false)
 coach=ship.training;gps=ship.beacons;w=ship.walker;f=ship.flight;pc=ship.computer
 var avatar:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if avatar!="":check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(avatar))),"Clothed pilot")
 await frames(8);tick()
 f.reset(0);ship.store.berth=0
 preload("cargo_fixture.gd").fit(ship)
 var a=f.avionics
 var destination:int=a.target
 pc.open_terminal();pc.open_service("jobs")
 check(not coach.voyage and ship.store.tracked_job=="","Preview has no active quest")
 pc.activate()
 var lot:Dictionary=pc.freight.manifest()
 if lot.is_empty():check(false,"Book freight");await finish();return
 var pin:String=Entries.freight(ship,lot).key
 check(lot.dest==15 and ship.store.tracked_job==pin and a.target==destination,"First order pinned without setting the course")
 pc.close();tick();refresh()
 check(gps.marker==ship._station_target("pilot"),"On foot to the helm")
 ship.store.writable=false
 check(Entries.pin(ship,"")!="" and ship.store.tracked_job==pin,"Failed Untrack cannot drop the pin")
 ship.store.writable=true
 check(Entries.pin(ship,"")=="","Turn off tracking")
 ship._load_profile("pilot");ship._pause(false);tick();refresh()
 check(ship.store.save(ship.rows) and ship.store.tracked_job=="" and not gps.marker.is_finite(),"Manual off survives a reload and autosave")
 check(Entries.pin(ship,pin)=="","Restore tracking")
 ship._load_profile("pilot");ship._pause(false);tick();refresh()
 check(ship.store.tracked_job==pin and a.target==destination,"Saved pin leaves the course alone")
 # Approach is exercised with full flight controls by voyage_route.gd.
 # Here, isolate the hand-off between the two decks and the actual shore.
 f.reset(f.lab.SITE);ship.store.berth=f.berth
 ship.approach_station("pilot");await frames(4);refresh()
 check(gps.marker.distance_to(ship._station_target("lift"))<.25 and gps.path.floor_change==-1,"First deck change points down")
 ship._open_quick();ship._visit("dock_lift")
 await frames(160);refresh()
 check(ship.outside and gps.path.step=="Airlock","Dock lift leads to the outer doors")
 if not ship.outside:await finish();return
 stops.clear()
 await follow("loading_bay")
 check(stops.size()==2,"Both interlocked hatches precede the counter")
 if not failures.is_empty():await finish();return
 var cash:int=a.world.captain_credits
 ship._interact();await frames(2)
 check(pc.visible and not coach.voyage,"Walk-in warehouse available in free play")
 var at:int=pc.items.find_custom(func(row):return row.get("lot")==lot.id and row.get("operation")=="deliver")
 if at<0:check(false,"Signed shipment on the desk");await finish();return
 pc.select(at)
 ship.store.writable=false;pc.activate();ship.store.writable=true
 check(a.world.captain_credits==cash and ship.store.tracked_job==pin and pc.freight.paid.is_empty(),"Write failed, no receipt or lost pin")
 pc.activate()
 check(a.world.captain_credits==cash+lot.fee and ship.store.tracked_job=="" and pc.freight.paid.get("id")==lot.id,"Payment, receipt and removal agree")
 pc.close();await frames(2);refresh()
 check(not gps.marker.is_finite() and not ship.job_tracker.visible,"No completed target left on the HUD")
 check(ship.survey.set_accepted(ship.survey.FISH,true)=="","Start the next survey at the biostation")
 refresh();stops.clear();await follow("dock_lift")
 check(stops.size()==2 and ship.store.tracked_job==ship.survey.FISH,"Reverse crossing follows the new pin")
 ship._outside(false);f.reset(0);ship.store.berth=0
 ship._outside(true)
 var room=f.station_rooms[0]
 w.global_position=room.to_global(Vector3(-13.25,.08,26.72))
 room.concourse.track("berth");refresh()
 check(gps.path.manual and gps.path.step=="Corridor" and room.to_local(gps.marker).x< -10.,"Map guides out of canteen without crossing the wall")
 room.concourse.track("")
 f.berth=f.lab.SITE;ship.store.shore_berth=0;refresh()
 check(gps.path.step=="Corridor" and gps.status==gps.transport_hint(),"Remote ship routes to transport")
 w.global_position=room.to_global(Vector3(.56,.08,1.14));refresh()
 check(gps.marker.distance_to(ship.studio.exit_lift.global_position)>1. and gps.status!="","No lift marker for a ship in another port")
 ship.store.recall={"start":a.world.now,"due":a.world.now+60};refresh()
 check(not gps.marker.is_finite() and gps.status=="Your ship is on its way.","Recall supersedes the pier")
 await finish()
