# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Exercise production staging, including an immediate Play during prefetch.
const Transit=preload("res://assets/transit/transit.gd")
var failures:Array[String]=[]

func check(ok:bool,why:String) -> void:
 if not ok:failures.append(why);push_error(why)

func _initialize() -> void:run.call_deferred()

func run() -> void:
 var start:=Time.get_ticks_msec()
 check(Transit.prepare()==OK and Transit.prepare()==OK,"One shared cabin load")
 while Transit.loader.is_alive():
  await process_frame
 var loaded:=Time.get_ticks_msec()
 var scene:=Transit.take_scene() as PackedScene
 if not scene:quit(1);return
 var h=scene.instantiate()
 h.staged_start=true;h.hide();root.add_child(h)
 while not h.cabin_ready:await process_frame
 print("Startup ms · resources ",loaded-start," · cabin ",Time.get_ticks_msec()-loaded)
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.disconnect_host()
 h.store.directory="user://region-stream-"+str(Time.get_ticks_usec())
 h._load_profile("test");h._pause(false)
 h.set_physics_process(false) # advance the pilot explicitly, two ticks per draw
 var f=h.flight
 var a=f.avionics
 var coast=f.chart_islands[f.Regions.BERTH_CONTACT[10]][0]
 var local_hulls:int=f.obstacles_by_berth[12].size()
 check(f.lodge!=null and local_hulls>0,"Local island populated before departure")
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
 for step in ceili((9.+a.SHIFT_TIME)*30):
  var left:int=f.pending_regions.get(1,[]).size()
  var elapsed:float=a.shift_elapsed
  for tick in 2:f.tick(1./60.,Vector2.ZERO,0,0,Vector2.ZERO,false)
  check(left-f.pending_regions.get(1,[]).size()<=1,"At most one scene job per drawn frame")
  if a.transit>0.:
   transit_frames+=1
   if not f.passage.covered and a.sector==0:entering=f.visible and f.sector_nodes[0].visible
   if f.pending_regions.has(1):
    check(a.sector==0 and not f.sector_nodes[1].visible,"No early sector switch")
   if a.holding_shift:
    held+=1
    check(f.passage.covered and not f.visible and a.shift_elapsed>elapsed,"Keep moving while awaiting destination")
   if a.sector==1:
    if not switched:
     switched=true
     check(f.passage.covered and f.visible and not f.pending_regions.has(1),"Switch only under cover")
     check(f.art.field_streams.sectors.has(1) and not f.art.field_streams.weaving.is_started(),"Worker delivered cached field")
    if not f.passage.covered:
     reveal+=1
     check(f.visible and a.route==1 and f.sector_nodes[1].visible and not f.sector_nodes[0].visible,"Destination visible before unlock")
  elif a.sector==1:break
  await process_frame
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
 f.reset(5)
 check(a.sector==2 and not f.pending_regions.has(2),"Direct berth restore prepares its sector")
 check(f.terraces!=null and f.kiln!=null and f.ranch!=null,"Direct restore also populates the destination islands")
 var port:int=f.Regions.SOUNDING_BERTH
 var visit:int=f.Regions.CONTACTS[f.Regions.BERTH_CONTACT[port]].sector
 check(f.pending_regions.has(visit),"Remote port initially deferred")
 h.store.shore_berth=port;h._outside(true)
 check(a.sector==2 and not f.pending_regions.has(visit) and f.sector_nodes[visit].visible,"Visitor sees the port without moving the ship")
 h.store.shore_berth=-1;h._outside(false)
 check(f.sector_nodes[2].visible and not f.sector_nodes[visit].visible,"Return from the port")
 for region in f.Regions.NAMES.size():f.enter_region(region)
 for site in preload("res://scripts/station_rooms.gd").PORTS:
  check(f.station_rooms.has(site),"Station interior at "+str(site))
 check(f.pending_regions.is_empty(),"All work drained")
 h.queue_free()
 await process_frame;await process_frame
 print("REGION STREAM: PASS" if failures.is_empty() else str(failures))
 quit(0 if failures.is_empty() else 1)
