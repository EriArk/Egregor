# SPDX-License-Identifier: GPL-3.0-or-later
extends "region_stream.gd"
## Check repeated crossings, ferry visits and reversals during incremental disposal.
# Explicitly visit every district in this stress test. The measured circuit
# below uses the normal approach policy with no such preload.
func tour(f,region:int) -> void:
 for site:int in f.residency.berths[region]:f.ensure_place(site)

func population(f,region:int) -> Array:
 var result:=[]
 for site:int in f.residency.berths[region]:
  result.append([site,hash(f.obstacles_by_berth[site]),f.obstacle_bounds[site],f.quay_desks.get(site),f.island_depots.get(site)])
 var batches:=[]
 for view:MultiMeshInstance3D in f.residency.live[region].scenery.find_children("*","MultiMeshInstance3D",true,false):
  if not view.is_in_group("ground_cover"):continue
  var items:=[]
  var mesh:=view.multimesh
  for i in mesh.instance_count:
   items.append(mesh.get_instance_transform(i))
   if mesh.use_colors:items.append(mesh.get_instance_color(i))
  batches.append(hash(items))
 batches.sort();result.append(batches)
 return result

func run() -> void:
 var h=await staged_ship()
 if not h:return
 var f=h.flight
 if "measure" in OS.get_cmdline_user_args():
  await measure(f)
  h.queue_free()
  await process_frame;await process_frame
  finish()
  return
 var cache=f.residency
 var sky=f.art.field_streams
 var world=f.avionics.world
 var atlas:Dictionary=f.chart_islands.duplicate()
 var base:=hash(f.obstacles_by_berth)
 var hub=f.station_rooms[0]
 var sites:=[2,5,f.Regions.SOUNDING_BERTH]
 var extent:=[]
 for site:int in sites:
  f.reset(site)
  var region:int=f.avionics.sector
  tour(f,region)
  extent.append(population(f,region))
  check(f.station_rooms.has(site if site!=5 else 4),"Port opens on first trip")
 var stocks:Dictionary=world.ports["13"]
 var unit:int=stocks.stock[0]
 stocks.stock[0]=unit+1
 var full:=get_node_count()
 var old=f.station_rooms[2]
 var old_farm=f.ranch.parent
 f.reset(0)
 cache.update(f,cache.GRACE_SECONDS*.5)
 f.reset(2)
 check(f.station_rooms[2]==old,"Short return keeps the same station")
 cache.update(f,0.)
 # Dock elsewhere and visit the first region on foot. Keep both sides.
 f.reset(5)
 h.store.shore_berth=10;h._outside(true)
 h.walker.global_position=f.to_global(f.quay_desks[10])
 check(h._station()=="island_depot","Visitor can use the quay")
 f.quay_workers[10].duty(true)
 var clerk=f.quay_workers[10].person
 cache.update(f,cache.GRACE_SECONDS+1.)
 check(cache.live.has(1) and cache.live.has(2) and not cache.live.has(3),"Ferry and parked hull stay loaded")
 for i in cache.places.size():cache.update(f,0.)
 check(not f.station_rooms.has(2) and not f.ranch and f.terraces,"Only the visited quay and parked destination are protected")
 check(f.quay_workers[10].person==clerk,"Visitor retains their trader")
 h.store.shore_berth=-1;h._outside(false)
 cache.update(f,cache.GRACE_SECONDS+1.)
 check(not cache.live.has(1) and not cache.retiring.is_empty(),"Hidden sector starts to retire")
 check(not f.station_rooms.has(2) and not f.quay_workers.has(10) and not f.council and not f.atoll,"No stale desks, districts or residents")
 # Return while the old district is still being freed. Never reactivate it.
 f.reset(2)
 tour(f,1)
 check(f.station_rooms[2]!=old and population(f,1)==extent[0],"Reversal restores the exact scenery and hulls")
 check(sky.sectors.has(1) and sky.bands.has(1),"Return rebuilds field geometry and lighting")
 h.store.shore_berth=10;h._outside(true)
 h.walker.global_position=f.to_global(f.quay_desks[10])
 f.quay_workers[10].duty(true)
 check(h._station()=="island_depot" and f.quay_workers[10].person!=clerk,"A fresh trader serves the same desk")
 h.store.shore_berth=-1;h._outside(false)
 f.reset(0)
 await flush(f)
 check(not is_instance_valid(old) and not is_instance_valid(old_farm) and not is_instance_valid(clerk),"Old nodes released")
 check(not f.ranch and not f.kiln and not f.terraces and not f.council and not f.atoll,"Retire active services")
 check(hash(f.obstacles_by_berth)==base and f.station_rooms[0]==hub,"Initial flight boundaries and home services preserved")
 check(sky.sectors.keys()==[0] and sky.bands.keys()==[0],"Only current fields retained")
 check(f.chart_islands==atlas,"Same terrain and atlas meshes")
 check(world.ports["13"].stock[0]==unit+1,"Retain economy independently of scenery")
 var lean:=get_node_count()
 check(full>lean,"Return home releases scene nodes")
 print("Full and settled node counts ",full," / ",lean)
 # A real staged jump back in must rebuild a retired region.
 for i in sites.size():
  var region:=i+1
  f.streaming_region=region
  while not f.stream_destination(region):await process_frame
  f.reset(sites[i])
  tour(f,region)
  check(population(f,region)==extent[i],"Same layout after rebuilding region "+str(region))
  check(f.station_rooms.has(sites[i] if i!=1 else 4),"Rebuilt station opens")
 check(f.ranch.flocks.size()==2 and f.kiln.lifts.size()==2,"Livestock and mine lifts restored")
 f.reset(0)
 await flush(f)
 check(get_node_count()==lean and hash(f.obstacles_by_berth)==base,"No growth on second circuit")
 await interrupt(f,base)
 stocks.stock[0]=unit
 h.queue_free()
 await process_frame;await process_frame
 finish()

