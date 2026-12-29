# SPDX-License-Identifier: GPL-3.0-or-later
extends HTTPRequest
## A short-lived radio conversation. Confirmed cargo always belongs to the freight ledger.
signal changed
const TITLES:={"escort":"Flight escort","refuel":"Fuel assistance","evacuate":"Crew evacuation","transship":"Freight handoff","tanker":"Fuel rendezvous"}
const ENCOUNTERS:=["evacuate","transship","tanker"]

func linked(id:String) -> bool:
 if not is_instance_valid(feed):return false
 var traffic=feed.ship.flight.traffic
 return traffic.models.has(id) or traffic.priority(id)<2 or traffic.tracks.get(id,{}).get("service_signal") in ENCOUNTERS

var feed
var contact:=""
var report:Dictionary={}
var notice:=""
var accepted:=false
var pending:=""
var ticket:=""
var payload:Dictionary={}
var profile_id:=""
var account:=""
var deadline:=0
var tracker:=Timer.new()
var beacon:=HTTPRequest.new()
var seen_job:=0
var seen_status:=""

func configure(dispatch) -> void:
 feed=dispatch
 timeout=5
 max_redirects=0
 body_size_limit=65536
 request_completed.connect(_received)
 feed.host.dispatch_reply.connect(_reply)
 feed.changed.connect(_service_update)
 add_child(beacon);beacon.timeout=3;beacon.max_redirects=0
 add_child(tracker);tracker.wait_time=2.0;tracker.timeout.connect(_beacon);tracker.start()
 set_process(false)

func clear() -> void:
 set_process(false)
 pending="";ticket="";payload={};contact="";report={};accepted=false;notice=""
 seen_job=0;seen_status=""
 beacon.cancel_request();cancel_request()

func available() -> bool:
 return is_instance_valid(feed) and (feed.ship.computer.shared_dispatch.port>0 or (feed.account_enabled() and feed.host.radio_capable))

func hail(id:String) -> void:
 if pending!="" or not available():return
 contact=id
 report={}
 accepted=false
 _begin("hail",{"ship":id.trim_prefix("npc/")})

func service_available() -> bool:
 return available() and (feed.ship.computer.shared_dispatch.port>0 or feed.host.service_capable)

func _fix() -> Dictionary:
 var f=feed.ship.flight
 var sector:int=f.avionics.sector
 return {"sector":f.Regions.NAMES[sector],"position":feed.transit.coords(f.location-f.Regions.ORIGINS[sector])}

func _service_update() -> void:
 var j:Dictionary=feed.service
 if j.is_empty():return
 if feed.ship.profile==feed.profile and seen_job==int(j.id) and seen_status=="active" and j.status!="active":
  var message:String="Service complete · %d CR"%int(j.fee) if j.status=="completed" else "Service "+str(j.status)
  feed.ship.notify(message)
 seen_job=int(j.id);seen_status=j.status
 changed.emit()

