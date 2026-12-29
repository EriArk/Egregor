# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/captain_freight.gd"
const Forwarding = preload("registry/freight_permit.gd")
## The shell owns authentication. The native world owns this account's berth and pallet.
var host
var ship
var transit:=preload("res://scripts/shared_flight.gd").new()
var has_flight:=false
const Office=preload("transit_office.gd")
var office:=Office.new()
var account_id := ""
var berth:Dictionary = {}
var ticket := ""
var read_required := true
var last_course := -1
var queued:Dictionary = {}
var spending:=false
var outfitting:=false
var vessels:=false
var exchange_quote:Dictionary={}
var income:Dictionary={}
const ACTIVITIES:={"fishing":"Fishing","botany":"Botany","mining":"Mining","hunting":"Hunting",
 "cooking":"Cooking","refining":"Refining","fabrication":"Fabrication"}
signal exchanged(receipt:Dictionary,issue:String)

func configure(home,client) -> void:
 ship=home
 host=client
 host.dispatch_reply.connect(_reply)

func account_enabled() -> bool:
 return is_instance_valid(host) and ship.computer.shared_dispatch.port==0 and host.dispatch_enabled and host.boarding_authorized and host.profile_id==ship.profile and not ship.profile.is_empty()

func reset_account() -> void:
 office=Office.new()
 transit.clear(ship.flight);has_flight=false;spending=false;outfitting=false;vessels=false;exchange_quote={};income={}
 profile="";account_id="";berth={};ticket="";last_course=-1;queued={};read_required=true
 active={};service={};industry={};offers=[];nearby=[];balance=0;ready_manifest=false;writing=false;next_poll=0;status=""
 if busy:cancel_request();busy=false
 port=0;site=-2;key=""
 changed.emit()

func poll(identity:String,endpoint:int,local_site:int) -> void:
 if not account_enabled():
  if account_id!="":reset_account()
  super.poll(identity,endpoint,local_site)
  return
 if account_id!=host.dispatch_player or profile!=identity:
  reset_account()
  account_id=host.dispatch_player;profile=identity
 site=local_site
 if not ticket.is_empty() or not host.pending.is_empty():return
 var now:=Time.get_ticks_msec()
 if ship.computer.wallet.retry():return
 if office.poll(self):return
 if now<next_poll:
  var f=ship.flight
  var in_field:bool=f.mode==f.Mode.FLYING or (f.mode==f.Mode.BERTH and f.relic_course()>=0)
  if has_flight and not read_required and transit.control=="mine" and in_field and now>=transit.next_sample:
   # Direct world links already carry movement. Keep the tighter service cadence
   # for convoy formation and pickup checks against the dispatcher's six-second window.
   transit.next_sample=now+(3500 if transit.private_samples and service.is_empty() else 1500)
   _send("flight",{"sequence":transit.sequence+1,"revision":int(berth.revision),"frame":transit.sample(ship.flight,ship.paused)})
  return
 if not read_required and not berth.is_empty():
  var reported:=int(berth.port) if berth.departed==null else -1
  if reported<0 and has_flight and transit.control!="mine":
   if transit.following:_send("manifest",{})
   else:_send("berth",{"action":"take_helm","site":int(berth.port),"revision":int(berth.revision)})
   return
  if reported<0 and berth.target!=course():
   _send("berth",{"action":"plot","site":course(),"revision":int(berth.revision)})
   return
  if reported!=site:
   var departing:=reported>=0
   var destination:=reported if departing else site
   _send("berth",{"action":"depart" if departing else "dock","site":destination,"revision":int(berth.revision)})
   return
 _send("manifest",{})

func _send(method:String,args:Dictionary) -> void:
 writing=method not in ["manifest","flight"]
 if writing:ready_manifest=false
 args["expected_player_id"]=account_id
 if method=="freight":track_order(args)
 ticket=host.send_dispatch(method,args)

