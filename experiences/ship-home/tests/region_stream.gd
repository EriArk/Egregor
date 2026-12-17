# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Exercise production staging, including an immediate Play during prefetch.
const Transit=preload("res://assets/transit/transit.gd")
var failures:Array[String]=[]

func check(ok:bool,why:String) -> void:
 if not ok:failures.append(why);push_error(why)

func _initialize() -> void:run.call_deferred()

func staged_ship():
 var start:=Time.get_ticks_msec()
 check(Transit.prepare()==OK and Transit.prepare()==OK,"One shared cabin load")
 while Transit.loader.is_alive():
  await process_frame
 var loaded:=Time.get_ticks_msec()
 var scene:=Transit.take_scene() as PackedScene
 if not scene:quit(1);return null
 var h=scene.instantiate()
 h.staged_start=true;h.hide();root.add_child(h)
 while not h.cabin_ready:await process_frame
 print("Startup ms · resources ",loaded-start," · cabin ",Time.get_ticks_msec()-loaded)
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.disconnect_host()
 h.store.directory="user://region-stream-"+str(Time.get_ticks_usec())
 h._load_profile("test");h._pause(false)
 h.set_physics_process(false) # advance the pilot explicitly
 return h

func run() -> void:
 var h=await staged_ship()
 if not h:return
 var f=h.flight
 var a=f.avionics
 var coast=f.chart_islands[f.Regions.BERTH_CONTACT[10]][0]
 var local_hulls:int=f.obstacles_by_berth[12].size()
 check(f.lodge==null and local_hulls>0 and f.quay_desks.has(1),"Distant terrain and home services ready")
 check(f.council==null and f.kiln==null and f.terraces==null and not f.quay_desks.has(10),"Remote buildings deferred")
 check(f.chart_islands.size()>=f.Regions.ISLANDS.size(),"All distant terrain in the atlas before jumping")
 check(not f.pending_regions.has(0) and f.pending_regions.has(1),"Startup builds only local dressing")
 # A destination that takes longer than the normal passage must hold the exit.
 for i in ceili(30*a.SHIFT_TIME)+10:f.stage_region(1,func():pass)
 var count:int=f.pending_regions[1].size()
 f.mode=f.Mode.FLYING;f.location=Vector3(0,10,165);f.sync_view()
 a.fuel=100;a.plot(2);f.attitude=Basis.looking_at(a.jump_axis())
 a.jump();f.sync_view()
 check(f.passage.visible and not f.passage.covered and f.visible,"Charge retains departure view")
 a.jump();f.sync_view()
 check(not f.passage.visible and a.fuel==100 and f.pending_regions[1].size()==count,"Cancel before ignition is free")
 a.jump()
 var held:=0
 var reveal:=0
 var transit_frames:=0
 var switched:=false
 var entering:=false
 var preview:={}
 var surveyed:=false
 for step in ceili((9.+a.SHIFT_TIME)*30):
  var left:int=f.pending_regions.get(1,[]).size()
  var elapsed:float=a.shift_elapsed
  var staged:int=a.arrival_models.size()
  for tick in 2:f.tick(1./60.,Vector2.ZERO,0,0,Vector2.ZERO,false)
  check(left-f.pending_regions.get(1,[]).size()<=1,"At most one scene job per drawn frame")
  if a.transit>0.:
   transit_frames+=1
   if a.sector==0:
    check(a.arrival_models.size()-staged<=1,"At most one arriving contact per draw")
    for id in a.arrival_models:
     var model:Node3D=a.arrival_models[id]
     check(not model.visible and not a.bodies.has(id) and not a.traffic_plumes.has(id),"No contact leakage")
     preview[id]=model
    for job in f.pending_regions.get(1,[]):
     if job.dependency and job.dependency.task>=0:surveyed=true
   if not f.passage.covered and a.sector==0:entering=f.visible and f.sector_nodes[0].visible
   if f.pending_regions.has(1):
    check(a.sector==0 and not f.sector_nodes[1].visible,"No early sector switch")
   if a.holding_shift:
    held+=1
    if f.pending_regions.has(1):check(a.shift_phase()=="MAPPING LANDMARKS","Report the delayed assembly")
    check(f.passage.covered and not f.visible and a.shift_elapsed>elapsed,"Keep moving while awaiting destination")
   if a.sector==1:
    if not switched:
     switched=true
     check(not preview.is_empty() and a.arrival_models.is_empty(),"Prepared traffic handed over")
     for id in preview:check(a.bodies.get(id)==preview[id],"Reuse staged contact")
     check(a.shift_phase()=="EMERGING","Pilot sees actual handover phase")
     check(f.passage.covered and f.visible and not f.pending_regions.has(1),"Switch only under cover")
     check(f.art.field_streams.sectors.has(1) and not f.art.field_streams.weaving.is_started(),"Worker delivered cached field")
    if not f.passage.covered:
     reveal+=1
     check(f.visible and a.route==1 and f.sector_nodes[1].visible and not f.sector_nodes[0].visible,"Destination visible before unlock")
  elif a.sector==1:break
  await process_frame
 check(not surveyed and not f.council and not f.atoll and f.station_rooms.has(2),"Only gate scenery prepared during passage")
 f.location=f.BERTHS[10]+Vector3.BACK*1900.
 f.sync_view()
 for draw in 240:
  await process_frame
  for job in f.pending_regions.get(1,[]):
   if job.site==10 and job.dependency and job.dependency.task>=0:surveyed=true
  if f.residency.places.has(10) and f.residency.places[10].root.visible:break
 check(surveyed,"Approach starts a real island survey")
 check(entering and held>0 and transit_frames>30*a.SHIFT_TIME,"Passage holds between entry and exit")
 check(switched and reveal>30 and not f.passage.visible and a.route==-1 and a.sector==1 and f.visible,"Full reveal after delayed assembly")
 check(is_equal_approx(a.fuel,100.-a.JUMP_COST),"One fuel debit")
 check(f.council!=null and f.council_berth==10 and f.quay_desks.has(10),"Quay and council open on arrival")
 check(f.chart_islands[f.Regions.BERTH_CONTACT[10]][0]==coast,"Jump keeps the existing chart relief")
 check(f.obstacles_by_berth[12].size()==local_hulls,"Remote construction leaves the local walkways intact")
 var before:int=f.sector_nodes[1].find_children("*","Node",true,false).size()
 f.reset(0);f.reset(2)
 check(f.sector_nodes[1].find_children("*","Node",true,false).size()==before,"Return does not duplicate scenery")
 check(f.pending_regions.has(2),"Unvisited region still queued")
 if "autopilot" in OS.get_cmdline_user_args():await two_legs(f)
 f.reset(5)
 check(a.sector==2 and f.residency.places[5].root.visible,"Direct berth restore prepares its destination")
 check(f.terraces!=null and not f.kiln and not f.ranch,"Direct restore leaves distant islands dormant")
 f.reset(14);f.reset(11)
 check(f.terraces!=null and f.kiln!=null and f.ranch!=null,"Direct stops prepare their own services")
 var port:int=f.Regions.SOUNDING_BERTH+1
 var visit:int=f.Regions.CONTACTS[f.Regions.BERTH_CONTACT[port]].sector
 check(f.pending_regions.has(visit),"Remote port initially deferred")
 # Restore a berth while the next destination has both a live survey and
 # a hidden model. Visiting that aborted leg later must still be safe.
 a.route=visit;a._prepare_arrival()
 f.residency.request(f,port)
 a.stage_contact()
 check(not a.arrival_models.is_empty(),"Partial contact ready at reset")
 var retired:Array=a.arrival_models.values()
 var pending=null
 while f.pending_regions.has(visit) and not pending:
  f.advance_region(visit,false)
  for job in f.pending_regions.get(visit,[]):
   if job.dependency and job.dependency.task>=0:
    pending=job.dependency
    break
 check(pending!=null,"Interrupt a real island survey")
 if "close" in OS.get_cmdline_user_args():
  h.queue_free()
  await process_frame;await process_frame
  if pending:check(pending.task==-1,"Shutdown retires outstanding survey")
  for model in retired:check(not is_instance_valid(model),"Shutdown frees hidden contacts")
  finish()
  return
 f.reset(5)
 check(a.arrival_sector==-1 and a.arrivals.is_empty() and a.arrival_models.is_empty() and a.arrival_plumes.is_empty(),"Discard aborted contacts")
 check(f.streaming_region==-1 and a.sector==2 and a.route==-1,"Restore clears the prepared route")
 for model in retired:check(model.is_queued_for_deletion(),"Aborted contact retired")
 h.store.shore_berth=port;h._outside(true)
 if pending:check(pending.task==-1,"Direct shore visit joins the outstanding survey")
 check(a.sector==2 and not f.pending_regions.has(visit) and f.sector_nodes[visit].visible,"Visitor sees the port without moving the ship")
 h.store.shore_berth=-1;h._outside(false)
 check(f.sector_nodes[2].visible and not f.sector_nodes[visit].visible,"Return from the port")
 for region in f.Regions.NAMES.size():f.enter_region(region)
 for site:int in f.residency.recipes:f.ensure_place(site)
 for site in preload("res://scripts/station_rooms.gd").PORTS:
  check(f.station_rooms.has(site),"Station interior at "+str(site))
 check(f.pending_regions.is_empty(),"All work drained")
 h.queue_free()
 await process_frame;await process_frame
 finish()

