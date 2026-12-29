# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Passenger traffic is local to one loaded plan. Until a new safe orbit
## is committed, the captain's original anchor is the recovery point.
const Tram=preload("frontier_tram.gd")
const Log=preload("frontier_log.gd")
const Ports=preload("anchorages/port.gd")

static func name_of(entry:Dictionary)->String:
 if entry.kind=="station":
  var family:=Ports.distant_style(entry)
  return Log.t({"cinder":"Cinder landing","sounding":"Sounding landing","prism":"Prism landing"}[family])
 return Log.t(Log.Plan.Biome.PALETTES[entry.habitat.biome].name)

static func options(v,rows:Array,location:String)->void:
 var trip=v.ship.flight.expedition
 var book=v.ship.store.frontier
 var targets:Array[int]=book.lines(trip.plan,trip.selected)
 if location=="desk" and v.shore.town:
  rows.append(["village",Log.t("Show the way to the village")])
  return
 if not targets.is_empty():rows.append(["tram",Log.t("Orbital tram")])
 if location!="town":return
 # One unfinished island is enough to give the new pier a purpose. Do not
 # point to a missing second island or change an active expedition's order.
 if not book.towing:
  for slot in trip.plan.echoes.size():
   if trip.plan.echoes[slot].kind=="island" and not book.serviced(trip.plan,slot):
    rows.append(["explore",Log.t("Find the next island")+"   ·   "+Log.address(Log.site(trip.region,slot)),slot])
    break
 rows.append(["quay",Log.t("Show the way to the quay")])

static func destinations(v)->void:
 var trip=v.ship.flight.expedition
 var book=v.ship.store.frontier
 var rows:=[]
 var stops:Array[int]=book.lines(trip.plan,trip.selected)
 var priority:int=book.freight.goal()
 if book.yards.follow>=0:priority=book.yards.goal(book.yards.follow)
 elif not book.freight.follow and book.yards.order>=0:priority=book.yards.goal(book.yards.order)
 var guests=book.passengers
 if guests.origin==v.id and not guests.arrived and (guests.follow==guests.target or v.ship.store.tracked_job==Log.Passengers.key(guests.target)):
  priority=guests.target
 if priority>=0 and floori(priority/6.)==trip.region and priority%6 in stops:
  stops.erase(priority%6);stops.push_front(priority%6)
 for i in stops:
  var name:=name_of(trip.plan.echoes[i])
  var address:=Log.site(trip.region,i)
  if guests.riding(v.id,address):name=Log.Passengers.person(address)+"  ·  "+name
  rows.append(["ride",Log.address(address)+"   ·   "+name,i])
 rows.append(["close",Log.t("Back")])
 v.open_menu(rows,v.contact)
 v.panel.reset()

static func allowed(v,to:int)->bool:
 if not v.active or not v.ship or v.ship.paused:return false
 var f=v.ship.flight
 var trip=f.expedition
 var book=v.ship.store.frontier
 return book.available(v.ship) and trip.holding(f) and v.id==Log.site(trip.region,trip.selected) and to in book.lines(trip.plan,trip.selected)

static func board(v,to:int)->void:
 var home=v.ship
 var trip=home.flight.expedition
 if not allowed(v,to) or not v.visiting or v.nearby()!=("desk" if v.entry.kind=="station" else "town"):
  v.close_menu();v.notify(Log.t("The passenger line is unavailable."));return
 var car:=Tram.new()
 home.add_child(car)
 var next:=Log.site(trip.region,to)
 var book=home.store.frontier
 var identity:=""
 var role:=-1
 if book.passengers.riding(v.id,next):
  car.guest=next
  identity=Log.Passengers.identity(next)
  role=Log.Passengers.role(book,next)
 if not car.build(home,trip,to,identity,role) or not car.destination.is_finite() or trip.blocked(car.destination,car.destination):
  car.end();car.queue_free()
  home.walker.camera.make_current()
  v.close_menu();v.notify(Log.t("The passenger line is unavailable."));return
 v.close_menu()
 v.release_shore()
 v.ride=car;v.stop=to;v.elapsed=0.;v.decay=0.
 car.lens.make_current()
 car.depart(home,trip,to)
 v.present()

static func arrive(v)->void:
 var home=v.ship
 var f=home.flight
 var trip=f.expedition
 var to:int=v.stop
 var end:Vector3=v.ride.destination
 var valid:bool=allowed(v,to) and not trip.blocked(end,end)
 var guest:int=v.ride.guest
 var log=home.store.frontier.passengers
 if guest>=0:
  valid=valid and guest==Log.site(trip.region,to) and log.riding(v.id,guest) and home.profile==home.store.owner
 v.finish(false)
 if not valid:
  f.avionics.say(Log.t("The passenger line is unavailable."))
  return
 var book=home.store
 var old:=[trip.selected,trip.point,f.attitude,book.systems,book.region_state,book.tracked_job,book.suit,book.meadows,book.territories]
 # The same commit as the destination, never on the first frame of the ride.
 if guest>=0:log.arrived=true
 trip.selected=to;trip.point=end
 f.attitude=Basis.looking_at(trip.vector(f).normalized(),Vector3.UP)
 trip.view(f)
 # begin() commits the new orbit once and only then mounts the approach.
 if v.begin(home):
  if guest>=0 and log.follow==guest:book.frontier.focus=guest
  return
 if guest>=0:log.arrived=false
 trip.selected=old[0];trip.point=old[1];f.attitude=old[2]
 book.systems=old[3];book.region_state=old[4];book.tracked_job=old[5]
 book.suit=old[6];book.meadows=old[7];book.territories=old[8]
 trip.view(f)
 f.avionics.say(Log.t("Save failed. Nothing changed."))

# Project the walker onto the actual boardwalk. Direction remains usable
# after a detour. Going back follows the same bends in reverse.
static func remaining(town,at:Vector3,outbound:bool,turn_point:Vector3,finish:Vector3,boarding:=false,workshop:=false)->float:
 var route:PackedVector3Array=town.to_shop if workshop else (town.boarding if boarding else town.waypoints)
 var index:=route.find(turn_point)
 var metres:=at.distance_to(turn_point)
 if index<0:return metres
 var step:=1 if outbound else -1
 while index+step>=0 and index+step<route.size():
  metres+=route[index].distance_to(route[index+step])
  index+=step
 return metres+route[index].distance_to(finish)

static func turn(town,at:Vector3,outbound:bool,finish:Vector3,boarding:=false,workshop:=false)->Vector3:
 var route:PackedVector3Array=town.to_shop if workshop else (town.boarding if boarding else town.waypoints)
 var nearest:=-1
 var dist:=INF
 for i in range(1,route.size()):
  var foot:=Geometry3D.get_closest_point_to_segment(at,route[i-1],route[i])
  var gap:=at.distance_squared_to(foot)
  if gap<dist:dist=gap;nearest=i if outbound else i-1
 while nearest>=0 and nearest<route.size():
  if at.distance_squared_to(route[nearest])>.72*.72:return route[nearest]
  nearest+=1 if outbound else -1
 return finish