func submit(row:Dictionary,local_site:int) -> void:
 if row.freight_op in ["reserve","load"] and ship and ship.flight.avionics.world.get("trade_office") and ship.flight.avionics.world.trade_office.aboard():
  status=ship.flight.avionics.world.trade_office.hint();changed.emit();return
 if row.freight_op in ["reserve","load"] and ship and not ship.flight.avionics.world.devices.online():
  status=ship.flight.avionics.world.devices.HINT;changed.emit();return
 if row.freight_op=="reserve" and ship and not Forwarding.remote(ship.flight.avionics.world):
  var idx:=offers.find_custom(func(o):return o.get("id")==row.lot and o.get("source")=="port-%d"%local_site)
  if idx<0:
   status=Forwarding.why(ship.flight.avionics.world);changed.emit();return
 if not account_enabled():
  super.submit(row,local_site);return
 if not ready_manifest or writing or berth.is_empty() or berth.departed!=null or local_site<0 or local_site!=int(berth.port):return
 var order:Dictionary={"action":row.freight_op,"lot":row.lot,"site":local_site,"revision":int(berth.revision),"fee":int(row.fee),"attempt":int(row.attempt)}
 if ticket.is_empty():_send("freight",order)
 else:
  queued=order;writing=true
 status="Sending to dispatch…";changed.emit()

func exchange(lots:int,cursor:int) -> bool:
 if ship.computer.wallet.pending():return false
 if not account_enabled() or not ready_manifest or not ticket.is_empty() or not host.pending.is_empty():return false
 if site!=ship.flight.Regions.BAZAAR_CONTACT or berth.get("port")!=site or berth.get("departed")!=null:return false
 if exchange_quote.get("policy")!="carrier-v1" or exchange_quote.cursor!=cursor:return false
 if lots<1 or lots>exchange_quote.limit or lots*exchange_quote.cost>balance:return false
 _send("exchange",{"lots":lots,"cursor":cursor,"policy":exchange_quote.policy})
 return true

func _reply(id:String,method:String,data:Dictionary,issue:String) -> void:
 if ticket!=id or not account_enabled() or account_id!=host.dispatch_player:return
 ticket="";writing=false
 var pilot=ship.store.pilot if ship and "store" in ship and ship.store and "pilot" in ship.store else null
 if pilot and pilot.actor==account_id and pilot.link and issue=="voyage_changed":pilot.link.retry()
 if method=="corridor":
  office.receive(self,data,issue);return
 if method=="spend":
  read_required=true;ready_manifest=false;next_poll=0;exchange_quote={}
  ship.computer.wallet.settle(data,issue)
  changed.emit()
  return
 if method=="exchange":
  read_required=true;ready_manifest=false;next_poll=0;exchange_quote={}
  if issue=="" and (data.get("player_id","")!=account_id or not data.has_all(["balance","received","sparks"])):
   issue="invalid_exchange_receipt"
  if issue=="":
   balance=int(data.balance)
   host.refresh_workshop()
  exchanged.emit(data if issue=="" else {},issue)
  changed.emit()
  return
 if issue!="" or data.get("player_id","")!=account_id:
  ready_manifest=false;read_required=true;next_poll=Time.get_ticks_msec()+1000
  if issue in ["service_busy","backend_unavailable","dispatch_timeout","dispatch_unavailable"]:
   status="Reconnecting to the station…" if method=="manifest" else "Checking the station for updates…"
  else:status=issue.replace("_"," ").capitalize() if issue!="" else "Dispatch identity changed."
 elif method=="manifest":
  if not data.get("berth") is Dictionary or not data.get("offers") is Array:
   status="Dispatch returned an incomplete manifest.";ready_manifest=false;read_required=true;next_poll=Time.get_ticks_msec()+5000
  else:
   if pilot and pilot.actor==account_id and pilot.link and pilot.active():pilot.link.observe_manifest(data)
   var position:Dictionary=data.berth
   var restore:bool=berth.get("revision",-1)!=position.revision
   if restore:
    _restore_position(position)
   has_flight=host.flight_capable and data.get("flight") is Dictionary
   if has_flight:transit.apply_manifest(ship,position,data.flight,restore)
   service=data.service if data.get("service") is Dictionary else {}
   industry=data.industry if data.get("industry") is Dictionary else {}
   berth=position;active=data.active if data.get("active") is Dictionary else {}
   nearby=data.nearby if data.get("nearby") is Array else []
   office.enabled=data.get("corridor","")==Office.PROJECT
   spending=data.get("spending",false)==true
   outfitting=data.get("outfitting",false)==true
   vessels=data.get("vessels",false)==true
   exchange_quote=data.get("exchange",{})
   balance=int(data.balance);offers=data.offers;read_required=false
   record_income(data.get("income",{}))
   ready_manifest=site==int(berth.port) if berth.departed==null else site<0
   next_poll=Time.get_ticks_msec()+5000 if ready_manifest else 0
   if has_flight and position.departed!=null and transit.control!="mine" and not transit.following:next_poll=0
   if status!="Ship still in transit" or ready_manifest:status=""
 elif method=="flight":
  transit.sequence=int(data.sequence)
  if queued.is_empty():return
 else:
  if method=="berth" and data.get("berth") is Dictionary:berth=data.berth
  read_required=true;ready_manifest=false;next_poll=0
  if method=="freight":
   receipt(data)
   status={0:"Reservation released.",1:"Consignment reserved.",2:"Freight secured aboard.",3:"Delivered. Carrier fee credited."}.get(int(data.get("stage",-1)),"Dispatch updated.")
 if not queued.is_empty():
  var order:=queued
  queued={}
  if issue=="" and ready_manifest and berth.departed==null and int(berth.revision)==order.revision and site==order.site:
   _send("freight",order)
 changed.emit()

