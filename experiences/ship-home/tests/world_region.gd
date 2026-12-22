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
 flight.reset(2)
 flight.mode=flight.Mode.FLYING
 flight.avionics.orbit_time=900+seat*300
 flight.avionics.npc_shield=73 if seat==0 else 99
 flight.location=flight.avionics.position_of(5)+Vector3(seat*35,145,0)
 stage="flight"

func _process(_dt:float) -> bool:
 if stage=="":return false
 var sync=ship.region_session
 var flight=ship.flight
 if stage in ["flight","assist"] and not flight.traffic.live_ids.is_empty() and not flight.traffic.models.is_empty():
  var id:String=flight.traffic.live_ids.keys()[0]
  if flight.traffic.models.has(id) and flight.avionics.orbit_time<1100:
   var a=flight.avionics
   if seat==1 and stage=="flight" and a.npc_shield==73 and sync.sky.has(28):
    a.hit_hostile(34.);stage="assist"
   if a.npc_shield!=39:return false
   if not a.watch.turn:return false
   print("WATCH ",seat," focus match ",a.watch.recipient==sync.link.visit," inbound ",a.incoming," turn ",a.watch.turn)
   if seat:
    if a.watch.recipient!=sync.link.visit or a.incoming<=0.:quit(8);return true
    a.intercept()
    if a.incoming:quit(9);return true
   elif a.incoming or a.watch.recipient!=id.trim_prefix("pilot/"):quit(10);return true
   print("PATROL ",seat," ",a.watch.turn)
   print("ASSIST ",seat," ",a.npc_shield)
   print("IN_FLIGHT")
   stage="waiting"
 if stage=="waiting" and flight.avionics.incoming:quit(11);return true
 if stage=="waiting" and FileAccess.file_exists(OS.get_environment("WORLD_LAND")):
  flight.reset(0);ship._outside(true)
  ship.walker.global_position=flight.to_global(flight.BERTHS[0]+Vector3(seat,flight.GROUND_Y+.06,0))
  stage="ground"
 if stage=="ground" and sync.visitors.size()==1 and flight.traffic.live_ids.is_empty():
  var peer=sync.visitors.keys()[0]
  var recipe=sync.people.details.get(peer,{}).get("recipe",{})
  if recipe.is_empty() or not sync.link.visuals.has(peer):return false
  if recipe.appearance.hair==str(seat):quit(4);return true
  stage="seam"
  share_seam.call_deferred()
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

func share_seam():
 var path=OS.get_environment("WORLD_LAND")
 FileAccess.open(path+str(seat),FileAccess.WRITE).close()
 while not FileAccess.file_exists(path+str(1-seat)):await process_frame
 var flight=ship.flight
 var mine=ship.mine
 var shore=ship.region_session.shore
 flight.reset(3);ship._outside(true)
 var direction=Vector3(mine.global_position.x,0,mine.global_position.z).normalized()
 ship.walker.global_position=mine.global_position-direction*1.72+Vector3.UP*.09
 while shore.site!=3 or shore.actors.size()!=2:await process_frame
 print("SEAM")
 if seat:
  mine.open()
  while not mine.active:await process_frame
  var event=InputEventAction.new();event.action="interact";event.pressed=true
  for i in 3:
   while mine.cursor.position.distance_to(mine.target.position)>.085:await physics_frame
   mine.control(event)
   if not i:
    while not FileAccess.file_exists(path+"chips"):await process_frame
  if not mine.depleted(mine.mining_day):quit(5);return
 else:
  while int(shore.work.reserved.get(2,["",0,0,0])[3])<=0:await process_frame
  mine.open()
  if mine.active or mine.deposits[0].visible:quit(6);return
  FileAccess.open(path+"chips",FileAccess.WRITE).close()
 while not shore.work.blocked(2):await process_frame
 if mine.deposits.any(func(ore):return ore.visible) or (not seat and not ship.store.ore.is_empty()):quit(7);return
 print("ON_FOOT")
 stage="done"
