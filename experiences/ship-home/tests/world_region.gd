# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Two headless clients using separate fixture profiles and the actual region adapter.
var ship
var seat:=OS.get_environment("WORLD_SEAT").to_int()
var stage:=""

func _initialize() -> void:run.call_deferred()

func run() -> void:
 ship=load("res://main.tscn").instantiate()
 root.add_child(ship)
 var client=ship.avatar_client
 client.unavailable.disconnect(ship._identity_lost)
 client.disconnect_host()
 ship._load_profile("world-rehearsal-"+str(seat))
 ship._pause(false)
 client.profile_id=ship.profile
 client.boarding_authorized=true
 client.world_capable=true
 client.endpoint_override=OS.get_environment("WORLD_ENDPOINT")
 client.dispatch_player=OS.get_environment("WORLD_PLAYER")
 ship.fitting.live_descriptor={"recipe":{"schema":1,"packRevision":"b".repeat(64),"appearance":{"hair":str(seat)}}}
 var flight=ship.flight
 flight.reset(0)
 flight.mode=flight.Mode.FLYING
 flight.location=flight.BERTHS[0]+Vector3(seat*35,100,0)
 flight.avionics.orbit_time=900+seat*300
 stage="flight"

func _process(_dt:float) -> bool:
 if stage=="":return false
 var sync=ship.region_session
 var flight=ship.flight
 if stage=="flight" and not flight.traffic.live_ids.is_empty() and not flight.traffic.models.is_empty():
  var id:String=flight.traffic.live_ids.keys()[0]
  if flight.traffic.models.has(id) and flight.avionics.orbit_time<1100:
   print("IN_FLIGHT")
   stage="waiting"
 if stage=="waiting" and FileAccess.file_exists(OS.get_environment("WORLD_LAND")):
  flight.reset(0);ship._outside(true)
  ship.walker.global_position=flight.to_global(flight.BERTHS[0]+Vector3(seat,flight.GROUND_Y+.06,0))
  stage="ground"
 if stage=="ground" and sync.visitors.size()==1 and flight.traffic.live_ids.is_empty():
  var peer=sync.visitors.keys()[0]
  var recipe=sync.people.details.get(peer,{}).get("recipe",{})
  if recipe.is_empty() or not sync.link.visuals.has(peer):return false
  if recipe.appearance.hair==str(seat):quit(4);return true
  print("ON_FOOT")
  stage="done"
 if stage=="done" and FileAccess.file_exists(OS.get_environment("WORLD_STOP")):
  stage=""
  finish.call_deferred()
 return false

func finish() -> void:
 ship.preferences.values.World="Solo"
 for i in 12:await process_frame
 if not ship.region_session.link.records.links.is_empty() or not ship.region_session.visitors.is_empty():
  quit(3);return
 await ship.region_session.close()
 print("SOLO")
 quit(0)