# Compare lifetime totals, not wallet balances. An exchange or a manifest
# retry cannot trigger an income notice. First sync establishes the baseline.
func record_income(totals:Dictionary) -> void:
 if not income.is_empty():
  var labels:PackedStringArray=[]
  var earned:=0
  for key in ACTIVITIES:
   var gain:=int(totals.get(key,0))-int(income.get(key,0))
   if gain>0:
    earned+=gain;labels.append(ACTIVITIES[key])
  if earned>0:ship.notify("%s   ·   +%d cr"%[labels[0] if labels.size()==1 else "Egregore",earned])
 income=totals

func _restore_position(position:Dictionary) -> void:
 var flight=ship.flight
 var index:int=flight.Regions.BERTH_CONTACT.find(int(position.port))
 if index<0:return
 var docked:bool=position.departed==null
 if site==int(position.port) and docked:return
 if not docked and site<0 and not berth.is_empty() and int(berth.port)==int(position.port):
  if position.target!=null and flight.autopilot.mark_sector<0:flight.avionics.navigate_to(int(position.target))
  return
 # A transport passenger's shore location is independent of the ship.
 if ship.outside and ship.store.shore_berth<0:ship.store.shore_berth=ship.visit_berth()
 flight.reset(index)
 ship.store.berth=index
 if not docked:
  flight.mode=flight.Mode.FLYING;flight.location+=Vector3.UP*6;flight.lab.staff_visible(false);flight.sync_view()
  if position.target!=null and flight.autopilot.mark_sector<0:flight.avionics.navigate_to(int(position.target))
 site=int(position.port) if docked else -1
 if ship.outside and ship.visit_berth()>=0:ship.restore_shore()

func course() -> int:
 var flight=ship.flight
 if not ship.store.recall.is_empty():return flight.Regions.BERTH_CONTACT[ship.visit_berth()]
 if site>=0:return site
 # Free-space navigation has no dock transaction. Keep the last real berth target.
 if flight.relic_course()>=0 or flight.autopilot.mark_sector>=0 or flight.autopilot.destination==flight.Regions.BEACON:
  if berth.get("target")!=null:return int(berth.target)
  return int(berth.get("port",0))
 if flight.autopilot.destination>=0:return flight.autopilot.destination
 if flight.avionics.arrival_target in flight.Regions.BERTH_CONTACT:return int(flight.avionics.arrival_target)
 return int(flight.Regions.BERTH_CONTACT[flight.destination])

func observe() -> void:
 if not account_enabled():
  if account_id!="":reset_account()
  return
 var physical:int=ship.computer.freight_port() if ship.store.recall.is_empty() else -1
 var selected:=course()
 if site!=physical or selected!=last_course:next_poll=0;ready_manifest=false
 last_course=selected
 poll(ship.profile,0,physical)
