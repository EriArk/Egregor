# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## World models, contact listings and scope marks all read these sector-space tracks.
const Regions=preload("res://scripts/egregore_regions.gd")
const Director=preload("res://scripts/region_director.gd")
const Hulls=preload("res://scripts/traffic_hulls.gd")
const Saucer=preload("res://assets/ship/saucer.glb")
const Frame=preload("res://scripts/shared_flight.gd")
const News=preload("broadcast/harbour.gd")
const RANGE:=1600.0
const TTL_MS:=9000
var flight
var session_managed:=false
var live_ids:Dictionary={}
var industrial_template:Node3D

func _industrial_model() -> Node3D:
 # Build the batched mesh once for all nearby pilots.
 if not industrial_template:
  industrial_template=Node3D.new()
  industrial_template.hide()
  add_child(industrial_template)
  var bison=preload("bison.gd")
  bison.new().build(industrial_template,flight.art)
  for i in 2:
   var nozzle:=Node3D.new()
   nozzle.name=preload("drive_plumes.gd").PORTS[i]
   nozzle.position=Vector3((i*2-1)*bison.POD.x,bison.POD.y,5.96)
   industrial_template.add_child(nozzle)
 var body:=industrial_template.duplicate() as Node3D
 body.show()
 return body

const COMPANY_ID:="local/company"
const WORKSHOP_ID:="local/workshop"
const LOCAL_RUNS:={COMPANY_ID:"company",WORKSHOP_ID:"workshop"}
var tracks:Dictionary={}
var ports:Dictionary={}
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
 tracks.clear();ports.clear();live_ids.clear()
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
  if tag.is_valid_int() and tag.to_int() in Regions.PORT_CONTACT:return tag.to_int()
 elif key.begins_with("gate-"):
  var parts:=key.split("-")
  if parts.size()==3 and parts[1].is_valid_int() and parts[1].to_int()>=0 and parts[1].to_int()<Regions.GATE_CONTACT.size():
   return Regions.GATE_CONTACT[parts[1].to_int()]
 return -1

func apply(region:String,peers:Array,traffic:Dictionary) -> void:
 var index:=Regions.NAMES.find(region)
 if index<0:return
 ports=traffic.get("ports",{})
 native_fleet=traffic.get("ships") is Array
 received=Time.get_ticks_msec()
 sector=region
 var updated:Dictionary={}
 for peer in ([] if session_managed else peers):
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
  updated[id]={"assigned":ship.get("assigned",false),"service_signal":ship.get("service_signal"),"radio":ship.get("radio",false),"name":ship.name,"kind":"ship","role":roles.get(ship.name,"Freighter" if ship["class"]=="hauler" else "Courier"),
   "from":position,"end":end,"duration":duration,"underway":moving,"rotation":null,"status":status,"port":dest}
 for id in live_ids:updated[id]=tracks[id]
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

func port_status(id:int) -> Dictionary:
 if sector!=Regions.NAMES[flight.avionics.sector] or Time.get_ticks_msec()-received>=TTL_MS:return {}
 return ports.get("port-%d"%id,{})

func port_summary(id:int) -> String:
 var report:=port_status(id)
 if report.is_empty():return ""
 if report.waiting>0:return News.freight("Service queue · %d waiting")%report.waiting
 if report.interrupted:return News.freight("Production disrupted")
 if not report.short.is_empty():return News.freight("Low stock · %s")%News.cargo(str(report.short[0]).capitalize())
 if report.capacity>0:return News.freight("Service bays · %d/%d busy")%[report.occupied,report.capacity]
 return ""

func bulletin() -> String:
 var lines:=PackedStringArray()
 for id:int in Regions.PORT_CONTACT:
  var report:=port_status(id)
  if report.is_empty():continue
  var state:=PackedStringArray()
  if report.interrupted:state.append(News.freight("Production disrupted"))
  if not report.short.is_empty():
   var missing:=PackedStringArray()
   for item in report.short:missing.append(News.cargo(str(item)))
   state.append(News.freight("Short of %s")%(", ".join(missing)))
  if report.waiting>0:state.append(News.freight("%d waiting")%report.waiting)
  if not state.is_empty():lines.append(News.place(Regions.CONTACTS[id].name)+" · "+" · ".join(state))
  if lines.size()>=3:break
 return "\n".join(lines)

func priority(id:String) -> int:
 var row:Dictionary=tracks.get(id,{})
 if row.get("assigned",false):return 0
 if row.get("service_signal") in ["evacuate","refuel","tanker"]:return 1
 return 2

func contact_position(id:String) -> Vector3:
 if models.has(id):return models[id].position
 if id in LOCAL_RUNS:return tracks[id].from
 var row:Dictionary=tracks[id]
 return interpolate(row,maxf(0,(Time.get_ticks_msec()-received)*.001))

