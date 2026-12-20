# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## All inputs and outputs are world positions except inside the two local graphs.
## Reading a route here never calls track(), moves an actor or changes a course.
var ship
var step:=""
var floor_change:=0
var manual:=false

func reset():
 step="";floor_change=0;manual=false

func station(id:String)->Vector3:
 var p=ship._station_target(id)
 return p if p is Vector3 else Vector3.INF

func aboard(id:String)->Vector3:
 if ship.walker.seated:return Vector3.INF
 var low:bool=ship.walker.position.y<ship.Art.LOWER_Y*.5
 var below:bool=id=="dock_lift" or ship.studio.service.targets.has(id)
 if low!=below:
  step="Deck lift"
  floor_change=1 if low else -1
  return Vector3(ship.Art.LIFT.x,ship.Art.LOWER_Y if low else 0.,ship.Art.LIFT.y)+Vector3.UP*.25
 step={"pilot":"Helm","dock_lift":"Boarding lift","cargo":"Cargo","cargo-slot":"Module slot",
  "computer":"Ship computer","refinery":"Refinery"}.get(id,"")
 return station(id)

func local_stop()->String:
 if not ship.outside:return ""
 var trail=ship.island_trail()
 if trail and trail.destination>=0 and trail.next_step.is_finite():return "trail"
 var room=ship.flight.station_rooms.get(ship.visit_berth())
 if room and room.concourse and not room.automatic_trail:return room.concourse.destination
 return ""

func from_map(stop:String)->Vector3:
 manual=true
 # Echo HUD already draws the trail the player selected on an island.
 if stop=="trail":return Vector3.INF
 var room=ship.flight.station_rooms.get(ship.visit_berth())
 if not room or not room.concourse or stop not in room.concourse.STOPS:return Vector3.INF
 if stop=="berth" and ship.visit_berth()!=ship.flight.berth:return transport()
 var point:Vector2=room.concourse.POINTS[room.concourse.STOPS[stop][0]]
 step=room.concourse.STOPS[stop][1]
 return indoor(room,room.to_global(Vector3(point.x,.7,point.y)),stop)

func toward(point:Vector3,stop:="")->Vector3:
 if not point.is_finite():return point
 var trail=ship.island_trail()
 if trail and trail.frame and not trail.nodes.is_empty():return outdoors(trail,point)
 var room=ship.flight.station_rooms.get(ship.visit_berth())
 if room:return indoor(room,point,stop)
 return point

func boarding()->Vector3:
 if ship.visit_berth()!=ship.flight.berth:return transport()
 step="Boarding lift"
 return toward(ship.studio.exit_lift.global_position+Vector3.UP*.18,"berth")

func transport(goal:=-1)->Vector3:
 # A transfer follows the ticket. Without a ticket, point at a real pier
 # for the next leg, or at the local depot where a pilot can call the ship.
 var f=ship.flight
 var world=f.avionics.world
 var site:int=ship.passage_site()
 if site<0 or not ship.store.recall.is_empty():return Vector3.INF
 var pier:int=world.Line.pier_for(site)
 if world.passage.get("phase") in ["visiting","transfer"]:
  pier=world.Line.route(world.passage)
 elif pier>=0:
  if goal<0:goal=f.Regions.BERTH_CONTACT[f.berth]
  var legs:Array=world.Line.path_between(site,goal)
  if legs.size()>1:pier=world.Line.route_at(legs,0)
 if pier>=0 and pier<ship.lines.size() and is_instance_valid(ship.lines[pier]):
  step="Ferry pier"
  return toward(ship.lines[pier].gate_world(site),"pier")
 if f.island_depots.has(ship.visit_berth()):
  step="Local services"
  return toward(f.to_global(f.island_depots[ship.visit_berth()]))
 return Vector3.INF

