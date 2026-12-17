# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Each visit has its own disposable scene roots. Chart geometry, ferry stops,
## expeditions and flight paths are siblings and never enter the disposal queue.
# Metres in the flight frame. Even at cruise there are several seconds to
# prepare the waterfront before the pilot reaches the 850 m hail envelope.
const APPROACH:=3000.
const CLEAR:=4700.
const IMMEDIATE:=550.
const LOOK_AHEAD:=4.
const GRACE_SECONDS:=8.
const SLICE_USEC:=1000
const MAX_NODES:=96

class Visit:
 var scenery:=Node3D.new()
 var current:=Node3D.new()
 var idle:=0.
 func _init(flight,region:int) -> void:
  flight.sector_nodes[region].add_child(scenery)
  flight.drift_regions[region].add_child(current)

 func protected_by(flight,region:int) -> bool:
  # The passenger may be on a ferry or ashore far from the parked hull.
  return region==flight.avionics.sector or region==flight.streaming_region or \
   region==flight.avionics.arrival_sector or flight.sector_nodes[region].visible

class Place:
 var root:=Node3D.new()
 var idle:=0.
 var region:int
 var hulls:int
 var bounds:AABB
 func _init(flight,site:int,sector:int,parent:Node3D) -> void:
  region=sector
  hulls=flight.obstacles_by_berth[site].size()
  bounds=flight.obstacle_bounds[site]
  root.hide()
  root.process_mode=Node.PROCESS_MODE_DISABLED
  parent.add_child(root)

var recipes:Dictionary[int,Callable]={}
var places:Dictionary[int,Place]={}
var shore:=-1
var ferry:Node3D
var ferry_region:=-1
var fighter:Node3D
var plans:Dictionary[int,Array]={}
var berths:Dictionary[int,Array]={}
var live:Dictionary[int,Visit]={}
var retiring:Array[Node]=[]

func index_berth(region:int,site:int) -> void:
 if not berths.has(region):berths[region]=[]
 berths[region].append(site)

func register(flight,region:int,work:Callable) -> void:
 if not plans.has(region):plans[region]=[]
 plans[region].append(work)
 flight.stage_region(region,work)

func begin(flight,region:int) -> void:
 if plans.has(region) and not live.has(region):
  live[region]=Visit.new(flight,region)

func register_place(site:int,work:Callable) -> void:
 recipes[site]=work

func request(flight,site:int) -> void:
 if not recipes.has(site) or places.has(site):return
 var region:int=flight.Regions.CONTACTS[flight.Regions.BERTH_CONTACT[site]].sector
 begin(flight,region)
 var parent:Node3D=live[region].scenery if live.has(region) else flight.sector_nodes[region]
 places[site]=Place.new(flight,site,region,parent)
 flight.stage_region(region,recipes[site],null,site)

func reveal(site:int) -> void:
 var root:=places[site].root
 root.process_mode=Node.PROCESS_MODE_INHERIT
 root.show()

func approach(flight,region:int,at:Vector3,velocity:=Vector3.ZERO) -> void:
 var ahead:=at+velocity.limit_length(320.)*LOOK_AHEAD
 for site:int in berths[region]:
  if not recipes.has(site) or places.has(site):continue
  var pad:Vector3=flight.BERTHS[site]
  if minf(at.distance_squared_to(pad),ahead.distance_squared_to(pad))<=APPROACH*APPROACH:
   request(flight,site)

# A direct restore, an arriving crew snapshot or an unusually large simulation
# step may skip the approach entirely. Only finish that landing, never its neighbours.
func close_in(flight,region:int,at:Vector3) -> void:
 for site:int in berths[region]:
  if recipes.has(site) and at.distance_squared_to(flight.BERTHS[site])<=IMMEDIATE*IMMEDIATE:
   flight.ensure_place(site)

