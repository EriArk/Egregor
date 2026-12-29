# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Trace one candidate at a time. Branches run outwards from the field
## console. Rejoin after a detour by projecting the pilot onto the paths.
const Trail=preload("frontier_trail.gd")
const DWELL:=.18
const REACHED:=.66
var trail:Trail
var origin:=Vector3.INF
var yaw:=INF
var delay:=0.
var branches:Dictionary={}
var town_id:=0
var metres:=0.
var rejoin:=false
var bend:=0

class Branch:
 var bends:=PackedVector3Array()
 var lengths:=PackedFloat64Array()
 var next:=0
 var touch:=Vector3.ZERO
 var distance:=0.
 var after:=Vector3.INF

 func push(p:Vector3,run:=-1.)->void:
  if not bends.is_empty() and bends[-1].distance_squared_to(p)<.0001:return
  if run<0.:run=0. if bends.is_empty() else lengths[-1]+bends[-1].distance_to(p)
  bends.append(p)
  lengths.append(run)

 func project(at:Vector3)->float:
  var gap:=INF
  for i in range(1,bends.size()):
   var q:=Geometry3D.get_closest_point_to_segment(at,bends[i-1],bends[i])
   var d:=q.distance_squared_to(at)
   if d<=gap:
    gap=d;next=i;touch=q
  return gap

 func steer(at:Vector3,outward:bool,fork:=0)->Vector3:
  var i:=next if outward else next-1
  var limit:=bends.size()-1 if outward else fork
  while i!=limit and at.distance_squared_to(bends[i])<REACHED*REACHED:
   i+=1 if outward else -1
  distance=at.distance_to(bends[i])+absf(lengths[limit]-lengths[i])
  after=Vector3.INF if i==limit else bends[i+(1 if outward else -1)]
  return bends[i]

func clear()->void:
 trail=null;origin=Vector3.INF;yaw=INF;delay=0.
 branches.clear();town_id=0;metres=0.;rejoin=false;bend=0

func ready()->bool:return trail and trail.ok

func survey(shore,ground,site:Dictionary,dt:float,accepted:=false)->void:
 if not site.ok:
  if origin.is_finite():clear()
  return
 if origin!=site.center or yaw!=site.yaw:
  clear();origin=site.center;yaw=site.yaw
 delay+=dt
 if not trail and (accepted or delay>=DWELL):
  trail=Trail.new()
  trail.begin(ground,site,shore)
 if not accepted:tick()

func tick()->void:
 if trail and not trail.done:trail.step(980)

func prepare(shore)->void:
 var current:int=shore.town.get_instance_id() if shore.town else 0
 if not branches.is_empty() and current==town_id:return
 town_id=current;branches.clear()
 # Split the final straight crossing where the lookout and the
 # district turn inland. Do not lead every visitor through the desk.
 var junction:=Vector3(7.38,0.,0.)
 var lift:=Branch.new()
 lift.push(junction)
 # The short return from the hollow on the prepared pad shares these
 # branches. It has an ordinary lift rather than an overland trail.
 if trail:
  var run:=trail.distance-junction.distance_to(trail.points[-1])
  for n in range(trail.turns.size()-2,-1,-1):
   var index:=trail.turns[n]
   lift.push(trail.points[index],run-trail.lengths[index])
 lift.push(shore.gate)
 branches.ship=lift
 var office:=Branch.new()
 office.push(junction);office.push(shore.desk)
 branches.desk=office
 if shore.survey:
  for key:String in shore.marks:
   var stake:=Branch.new()
   stake.push(junction);stake.push(Vector3(8.95,0.,0.))
   stake.push(Vector3(8.,0.,-7.75));stake.push(shore.marks[key])
   branches[key]=stake
 if shore.town:
  var street:=Branch.new()
  street.push(junction)
  for p in shore.town.waypoints.slice(1):street.push(p)
  street.push(shore.town.desk)
  branches.town=street
  if shore.town.get(&"to_shop")!=null and not shore.town.to_shop.is_empty():
   var workshop:=Branch.new()
   workshop.push(junction)
   for p in shore.town.to_shop.slice(1):workshop.push(p)
   workshop.push(shore.town.threshold.origin)
   branches.workshop=workshop
  if shore.town.get(&"to_table")!=null and not shore.town.to_table.is_empty():
   var house:=Branch.new()
   house.push(junction)
   for p in shore.town.to_table.slice(1):house.push(p)
   branches.meet_porch=house
 var hollow=shore.get(&"portal")
 if hollow and hollow.ready_here:
  var route:=Branch.new()
  route.push(junction)
  for p in hollow.waypoints:route.push(p)
  route.push(hollow.spot)
  branches.hollow=route
 if shore.overlook:
  var path:=Branch.new()
  path.push(junction)
  for p in shore.overlook.waypoints:path.push(p)
  branches.watch=path

func turn(shore,key:String,at:Vector3,book:Traits.Career=null)->Vector3:
 prepare(shore)
 var goal:Branch=branches[key]
 var via:=goal
 var gap:=goal.project(at)
 # Prefer the outgoing path where the two share a stretch of quay.
 for branch:Branch in branches.values():
  if branch==goal:continue
  var d:=branch.project(at)
  if d+.12<gap:gap=d;via=branch
 if via!=goal and at.distance_squared_to(goal.bends[0])<REACHED*REACHED:via=goal
 # Two destinations on a street can share most of the walk. Transfer
 # at their last common bend instead of going back to the ship's pier.
 var fork:=0
 if via!=goal and (key in ["workshop","meet_porch"] or via==branches.get("workshop") or via==branches.get("meet_porch")):
  var n:=mini(via.bends.size(),goal.bends.size())
  while fork+1<n and via.bends[fork+1]==goal.bends[fork+1]:fork+=1
  if via.next<=fork or at.distance_squared_to(goal.bends[fork])<REACHED*REACHED:via=goal
 var point:=via.steer(at,via==goal,fork)
 metres=via.distance+(0. if via==goal else goal.lengths[-1]-goal.lengths[fork])
 # A detour can take the pilot behind rocks. An off-trail bearing is
 # only a direction back to the nearest known line, never a clear path.
 bend=0
 var margin:=Traits.value(book,"chart","shift_threshold",3.6)
 rejoin=gap>margin*margin
 if rejoin:
  metres=at.distance_to(via.touch)
  return via.touch
 # An arrow before the title indicates where the path goes after the
 # visible bend. Disregard the short artificial jog at the final gate.
 var after:=via.after
 if via!=goal and not after.is_finite():after=goal.bends[mini(fork+1,goal.bends.size()-1)]
 if after.is_finite() and point.distance_to(after)>.70:
  var incoming:=Vector2(point.x-at.x,point.z-at.z)
  var outgoing:=Vector2(after.x-point.x,after.z-point.z)
  var angle:=incoming.angle_to(outgoing)
  if absf(angle)>Traits.inverse(book,"chart","fork_time",.43):bend=1 if angle>0. else -1
 return point
