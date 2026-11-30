# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## World models, contact listings and scope marks all read these sector-space tracks.
const Regions=preload("res://scripts/egregore_regions.gd")
const Director=preload("res://scripts/region_director.gd")
const Hulls=preload("res://scripts/traffic_hulls.gd")
const Saucer=preload("res://assets/ship/saucer.glb")
const Frame=preload("res://scripts/shared_flight.gd")
const RANGE:=1600.0
const TTL_MS:=9000
var flight
var tracks:Dictionary={}
var models:Dictionary={}
var roles:Dictionary={}
var native_fleet:=false
var sector:=""
var received:=0
var port:=0
var next_poll:=0
var pending_sector:=""
var client:=HTTPRequest.new()

func bind(f) -> void:
 flight=f
 for id in Director.FLEET:
  var row:Dictionary=Regions.CONTACTS[id]
  roles[row.name]=row.get("role","Courier")
 add_child(client)
 client.timeout=5
 client.use_threads=true
 client.max_redirects=0
 client.body_size_limit=131072
 client.request_completed.connect(_received)
 var configured:=OS.get_environment("OCTOFOX_EGREGORE_PORT").to_int()
 if configured>0 and configured<=65535:port=configured
 set_process(port>0)

func clear() -> void:
 tracks.clear()
 for node in models.values():node.hide();node.queue_free()
 models.clear()
 native_fleet=false
 sector=""
 set_process(port>0)

func _received(result:int,status:int,_headers:PackedStringArray,body:PackedByteArray) -> void:
 var expected:=pending_sector
 pending_sector=""
 if result!=HTTPRequest.RESULT_SUCCESS or status!=200:return
 var packet:Variant=JSON.parse_string(body.get_string_from_utf8())
 if packet is Dictionary and packet.get("sector")==expected and expected==Regions.NAMES[flight.avionics.sector]:
  apply(expected,[],packet)

func accept_manifest(peers:Array,traffic:Dictionary) -> void:
 var current:String=Regions.NAMES[flight.avionics.sector]
 apply(str(traffic.get("sector",current)),peers,traffic)

func port_id(key:String) -> int:
 if key.begins_with("port-"):
  var tag:=key.trim_prefix("port-")
  if tag.is_valid_int() and tag.to_int() in Regions.BERTH_CONTACT:return tag.to_int()
 elif key.begins_with("gate-"):
  var parts:=key.split("-")
  if parts.size()==3 and parts[1].is_valid_int() and parts[1].to_int()>=0 and parts[1].to_int()<Regions.GATE_CONTACT.size():
   return Regions.GATE_CONTACT[parts[1].to_int()]
 return -1

func apply(region:String,peers:Array,traffic:Dictionary) -> void:
 var index:=Regions.NAMES.find(region)
 if index<0:return
 native_fleet=traffic.get("ships") is Array
 received=Time.get_ticks_msec()
 sector=region
 var updated:Dictionary={}
 for peer in peers:
  if peer.sector!=region:continue
  var position:Vector3=Regions.ORIGINS[index]+Frame.vector(peer.position)
  var velocity:=Frame.vector(peer.velocity)
  var end:=position+velocity
  var duration:=1.0
  if peer.cruise_to is Array:
   end=Regions.ORIGINS[index]+Frame.vector(peer.cruise_to)
   duration=position.distance_to(end)/Regions.CRUISE_SPEED
  var rotation:Variant=null
  if peer.get("rotation") is Array:
   var q:Array=peer.rotation
   rotation=Basis(Quaternion(q[0],q[1],q[2],q[3]).normalized())
  updated["pilot/"+str(peer.id)]={"name":"Pilot "+str(peer.id).left(4).to_upper(),"kind":"captain","role":"Captain",
   "from":position,"end":end,"duration":duration,"rotation":rotation,"status":"In flight","port":-1}
 # Each port has one visible service cradle. Additional docked hulls wait alongside it.
 var cradles:Dictionary={}
 for ship in traffic.get("ships",[]):
  var source:=port_id(ship.from)
  var dest:=port_id(ship.to)
  if source<0 or dest<0 or Regions.CONTACTS[source].sector!=index or Regions.CONTACTS[dest].sector!=index:continue
  # Stable berthing positions alongside the station keep hulls clear of the landing pad.
  var slot:int=absi(str(ship.id).hash())%32
  var moving:bool=ship.from!=ship.to
  var offset:=Director.MOORING
  if not moving:offset+=Vector3(cos(slot*TAU/32),0,sin(slot*TAU/32))*34
  var start:Vector3=Regions.ORIGINS[index]+Regions.CONTACTS[source].p+offset
  var end:Vector3=Regions.ORIGINS[index]+Regions.CONTACTS[dest].p+offset
  var id:="npc/"+str(ship.id)
  var duration:=float(ship.remaining_ms)*0.001
  var servicing:bool=not moving and ship.get("docked",false) and not cradles.has(dest)
  if servicing:
   cradles[dest]=id
   end=Regions.ORIGINS[index]+Regions.CONTACTS[dest].p+Director.MOORING
  var position:=start.lerp(end,clampf(float(ship.progress),0,1))
  if not moving and models.has(id) and tracks.has(id):
   var old:Dictionary=tracks[id]
   if not Vector3(old.end).is_equal_approx(end):
    position=models[id].position
    duration=1.0
  var phase:="Inbound" if moving else ("Moored" if ship.get("docked",true) else "Holding")
  var status:String=phase+" · "+Regions.CONTACTS[dest].name
  updated[id]={"service_signal":ship.get("service_signal"),"radio":ship.get("radio",false),"name":ship.name,"kind":"ship","role":roles.get(ship.name,"Freighter" if ship["class"]=="hauler" else "Courier"),
   "from":position,"end":end,"duration":duration,"rotation":null,"status":status,"port":dest}
 tracks=updated
 set_process(true)
 update_models()

func _process(_dt:float) -> void:
 var now:=Time.get_ticks_msec()
 if port>0:
  var region:String=Regions.NAMES[flight.avionics.sector]
  if pending_sector=="" and now>=next_poll:
   next_poll=now+3000
   if client.request("http://127.0.0.1:%d/api/traffic/%s"%[port,region.uri_encode()])==OK:pending_sector=region
 update_models()

func update_models() -> void:
 var visible_ids:Dictionary={}
 var now:=Time.get_ticks_msec()
 if now-received>=TTL_MS:
  tracks.clear()
  if port==0:set_process(false)
 if sector==Regions.NAMES[flight.avionics.sector] and now-received<TTL_MS:
  var age:=maxf(0,(now-received)*0.001)
  for id:String in tracks:
   var row:Dictionary=tracks[id]
   var from:Vector3=row.from
   var end:Vector3=row.end
   var fraction:=clampf(age/float(row.duration),0,1) if row.duration>0 else 0.0
   var position:=from.lerp(end,fraction)
   if position.distance_squared_to(flight.location)>RANGE*RANGE:continue
   visible_ids[id]=true
   if not models.has(id):
    var hull:=Node3D.new()
    add_child(hull)
    if row.kind=="captain":hull.add_child(Saucer.instantiate())
    else:Hulls.vessel(hull,flight.art,row.role)
    models[id]=hull
   var hull:Node3D=models[id]
   hull.position=position
   if row.rotation is Basis:hull.basis=row.rotation
   elif not from.is_equal_approx(end):
    var direction:=from.direction_to(end)
    if absf(direction.y)<0.999:hull.basis=Basis.looking_at(direction)
 for id in models.keys():
  if not visible_ids.has(id):
   models[id].hide()
   models[id].queue_free()
   models.erase(id)
