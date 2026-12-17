# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Each visit has its own disposable scene roots. Chart geometry, ferry stops,
## expeditions and flight paths are siblings and never enter the disposal queue.
const GRACE_SECONDS:=8.
const SLICE_USEC:=1000
const MAX_NODES:=96

class Visit:
 var scenery:=Node3D.new()
 var current:=Node3D.new()
 var idle:=0.
 var hulls:Dictionary[int,int]={}
 var bounds:Dictionary[int,AABB]={}

 func _init(flight,region:int,berths:Array) -> void:
  flight.sector_nodes[region].add_child(scenery)
  flight.drift_regions[region].add_child(current)
  for berth:int in berths:
   hulls[berth]=flight.obstacles_by_berth[berth].size()
   bounds[berth]=flight.obstacle_bounds[berth]

 func protected_by(flight,region:int) -> bool:
  # The passenger may be on a ferry or ashore far from the parked hull.
  return region==flight.avionics.sector or region==flight.streaming_region or \
   region==flight.avionics.arrival_sector or flight.sector_nodes[region].visible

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
  live[region]=Visit.new(flight,region,berths.get(region,[]))

func update(flight,delta:float) -> void:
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
 for site:int in visit.hulls:
  flight.obstacles_by_berth[site].resize(visit.hulls[site])
  flight.obstacle_bounds[site]=visit.bounds[site]
  flight.forget_berth(site)
 for branch in [visit.scenery,visit.current]:
  branch.hide()
  branch.process_mode=Node.PROCESS_MODE_DISABLED
  retiring.append(branch)
 live.erase(region)
 # Only immutable recipes remain, so even an immediate U-turn gets fresh roots.
 for work:Callable in plans[region]:flight.stage_region(region,work)

func drain() -> void:
 # The old root stays under its disabled parent until empty. Dropping a whole
 # station in queue_free() would move the entire cost to the end of one frame.
 var deadline:=Time.get_ticks_usec()+SLICE_USEC
 for i in MAX_NODES:
  var node:Node=retiring.back()
  if not is_instance_valid(node):
   retiring.pop_back()
   if retiring.is_empty():return
   continue
  while node.get_child_count()>0:
   node=node.get_child(-1)
   retiring.append(node)
  retiring.pop_back()
  node.free()
  if retiring.is_empty() or Time.get_ticks_usec()>=deadline:return