func outdoors(trail,point:Vector3)->Vector3:
 var foot:Vector3=trail.frame.to_local(ship.walker.global_position)
 var goal:Vector3=trail.frame.to_local(point)
 if foot.distance_to(goal)<3.:return point
 # The mine has two stops on the same shaft. Approach the one at our level.
 var below:=foot.y< -5.
 var lift:bool=ship.visit_berth()==ship.flight.kiln_berth and trail.stops.has("cage") and below!=(goal.y< -5.)
 var id:int=trail.nearest(goal)
 if lift:
  id=trail.stops.junction if below else trail.stops.cage
  if foot.distance_to(trail.nodes[id].p)<3.:
   step="Mine lift";floor_change=1 if below else -1
   return station("pit_lift")
 # AStar also contains intermediate vertices on the edges between named
 # places. The nearest one to the sample need not be a named map stop.
 var route:PackedVector3Array=trail.guide.get_point_path(trail.nearest(foot),id)
 if route.is_empty():return Vector3.INF
 for waypoint in route:
  if foot.distance_to(waypoint)<3.:continue
  if waypoint==route[-1] and waypoint.distance_to(goal)<3.:return point
  step="Trail"
  return trail.frame.to_global(waypoint+Vector3.UP*.6)
 return point

func indoor(room,point:Vector3,stop:String)->Vector3:
 var foot:Vector3=room.to_local(ship.walker.global_position)
 var goal:Vector3=room.to_local(point)
 var district=room.concourse
 var at:=Vector2(foot.x,foot.z)
 var next:=Vector2.INF
 if district and stop in district.STOPS:
  var route:PackedVector2Array=district.route(at,stop)
  for waypoint in route:
   if waypoint==route[-1]:break
   if waypoint.distance_to(at)<1.25:continue
   next=waypoint;break
 # The district graph includes the actual corridor out of the canteen. A
 # moving resident may stop short of the freight desk, in the main hall.
 if next.is_finite() and absf(at.x)>3.65:
  step="Corridor"
  return room.to_global(Vector3(next.x,.65,next.y))
 # From the warehouse line up before crossing the narrow aft bulkhead.
 if foot.z>21. and goal.z<20.72 and absf(foot.x)>.8:
  step="Corridor"
  return room.to_global(Vector3(0,.65,22.38))
 # Follow the two interlocked hatches in order in either direction.
 var direction:=signf(goal.z-foot.z)
 var doors:Array=[room.LOCKS[0],room.LOCKS[1],20.72]
 if direction<0:doors.reverse()
 for z:float in doors:
  if (z-foot.z)*direction<=.10 or (goal.z-z)*direction<0.:continue
  if room.port==ship.flight.lab.SITE and ((direction>0 and z>20.) or (direction<0 and z==room.LOCKS[1])):
   var via:=lab_aisle(room,foot,goal)
   if via.is_finite():return via
  step="Airlock" if z<20. else "Corridor"
  return room.to_global(Vector3(0,.8,z+.65*direction))
 if room.port==ship.flight.lab.SITE:
  var via:=lab_aisle(room,foot,goal)
  if via.is_finite():return via
 if next.is_finite() and at.distance_to(next)<foot.distance_to(goal):
  step="Corridor"
  return room.to_global(Vector3(next.x,.65,next.y))
 return point

func freight_stop()->String:
 var f=ship.flight
 var berth:int=ship.visit_berth()
 var room=f.station_rooms.get(berth)
 if room and is_instance_valid(room.workbench):return "loading_bay"
 if ship.passage_site()==f.Regions.BAZAAR_CONTACT and f.harbor:return "quay_freight"
 if f.quay_desks.has(berth) or f.island_depots.has(berth):return "island_depot"
 return ""

func dispatch()->Vector3:
 step="Freight counter"
 var id:=freight_stop()
 var f=ship.flight
 var berth:int=ship.visit_berth()
 if id=="island_depot" and f.quay_desks.has(berth):
  return toward(f.to_global(f.quay_desks[berth]))
 return toward(station(id),id) if id!="" else Vector3.INF


func lab_aisle(room,foot:Vector3,goal:Vector3)->Vector3:
 # Walk around the live collection bench. The expedition sign is only
 # interactive from its far side, while Dr. Neri stands on the near side.
 var forward:=foot.z<17.15
 if forward==(goal.z<17.15):return Vector3.INF
 step="Corridor"
 var z:=15.35 if forward else 18.85
 if foot.x< -1.95:z=18.85 if forward else 15.35
 return room.to_global(Vector3(-2.45,.65,z))
