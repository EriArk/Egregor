# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Reuse the ship/port seating interaction. Resting keeps the original
## walking pose so the player stands on the same side of the bench.
const Art=preload("park/art.gd")
const Lanes=preload("layout.gd")
var places:Array[Marker3D]=[]
var generation:=0
var first_pavilion:Node3D

static func grade(coast,p:Vector3)->Transform3D:
 var y:float=coast.shore_height(Vector2(p.x,p.y),94.,0.,"ridge")
 return Transform3D(Basis(Vector3.UP,deg_to_rad(p.z)),Vector3(p.x,y,p.y))

func install(flight,shore:Node3D,center:Vector3)->void:
 var park:=Node3D.new()
 park.name="GardenPaths"
 shore.add_child(park)
 for i in Lanes.PAVILIONS.size():
  var p:Vector4=Lanes.PAVILIONS[i]
  var frame:=Transform3D(Basis(Vector3.UP,deg_to_rad(p.w)),Vector3(p.x,p.y,p.z))
  var shelter:=Art.gazebo(park,frame,i)
  shelter.name="Pavilion%02d"%(i+1)
  if i==0:first_pavilion=shelter
  flight.solid(center+frame.origin+Vector3.UP*1.79,Vector3(4.65,3.58,4.65))
 for row:Vector3 in Lanes.BENCHES:Art.bench(park,grade(flight.coast,row))
 for row:Vector3 in Lanes.LIGHTS:Art.lamp(park,grade(flight.coast,row))
 for i in Lanes.BEDS.size():Art.bed(park,grade(flight.coast,Lanes.BEDS[i]),i)
 places=Art.seats(park)
 generation+=1

func closest(at:Vector3,reach:float)->Node3D:
 var nearest:Marker3D
 var radius2:=reach*reach
 for seat in places:
  if not is_instance_valid(seat) or not seat.is_visible_in_tree():continue
  var local:=seat.to_local(at)
  if local.z<.17:continue
  var distance:=local.distance_squared_to(seat.get_meta("approach"))
  if distance>=radius2:continue
  nearest=seat
  radius2=distance
 return nearest
