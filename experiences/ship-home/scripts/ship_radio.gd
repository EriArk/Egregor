# SPDX-License-Identifier: GPL-3.0-or-later
extends HTTPRequest
## A short-lived radio conversation. Confirmed cargo always belongs to the freight ledger.
signal changed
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

func configure(dispatch) -> void:
 feed=dispatch
 timeout=5
 max_redirects=0
 body_size_limit=65536
 request_completed.connect(_received)
 feed.host.dispatch_reply.connect(_reply)
 set_process(false)

func clear() -> void:
 set_process(false)
 pending="";ticket="";payload={};contact="";report={};accepted=false;notice=""
 cancel_request()

func available() -> bool:
 return is_instance_valid(feed) and (feed.ship.computer.shared_dispatch.port>0 or (feed.account_enabled() and feed.host.radio_capable))

func hail(id:String) -> void:
 if pending!="" or not available():return
 contact=id
 report={}
 accepted=false
 _begin("hail",{"ship":id.trim_prefix("npc/")})

func reserve() -> void:
 if pending!="" or accepted or not report.get("offer") is Dictionary:return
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
 notice="Calling vessel…" if method=="hail" else "Reserving freight…"
 set_process(true)
 changed.emit()

func _process(_dt:float) -> void:
 if profile_id=="" or profile_id!=feed.ship.profile or (account!="" and (not feed.account_enabled() or account!=feed.host.dispatch_player)):
  cancel_request();report={};contact="";_finish({},"Captain changed");return
 if Time.get_ticks_msec()>deadline:
  cancel_request();_finish({},"Radio timed out");return
 if not ticket.is_empty():return
 if not feed.ship.flight.traffic.models.has(contact) or not feed.ship.flight.avionics.enabled[3]:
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
 var was_order:=pending=="freight"
 set_process(false)
 pending="";ticket="";payload={}
 if was_order:
  accepted=issue.is_empty() and int(data.get("stage",0))>=1
  notice="Reserved · collect at supplier" if accepted else (issue if issue!="" else "Check freight manifest")
  if not accepted:report.erase("offer")
  feed.read_required=true;feed.next_poll=0
  if profile_id==feed.ship.profile and (account=="" or account==feed.account_id):
   feed.poll(profile_id,feed.ship.computer.shared_dispatch.port,feed.ship.computer.freight_port())
 elif issue.is_empty() and data.get("ship")==contact.trim_prefix("npc/"):
  report=data
  notice="Pallet already reserved" if data.get("occupied",false) else ("No freight posted" if not data.get("offer") is Dictionary else "")
 else:
  report={}
  notice=issue if issue!="" else "Contact lost"
 changed.emit()