# Run with --fixed-fps 60 --script … -- measure. The natural idle clock
# decides when to release each region, unlike the forced race checks above.
func measure(f) -> void:
 var settled:=[]
 for lap in 2:
  for site in [2,5,f.Regions.SOUNDING_BERTH,0]:
   f.reset(site)
   await process_frame;await process_frame
  var full:=get_node_count()
  print("Circuit ",lap+1," full ",full," nodes, ",roundi(OS.get_static_memory_usage()/1048576.)," MiB")
  for i in 820:await process_frame
  settled.append(get_node_count())
  print("Circuit ",lap+1," settled ",settled[-1]," nodes, ",roundi(OS.get_static_memory_usage()/1048576.)," MiB")
  check(settled[-1]<full and f.residency.live.is_empty() and f.residency.retiring.is_empty(),"Release without forced clock")
 check(settled[0]==settled[1],"Stable node count across circuits")

func flush(f) -> void:
 f.residency.update(f,f.residency.GRACE_SECONDS+1.)
 for i in 500:
  await process_frame
  if f.residency.retiring.is_empty() and f.residency.live.is_empty():return
 check(false,"Retirement did not finish")

func interrupt(f,base:int) -> void:
 # Abandon a route before scene assembly, then once workers and hidden
 # contacts are live. Both must be reclaimable without another jump.
 var a=f.avionics
 var sky=f.art.field_streams
 for partial in [false,true]:
  a.route=2;a._prepare_arrival()
  var survey=null
  if partial:
   a.stage_contact()
   f.residency.request(f,5)
   while f.pending_regions.has(2) and not survey:
    f.advance_region(2,false)
    for step in f.pending_regions.get(2,[]):
     if step.dependency and step.dependency.task>=0:
      survey=step.dependency
      break
   check(survey!=null,"Interrupt island worker")
  f.residency.update(f,f.residency.GRACE_SECONDS+1.)
  check(f.residency.live.has(2),"Protect the region being prepared")
  f.reset(0)
  await flush(f)
  if survey:check(survey.task==-1,"Retire the completed survey")
  check(not sky.weaving.is_started() and not sky.sectors.has(2),"Aborted sky released")
  check(not f.terraces and not f.ranch and not f.kiln and hash(f.obstacles_by_berth)==base,"Aborted district released")
 f.reset(5)
 tour(f,2)
 check(f.ranch.flocks.size()==2 and f.kiln.lifts.size()==2,"Revisit after interrupted construction")
 f.reset(0)
 await flush(f)