func _beacon() -> void:
 if not is_instance_valid(feed) or feed.port<=0 or feed.ship.profile!=feed.profile or feed.service.get("status")!="active":return
 var j:Dictionary=feed.service
 if j.kind=="escort" and feed.ship.flight.mode==feed.ship.flight.Mode.FLYING and beacon.get_http_client_status()==HTTPClient.STATUS_DISCONNECTED:
  var body={"action":"position","job":int(j.id),"ship":j.ship,"kind":j.kind,"origin":j.origin,"leg":int(j.leg),"fix":_fix()}
  beacon.request("http://127.0.0.1:%d/api/captain/service"%feed.port,["Authorization: Bearer "+feed.key,"Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify(body))
 feed.poll(feed.profile,feed.port,feed.ship.computer.freight_port())

func service_order(action:String,board:Dictionary={},site:int=-1) -> void:
 if pending!="" or not service_available():return
 var q:Dictionary
 if not board.is_empty():q=board
 elif action!="accept":q=feed.service
 elif report.get("service") is Dictionary:q=report.service
 else:return
 if action=="accept" and q.kind in ["transship","tanker"] and feed.ship.flight.avionics.world.get("trade_office") and feed.ship.flight.avionics.world.trade_office.aboard():
  notice=feed.ship.flight.avionics.world.trade_office.hint();changed.emit();return
 if action=="accept" and q.kind in ["transship","tanker"] and not feed.ship.flight.avionics.world.devices.online():
  notice=feed.ship.flight.avionics.world.devices.HINT;changed.emit();return
 var id:String=q.ship if action!="accept" or site>=0 else contact.trim_prefix("npc/")
 var args:={"action":action,"ship":id,"kind":q.kind,"leg":int(q.leg),"origin":q.origin}
 if action=="accept" and q.kind in ENCOUNTERS:
  args["good"]=q.good;args["units"]=int(q.units)
 if q.get("lot")!=null:
  args["lot"]=str(q.lot);args["fee"]=int(q.fee)
 if site>=0:args["site"]=site
 if action!="accept":args["job"]=int(q.id)
 if action=="accept" and site<0 and feed.ship.flight.mode!=feed.ship.flight.Mode.FLYING:
  notice="Launch and approach the vessel";changed.emit();return
 if not feed.account_enabled():args["fix"]=_fix()
 _begin("service",args)

func booking_rule() -> String:
 return preload("registry/freight_permit.gd").why(feed.ship.flight.avionics.world)

func reserve() -> void:
 if pending!="" or accepted or not report.get("offer") is Dictionary:return
 if not feed.ship.flight.avionics.world.devices.online():
  notice=feed.ship.flight.avionics.world.devices.HINT;changed.emit();return
 var rule:=booking_rule()
 if rule!="":notice=rule;changed.emit();return
 var quote:Dictionary=report.offer
 var order:={"action":"reserve","lot":quote.id,"site":int(quote.site),"fee":int(quote.fee),"attempt":int(quote.attempt),"relay":contact.trim_prefix("npc/")}
 if feed.account_enabled():
  if feed.berth.is_empty():notice="Waiting for helm sync";changed.emit();return
  order["revision"]=int(feed.berth.revision)
 _begin("freight",order)

func _begin(method:String,args:Dictionary) -> void:
 pending=method
 payload=args
 profile_id=feed.ship.profile
 account=feed.host.dispatch_player if feed.account_enabled() else ""
 deadline=Time.get_ticks_msec()+7000
 notice={"hail":"Calling vessel…","service":"Contacting dispatch…","freight":"Reserving freight…"}[method]
 set_process(true)
 changed.emit()

func _process(_dt:float) -> void:
 if profile_id=="" or profile_id!=feed.ship.profile or (account!="" and (not feed.account_enabled() or account!=feed.host.dispatch_player)):
  cancel_request();report={};contact="";_finish({},"Captain changed");return
 if Time.get_ticks_msec()>deadline:
  cancel_request();_finish({},"Radio timed out");return
 if not ticket.is_empty():return
 if not (pending=="service" and payload.has("site")) and payload.get("action")!="cancel" and (not feed.ship.flight.avionics.enabled[3] or (payload.get("action","") in ["","reserve","accept"] and not linked(contact))):
  _finish({},"Radio contact lost");return
 if account!="":
  if not feed.ticket.is_empty() or not feed.host.pending.is_empty():return
  payload["expected_player_id"]=account
  ticket=feed.host.send_dispatch(pending,payload)
 else:
  var endpoint:int=feed.ship.computer.shared_dispatch.port
  var key:String=feed.credential(profile_id)
  if endpoint<=0 or key.is_empty():_finish({},"Captain dispatch unavailable");return
  ticket="local"
  var headers:=PackedStringArray(["Authorization: Bearer "+key,"Content-Type: application/json"])
  if request("http://127.0.0.1:%d/api/captain/%s"%[endpoint,pending],headers,HTTPClient.METHOD_POST,JSON.stringify(payload))!=OK:
   _finish({},"Regional radio unavailable")

func _received(result:int,status:int,_headers:PackedStringArray,body:PackedByteArray) -> void:
 if ticket!="local":return
 var data:Variant=JSON.parse_string(body.get_string_from_utf8())
 if result!=RESULT_SUCCESS or not data is Dictionary:_finish({},"Regional radio unavailable")
 else:_finish(data,"" if status==200 else str(data.get("error","Transmission rejected")))

func _reply(id:String,method:String,data:Dictionary,issue:String) -> void:
 if id!=ticket or method!=pending:return
 if not feed.account_enabled() or feed.ship.profile!=profile_id or feed.host.dispatch_player!=account or (issue.is_empty() and data.get("player_id")!=account):
  report={};contact="";_finish({},"Captain changed");return
 _finish(data,issue.replace("_"," ").capitalize() if not issue.is_empty() else "")

func _finish(data:Dictionary,issue:String) -> void:
 var from_board:=pending=="service" and payload.has("site")
 var was_service:=pending=="service"
 var was_order:=pending=="freight"
 set_process(false)
 pending="";ticket="";payload={}
 if was_service:
  if issue=="" and data.has("id"):
   feed.service=data;report.erase("service");feed.changed.emit()
   notice="";feed.read_required=true;feed.next_poll=0
  else:notice=issue if issue!="" else "Review the service order"
  if from_board:
   feed.status=notice;feed.read_required=true;feed.next_poll=0;feed.changed.emit()
 elif was_order:
  accepted=issue.is_empty() and int(data.get("stage",0))>=1
  notice="Reserved · collect at supplier" if accepted else (issue if issue!="" else "Check freight manifest")
  if not accepted:report.erase("offer")
  feed.read_required=true;feed.next_poll=0
  if profile_id==feed.ship.profile and (account=="" or account==feed.account_id):
   feed.poll(profile_id,feed.ship.computer.shared_dispatch.port,feed.ship.computer.freight_port())
 elif issue.is_empty() and data.get("ship")==contact.trim_prefix("npc/"):
  report=data
  notice="Freight already reserved" if data.get("occupied",false) else ("No freight posted" if not data.get("offer") is Dictionary and not data.get("service") is Dictionary else "")
 else:
  report={}
  notice=issue if issue!="" else "Contact lost"
 changed.emit()