func near(flight,site:int,region:int) -> bool:
 if site==shore or region==flight.streaming_region or region==flight.avionics.arrival_sector:return true
 var pad:Vector3=flight.BERTHS[site]
 if ferry and ferry_region==region and ferry.position.distance_squared_to(pad)<CLEAR*CLEAR:return true
 if region!=flight.avionics.sector:return false
 if fighter and fighter.active and fighter.position.distance_squared_to(pad)<CLEAR*CLEAR:return true
 return flight.location.distance_squared_to(pad)<CLEAR*CLEAR

func update(flight,delta:float) -> void:
 var current:int=flight.avionics.sector
 if flight.streaming_region<0:
  approach(flight,current,flight.location,flight.velocity)
  if fighter and fighter.active:approach(flight,current,fighter.position)
  if ferry:approach(flight,ferry_region,ferry.position)
  # Share the render budget with passage and with the parked ship.
  var region:=ferry_region if ferry and flight.pending_regions.has(ferry_region) else current
  if flight.pending_regions.has(region) and flight.stream_frame!=Engine.get_process_frames():
   flight.stream_frame=Engine.get_process_frames()
   flight.advance_region(region,false)
 var distant:=-1
 for site:int in places:
  var region:=places[site].region
  # An unoccupied sector is retired as a unit below.
  if live.has(region) and not live[region].protected_by(flight,region):continue
  var place:=places[site]
  if near(flight,site,region):
   place.idle=0.
  else:
   place.idle+=delta
   if place.idle>=GRACE_SECONDS and distant<0:distant=site
 if distant>=0:forget(flight,distant,true)
 var evict:=-1
 for id:int in live:
  var visit:=live[id]
  if visit.protected_by(flight,id):
   visit.idle=0.
   continue
  visit.idle+=delta
  if visit.idle>=GRACE_SECONDS and evict<0:evict=id
 if evict>=0:release(flight,evict)
 if not retiring.is_empty():drain()

func release(flight,region:int) -> void:
 var visit:=live[region]
 # A cancelled jump may still have workers completing. Never wait in a frame.
 for job in flight.pending_regions.get(region,[]):
  if job.dependency and not job.dependency.collect(false):return
 if not flight.art.field_streams.release_region(region):return
 flight.pending_regions.erase(region)
 for site:int in berths[region]:
  if places.has(site):forget(flight,site,false)
 retire(visit.scenery)
 retire(visit.current)
 live.erase(region)
 # Only immutable recipes remain, so even an immediate U-turn gets fresh roots.
 for work:Callable in plans[region]:flight.stage_region(region,work)

func forget(flight,site:int,separate:bool) -> void:
 var place:=places[site]
 if separate and not place.root.visible:
  # A ferry transfer or a crew snapshot can leave even a partial site
  # behind. Discard only its work, without blocking a neighbouring survey.
  var jobs:Array=flight.pending_regions.get(place.region,[])
  for job in jobs:
   if job.site==site and job.dependency and not job.dependency.collect(false):return
  for i in range(jobs.size()-1,-1,-1):
   if jobs[i].site==site:jobs.remove_at(i)
  if jobs.is_empty():flight.pending_regions.erase(place.region)
 flight.obstacles_by_berth[site].resize(place.hulls)
 flight.obstacle_bounds[site]=place.bounds
 flight.forget_berth(site)
 if separate:retire(place.root)
 places.erase(site)

func retire(branch:Node3D) -> void:
 branch.hide()
 branch.process_mode=Node.PROCESS_MODE_DISABLED
 # Finish older subtrees before disposing their enclosing region.
 retiring.push_front(branch)

func drain() -> void:
 # The old root stays under its disabled parent until empty. Dropping a whole
 # station in queue_free() would move the entire cost to the end of one frame.
 var deadline:=Time.get_ticks_usec()+SLICE_USEC
 for i in MAX_NODES:
  if not is_instance_valid(retiring.back()):
   retiring.pop_back()
   if retiring.is_empty():return
   continue
  var node:Node=retiring.back()
  while node.get_child_count()>0:
   node=node.get_child(-1)
   retiring.append(node)
  retiring.pop_back()
  node.free()
  if retiring.is_empty() or Time.get_ticks_usec()>=deadline:return