static func interpolate(row:Dictionary,age:float) -> Vector3:
 var weight:=clampf(age/float(row.duration),0,1) if row.duration>0 else 0.0
 return Vector3(row.from).lerp(row.end,weight)

func clear_pilots() -> void:
 for id:String in tracks.keys():
  if id.begins_with("pilot/"):tracks.erase(id)
 live_ids.clear()
 update_models()

func sync_pilots(poses:Dictionary,roster:Dictionary,stamps:Dictionary,details:Dictionary={}) -> void:
 for id:String in live_ids.keys():
  if not poses.has(id.trim_prefix("pilot/")):
   tracks.erase(id);live_ids.erase(id)
 for peer:String in poses:
  var id:="pilot/"+peer
  var row:Array=poses[peer]
  var p:Vector3=Regions.ORIGINS[flight.avionics.sector]+Vector3(row[1],row[2],row[3])
  var v:=Vector3(row[8],row[9],row[10])
  var heavy:bool=details.get(peer,{}).get("vessel")=="bison"
  if live_ids.get(id)==stamps[peer] and tracks[id].industrial==heavy:continue
  live_ids[id]=stamps[peer]
  tracks[id]={"industrial":heavy,"name":roster[peer],"role":"Captain","kind":"captain","from":p,"end":p+v*.25,
   "rotation":Basis(Quaternion(row[4],row[5],row[6],row[7]).normalized()),"duration":.25,"status":"In flight","port":-1}
 set_process(true)

func has_local_flights() -> bool:
 var w=flight.avionics.world
 for id:String in LOCAL_RUNS:
  var carrier=w.get(LOCAL_RUNS[id])
  if carrier!=null and carrier.assigned()!="":return true
 return false

func update_models() -> void:
 var visible_ids:Dictionary={}
 var now:=Time.get_ticks_msec()
 var expired:=now-received>=TTL_MS
 if expired:
  for id in tracks.keys():
   if id not in LOCAL_RUNS and not live_ids.has(id):tracks.erase(id)
  ports.clear()
 # Local runs already include the world's fractional tick in their position.
 # Rebuild both after each manifest without adding either to the peer roster.
 var w=flight.avionics.world
 var local_visible:=false
 for id:String in LOCAL_RUNS:
  var carrier=w.get(LOCAL_RUNS[id])
  var run:Dictionary=carrier.track(w,flight.avionics.sector) if carrier!=null else {}
  if run.is_empty():tracks.erase(id)
  else:
   tracks[id]=run
   local_visible=true
 if expired and port==0 and live_ids.is_empty() and not local_visible and not has_local_flights():set_process(false)
 var current:bool=not expired and sector==Regions.NAMES[flight.avionics.sector]
 if current or not live_ids.is_empty() or local_visible:
  var age:=maxf(0,(now-received)*0.001)
  for id:String in tracks:
   var row:Dictionary=tracks[id]
   var from:Vector3=row.from
   var end:Vector3=row.end
   if not current and not live_ids.has(id) and id not in LOCAL_RUNS:continue
   var position:Vector3=from if id in LOCAL_RUNS else interpolate(row,(now-int(live_ids[id]))*.001 if live_ids.has(id) else age)
   if position.distance_squared_to(flight.location)>RANGE*RANGE:continue
   visible_ids[id]=true
   var heavy:bool=row.get("industrial",false)
   if models.has(id) and models[id].get_meta("industrial",false)!=heavy:
    models[id].hide();models[id].queue_free();models.erase(id)
   if not models.has(id):
    var hull:=Node3D.new()
    add_child(hull)
    if row.kind=="captain":
     hull.set_meta("industrial",heavy)
     hull.add_child(_industrial_model() if heavy else Saucer.instantiate())
     var jets=preload("drive_plumes.gd").new()
     jets.name="Jets";hull.add_child(jets);jets.mount(hull)
    else:Hulls.vessel(hull,flight.art,row.role)
    models[id]=hull
   var hull:Node3D=models[id]
   if live_ids.has(id) and hull.position.distance_squared_to(position)<64:
    hull.position=hull.position.lerp(position,minf(1,get_process_delta_time()*18))
   else:hull.position=position
   if row.kind=="captain":
    hull.get_node("Jets").set_power(clampf(from.distance_to(end)/maxf(.01,row.duration)/80.,0,1))
   if row.get("rotation") is Basis:hull.basis=row.rotation
   elif not from.is_equal_approx(end):
    var direction:=from.direction_to(end)
    if absf(direction.y)<0.999:hull.basis=Basis.looking_at(direction)
 for id in models.keys():
  if not visible_ids.has(id):
   models[id].hide()
   models[id].queue_free()
   models.erase(id)