func finish() -> void:
 print("REGION STREAM: PASS" if failures.is_empty() else str(failures))
 quit(0 if failures.is_empty() else 1)

# Run with -- autopilot for a second route. Without the flag the same berth
# is restored synchronously, exercising the no-passage save path instead.
func two_legs(f) -> void:
 f.reset(0)
 var a=f.avionics
 f.mode=f.Mode.FLYING;f.location=Vector3(0,10,165);f.sync_view()
 a.fuel=100
 check(f.autopilot.engage(f,17),"Engage two-leg route to Cinder Drift")
 var hops:=[]
 var previous:int=a.sector
 var first_site:int=f.Regions.BERTH_CONTACT[10]
 var old_mesh:Mesh=f.chart_islands[first_site][0]
 for frame in 1800:
  for tick in 4:
   f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,false)
   if a.sector!=previous:
    previous=a.sector;hops.append(previous)
    check(f.passage.covered and f.visible,"Autopilot crosses under cover")
    check(not f.pending_regions.has(previous) and a.arrivals.is_empty(),"Destination fully assembled")
    check(a.bodies.size()==a._traffic_ids(previous).size(),"Only destination traffic is live")
    for id in a.bodies:check(a.CATALOG[id].sector==previous,"Old contact retired")
    check(f.art.field_streams.sectors.has(previous),"Field prepared for each leg")
  if not f.autopilot.active():break
  await process_frame
 check(hops==[1,2] and f.in_approach(a.CATALOG[17].site),"Autopilot reaches the correct pad")
 check(f.velocity.is_zero_approx() and a.route<0 and a.transit==0 and not f.passage.visible,"Pilot can land")
 check(f.chart_islands[first_site][0]==old_mesh,"Preserve original chart on return")
 check(a.fuel<=100.-2*a.JUMP_COST and a.fuel>100.-3*a.JUMP_COST,"Two paid crossings and cruise")
