# SPDX-License-Identifier: GPL-3.0-or-later
extends "pilot_training.gd"

func shot(id:String)->void:
 var dir:=OS.get_environment("ATLAS_FLIGHT_SHOTS")
 if dir=="" or DisplayServer.get_name()=="headless":return
 for i in 8:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(dir.path_join(id+".jpg"),.96)==OK,id)

func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost)
 ship.avatar_client.disconnect_host()
 ship.store.directory="user://offgrid-"+str(Time.get_ticks_usec())
 ship._load_profile("navigator");ship._pause(false);ship.set_physics_process(false)
 coach=ship.training;coach.dismiss_intro()
 var f=ship.flight
 var a=f.avionics
 var trip=f.expedition
 var helm=ship.instruments
 var c=helm.chart
 ship._open_quick();ship._visit("pilot")
 if ship.dock.visible:ship.dock.choose("back")
 helm.open("Chart")
 var cat=c.scene.catalog
 var wild:=0
 var settled:=0
 var farthest:=-1
 var longest:=0.
 for id in cat.positions.size():
  if cat.ports.has(id):continue
  if cat.zones[id]<0:wild+=1
  else:settled+=1
  var end:Vector3=cat.positions[id]
  if cat.positions[0].distance_to(end)>longest:
   longest=cat.positions[0].distance_to(end);farthest=id
  for start:Vector3 in f.Regions.CENTRES:
   var legs:int=trip.legs(start,end)
   check(legs>0 and start.distance_to(end)/legs<=f.Regions.JUMP_RANGE+.0001,"Bounded jumps")
   check(trip.legs(end,start)==legs,"Symmetric return")
 check(wild==2000 and settled==58,"Whole atlas")
 print("ROUTES ",wild," wild / ",settled," settled / far ",farthest)
 c.inspect(farthest);c.update_view(1.)
 check(not trip.away() and a.fuel==100,"Inspect is free")
 await shot("route")
 c.act(c.controls().find("Launch & fly"))
 advance(8.)
 print("LAUNCH ",f.mode," ",trip.pending," moving ",trip.target," ",a.reply," fuel ",a.fuel)
 check(trip.moving() and trip.hops>10 and a.fuel==78,"Automatic release, clear, pay once")
 if not trip.moving():quit(1);return
 for i in trip.hops:
  check(trip.trace[i].distance_to(trip.trace[i+1])<=f.Regions.JUMP_RANGE+.001,"Every transfer within range")
 var anchor:Vector3=f.location
 check(ship.store.save(ship.rows),"Mid-flight save")
 ship._load_profile("navigator");ship._pause(false)
 check(trip.target==farthest and a.fuel==78,"Resume without second debit")
 if not trip.moving():quit(1);return
 advance(trip.hops*trip.HOP)
 check(trip.region==farthest and trip.model and trip.model.visible and not f.visible,"Reach generated space")
 if not trip.plan:quit(1);return
 check(trip.model.get_child_count()==trip.plan.echoes.size() and not trip.blocked(trip.point,trip.point),"Physical formation for each signal")
 if not ship.walker.seated:ship._open_quick();ship._visit("pilot")
 advance(5.1)
 helm.tick(.1,true)
 await shot("wild")
 var old:Vector3=trip.point
 for i in 50:f.tick(.05,Vector2(.3,.1),.3,.8,Vector2(.1,.2),false)
 check(old.distance_to(trip.point)>1 and f.location.distance_to(anchor)<.1,"Manual sticks move locally")
 f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,true)
 f.attitude=Basis.looking_at(trip.point.direction_to(trip.plan.echoes[1].p));trip.view(f)
 pad(JOY_BUTTON_X)
 pad(JOY_BUTTON_X)
 check(trip.selected==1 and not ship.contact_ring.visible,"Face button targets the sighted formation without cycling")
 pad(JOY_BUTTON_DPAD_UP)
 check(helm.page=="Chart" and c.remote==farthest,"Chart opens over the current region")
 c.start_sounding()
 if c.sounding:
  c.sounding.choose(c,0)
  c.sounding.action(c,2)
  check(helm.page=="" and trip.selected==0,"Target local signal")
  pad(JOY_BUTTON_X)
 else:check(false,"Local signals unavailable")
 check(ship.store.save(ship.rows),"Save local coordinates")
 old=trip.point
 ship._load_profile("navigator");ship._pause(false)
 check(trip.region==farthest and trip.point.distance_to(old)<.1 and trip.selected==1,"Resume local flight")
 if not ship.walker.seated:ship._open_quick();ship._visit("pilot")
 helm.open("Chart");c.inspect(96);c.act(c.controls().find("Fly to region"));advance(1.)
 check(trip.target==96 and a.fuel==56,"Chain a second destination")
 advance(trip.hops*trip.HOP)
 check(trip.region==96 and trip.plan.settled,"Reached a settlement")
 ship._pilot_interact();advance(22.)
 await shot("port")
 check(trip.holding(f) and trip.model.has_node("OuterPort"),"Arrived at port exterior")
 ship._pilot_interact()
 check(trip.selected==1 and not trip.following,"Pilot action cycles after arrival")
 check(trip.point.distance_to(trip.ARRIVE)>30.,"Approach with the pilot action")
 a.fuel=0
 helm.open("Chart");c.inspect(1204)
 c.act(c.controls().find("Fly to region"))
 check(not a.world.lumi and not trip.moving() and trip.pending<0 and helm.page=="Chart","No free outbound or discovery")
 c.act(c.controls().find("Return to network"));advance(1.)
 check(trip.moving() and trip.target==0,"Zero fuel return")
 advance(trip.hops*trip.HOP)
 check(not trip.away() and f.visible and f.location.distance_to(anchor)<.1 and a.fuel==0,"Safe return, no fabricated fuel")
 check(f.autopilot.engage(f,0),"Station reachable after return")
 arrive()
 check(f.in_approach(0),"Home station reached")
 f.autopilot.manual(f)
 a.fuel=22.
 var save=a.save_campaign
 a.save_campaign=func():return false
 check(trip.request(f,cat,farthest),"Retry from flight")
 advance(2.)
 check(not trip.away() and a.fuel==22,"Failed save cannot consume range")
 a.save_campaign=save
 check(trip.request(f,cat,farthest),"Fly again")
 advance(8.)
 check(trip.moving() and a.fuel==0,"Last outbound fuel spent")
 var midway:Vector3=trip.eye(f)
 check(trip.request(f,cat,a.sector) and trip.eye(f).distance_to(midway)<.01,"Reverse mid-flight")
 check(ship.store.save(ship.rows),"Save interrupted departure")
 ship._load_profile("navigator");ship._pause(false)
 check(trip.reversing and a.fuel==0,"Recover interrupted return")
 advance(trip.hops*trip.HOP+1.)
 check(not trip.away() and f.visible,"Safe cancelled passage")
 print("ATLAS FLIGHT: ","PASS" if failures.is_empty() else str(failures))
 ship.queue_free();await process_frame;quit(int(not failures.is_empty()))
