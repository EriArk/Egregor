# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Measure the installed walk collision after static mesh batching, in deck metres.
const Resident=preload("res://scripts/port_resident.gd")
var failures:Array[String]=[]

func surface(frame:Node3D,point:Vector3,layer:int,low:float,high:float,fixture:String) -> void:
 var ray:=PhysicsRayQueryParameters3D.create(frame.to_global(point),frame.to_global(Vector3(point.x,0.04,point.z)),layer)
 var hit:=frame.get_world_3d().direct_space_state.intersect_ray(ray)
 var y:=frame.to_local(hit.position).y if not hit.is_empty() else -1.0
 if y<low or y>high:failures.append("%s: surface %.3f outside %.3f–%.3f"%[fixture,y,low,high])

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host()
 home.store.directory="user://fixture-scale"
 home._load_profile("measure");home._pause(false)
 await physics_frame
 await physics_frame
 var eye:=ShipWalker.AVATAR_EYE_HEIGHT
 var galley:=ShipInterior.galley_frame*Vector3(0.68,0,0.20)
 surface(home,galley+Vector3.UP*eye,1,eye*0.57,eye*0.65,"captain's galley")
 for seat:Node3D in home.studio.mission_deck.seats:
  surface(seat,Vector3(0,0.65,0),1,eye*0.30,eye*0.37,"passenger cushion")
 var flight=home.flight
 for site:int in flight.station_rooms:
  flight.reset(site);home._outside(true)
  await physics_frame
  await physics_frame
  var room:Node3D=flight.station_rooms[site]
  var top:=Vector3(0.52,1.35,24.13 if site==flight.lab.SITE else 24.4)
  surface(room,top,flight.WALK_LAYER,Resident.PASSENGER_HEIGHT*0.54,Resident.PASSENGER_HEIGHT*0.65,"station %d worktop"%site)
  if site==flight.lab.SITE:
   surface(room,Vector3(0.44,1.35,17.1),flight.WALK_LAYER,0.64,0.68,"live collection")
  home._outside(false)
 for failure in failures:push_error(failure)
 if failures.is_empty():print("PASS: captain's galley, eight seat cushions and working height at all %d stations."%flight.station_rooms.size())
 quit(0 if failures.is_empty() else 1)
