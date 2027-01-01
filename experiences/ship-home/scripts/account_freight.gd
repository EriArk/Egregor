# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/captain_freight.gd"
const Forwarding = preload("registry/freight_permit.gd")
const YardBoard = preload("school_map/board.gd")
const Trial = preload("freight_trial.gd")
const MANIFEST_MS := 5000
## The shell owns authentication. The native world owns this account's berth and pallet.
var host
var ship
var transit:=preload("res://scripts/shared_flight.gd").new()
var has_flight:=false
const Office=preload("transit_office.gd")
var office:=Office.new()
const Notice=preload("meridian_watch/notice.gd")
var reed:=Notice.new()
var account_id := ""
var berth:Dictionary = {}
var ticket := ""
var _voyage_ticket := ""
var _access: int = Trial.WAIT
var _manifest_due := 0
var read_required := true
var last_course := -1
var queued:Dictionary = {}
var spending:=false
var outfitting:=false
var vessels:=false
var exchange_quote:Dictionary={}
var income:Dictionary={}
# The chart can attach after a regular manifest. Retain its filtered yard
# projection for the original pilot and mooring, never the full response.
var yard_reading:Dictionary={}
var _yard_after:=0
var _manifest_context:Dictionary={}
const ACTIVITIES:={"fishing":"Fishing","botany":"Botany","mining":"Mining","hunting":"Hunting",
 "cooking":"Cooking","refining":"Refining","fabrication":"Fabrication"}
signal exchanged(receipt:Dictionary,issue:String)

func configure(home,client) -> void:
 ship=home
 host=client
 host.dispatch_reply.connect(_reply)

func account_enabled() -> bool:
 return is_instance_valid(host) and ship.computer.shared_dispatch.port==0 and host.dispatch_enabled and host.boarding_authorized and host.profile_id==ship.profile and not ship.profile.is_empty()

func _visiting() -> bool:
 return ship and "crew" in ship and ship.crew and ship.crew.bridge.guest

# The visitor borrows Flight for the captain's view. Retire only the old
# position request, even if its reply arrives after disembarkation. Keep
# receipts and the personal berth. The next poll reads that berth first.
func park_for_visit() -> void:
 if ticket!="" and ticket==_voyage_ticket:
  ticket="";writing=not queued.is_empty()
 _voyage_ticket="";_manifest_context={};yard_reading={}
 _access=Trial.WAIT;_manifest_due=0
 ready_manifest=false;read_required=true;next_poll=0;last_course=-1

func reset_account() -> void:
 yard_reading={};_manifest_context={};_yard_after=0;_voyage_ticket=""
 _access=Trial.WAIT;_manifest_due=0
 office=Office.new()
 reed=Notice.new()
 transit.clear(ship.flight);has_flight=false;spending=false;outfitting=false;vessels=false;exchange_quote={};income={}
 profile="";account_id="";berth={};ticket="";last_course=-1;queued={};read_required=true
 active={};service={};industry={};offers=[];nearby=[];balance=0;ready_manifest=false;writing=false;next_poll=0;status=""
 if busy:cancel_request();busy=false
 port=0;site=-2;key=""
 changed.emit()

func poll(identity:String,endpoint:int,local_site:int) -> void:
 if _visiting():return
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
 if reed.poll(self,now):return
 if office.poll(self):return
 if now<next_poll:
  var f=ship.flight
  var in_field:bool=f.mode==f.Mode.FLYING or (f.mode==f.Mode.BERTH and f.relic_course()>=0)
  if has_flight and not read_required and transit.control=="mine" and in_field and now>=transit.next_sample:
   var access:=_movement_access()
   if access!=Trial.GENERAL and (access!=Trial.OPEN or int(berth.port) not in Trial.CORRIDOR):return
   # Direct world links already carry movement. Keep the tighter service cadence
   # for convoy formation and pickup checks against the dispatcher's six-second window.
   transit.next_sample=now+(3500 if transit.private_samples and service.is_empty() else 1500)
   _send("flight",{"sequence":transit.sequence+1,"revision":int(berth.revision),"frame":transit.sample(ship.flight,ship.paused)})
  return
 if not read_required and not berth.is_empty():
  var reported:=int(berth.port) if berth.departed==null else -1
  if reported<0 and has_flight and transit.control!="mine":
   if transit.following:_send("manifest",{})
   else:_maneuver("take_helm",int(berth.port))
   return
  if reported<0:
   var target:=course()
   if berth.target!=target:
    _maneuver("plot",target)
    return
  if reported!=site:
   var departing:=reported>=0
   var destination:=reported if departing else site
   _maneuver("depart" if departing else "dock",destination)
   return
 _send("manifest",{})

func _movement_access() -> int:
 if _access!=Trial.OPEN:return _access
 var pilot=_pilot()
 if not pilot or pilot.actor!=account_id or not pilot.course.completed("helm"):return Trial.WAIT
 return Trial.RETURNING if pilot.course.completed("dock") else Trial.OPEN

func _maneuver(action:String,target:int) -> void:
 # Docking at Lantern selects contact 1 on the instruments. Keep the
 # dispatcher's current leg until the pilot actually chooses a legal one.
 if not Trial.permits(_movement_access(),action,int(berth.port),target):
  next_poll=_manifest_due
  if Time.get_ticks_msec()>=next_poll:_send("manifest",{})
  return
 _send("berth",{"action":action,"site":target,"revision":int(berth.revision)})

func _pilot():
 return ship.store.pilot if ship and "store" in ship and ship.store and "pilot" in ship.store else null

func _send(method:String,args:Dictionary) -> void:
 if _visiting():return
 writing=method not in ["manifest","flight"]
 if writing:ready_manifest=false
 _manifest_context={}
 if method=="manifest":
  var pilot=_pilot()
  _manifest_context={"pilot":weakref(pilot) if pilot is Object else null,"client":weakref(host),
   "profile":profile,"actor":account_id}
 args["expected_player_id"]=account_id
 if method=="freight":track_order(args)
 ticket=host.send_dispatch(method,args)
 _voyage_ticket=ticket if method in ["manifest","berth","flight"] else ""

func _same_pilot(context:Dictionary,pilot) -> bool:
 return context.pilot and context.pilot.get_ref()==pilot and context.client.get_ref()==host \
  and context.profile==profile and context.actor==account_id

func _yard_berth() -> bool:
 if _visiting():return false
 # A failed ordinary read may have left a previous address, or none yet.
 # Its replacement must prove the current port without enabling freight.
 if read_required:
  return not ready_manifest and (berth.is_empty() or YardBoard.docked(berth,site))
 return ready_manifest and YardBoard.docked(berth,site)

func valid_yard(pilot,reading:Dictionary) -> bool:
 if reading.is_empty() or not is_same(reading,yard_reading):return false
 if Time.get_ticks_msec()<reading.until and _same_pilot(reading,pilot) and site==reading.port \
   and reading.ready==ready_manifest and is_same(reading.berth,berth) and _yard_berth() \
   and (berth.is_empty() or berth.revision==reading.revision) \
   and YardBoard.authorized(ship,self,pilot):return true
 yard_reading={}
 return false

func _remember_yard(pilot,data:Dictionary) -> void:
 yard_reading={}
 if not data.get("nearshore") is Dictionary or not _yard_berth() or not YardBoard.authorized(ship,self,pilot):return
 var report:=YardBoard.yard_report(data,account_id)
 if report.is_empty():return
 yard_reading={"pilot":weakref(pilot),"client":weakref(host),"profile":profile,"actor":account_id,
  "berth":berth,"port":site,"revision":int(data.berth.revision),"ready":ready_manifest,"report":report,
  "until":Time.get_ticks_msec()+YardBoard.FRESH_MS}

# Home stops polling in Start. Share the normal dispatch ticket, but never
# enter poll() here: it can retry a debit, change berth or request the helm.
func refresh_yard(pilot) -> void:
 var now:=Time.get_ticks_msec()
 if now<next_poll or now<_yard_after or not ticket.is_empty() or not queued.is_empty() \
   or not ship.get("paused") or ship.get("closing") or ship.get("suspended_for_focus") or ship.get("transit_locked") \
   or not YardBoard.authorized(ship,self,pilot) or not host.pending.is_empty() \
   or not _yard_berth():return
 _yard_after=now+MANIFEST_MS
 _send("manifest",{})
 if not ticket.is_empty():
  _manifest_context.merge({"berth":berth,"port":site,"revision":berth.get("revision"),"ready":ready_manifest})

func _yard_reply(chart:Dictionary,pilot,data:Dictionary,issue:String) -> void:
 if not issue.is_empty() or site!=chart.port or not is_same(berth,chart.berth) \
   or berth.get("revision")!=chart.revision or chart.ready!=ready_manifest or not _yard_berth() \
   or not data.get("offers") is Array or not data.get("berth") is Dictionary \
   or not YardBoard.docked(data.berth,site) or (not berth.is_empty() and data.berth.revision!=chart.revision):return
 _remember_yard(pilot,data)
 if not yard_reading.is_empty() and ready_manifest:next_poll=maxi(next_poll,_yard_after)

func submit(row:Dictionary,local_site:int) -> void:
 if _visiting():return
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
 if _visiting():return false
 if ship.computer.wallet.pending():return false
 if not account_enabled() or not ready_manifest or not ticket.is_empty() or not host.pending.is_empty():return false
 if site!=ship.flight.Regions.BAZAAR_CONTACT or berth.get("port")!=site or berth.get("departed")!=null:return false
 if exchange_quote.get("policy")!="carrier-v1" or exchange_quote.cursor!=cursor:return false
 if lots<1 or lots>exchange_quote.limit or lots*exchange_quote.cost>balance:return false
 _send("exchange",{"lots":lots,"cursor":cursor,"policy":exchange_quote.policy})
 return true

func _position_issue(incoming:Variant,maneuver:bool) -> String:
 if not incoming is Dictionary or not Trial.Yard.whole(incoming.get("revision"),0,Trial.Yard.MAX_TOTAL) \
   or not Trial.Yard.whole(incoming.get("port")) or not incoming.has("departed"):return "invalid_berth"
 if incoming.departed!=null and (not Trial.Yard.whole(incoming.departed,0,Trial.Yard.MAX_TOTAL) \
   or not incoming.has("target") or (incoming.target!=null and not Trial.Yard.whole(incoming.target))):
  return "invalid_berth"
 # A read can skip revisions. Each successful native maneuver advances
 # exactly once, and samples never change the route at the same revision.
 var prior:=int(berth.get("revision",-1))
 if incoming.revision<prior or (maneuver and (prior<0 or incoming.revision!=prior+1)):return "stale_berth"
 if incoming.revision==prior:
  for field in ["port","departed","target","due"]:
   if incoming.get(field)!=berth.get(field):return "stale_berth"
 return ""

func _reply(id:String,method:String,data:Dictionary,issue:String) -> void:
 if id.is_empty() or ticket!=id:return
 if _visiting() and method in ["manifest","berth","flight"]:
  park_for_visit();return
 _voyage_ticket=""
 var pilot=_pilot()
 var context:=_manifest_context
 _manifest_context={}
 var same_pilot:bool=context.is_empty() or _same_pilot(context,pilot)
 if method=="manifest":
  yard_reading={}
 if context.has("berth"):
  _yard_after=Time.get_ticks_msec()+MANIFEST_MS
  ticket=""
  # This reply is for the open book only, even if the menu has since
  # closed. Do not restore position, publish claims or drain queued orders.
  if method=="manifest" and same_pilot and account_enabled() and account_id==host.dispatch_player:
   _yard_reply(context,pilot,data,issue)
  return
 if not account_enabled() or account_id!=host.dispatch_player:return
 ticket="";writing=false
 if method=="manifest" and context.get("pilot") and not same_pilot:
  ready_manifest=false;read_required=true;next_poll=0
  return
 if issue=="" and method in ["manifest","berth"] and data.get("player_id")==account_id:
  issue=_position_issue(data.get("berth"),method=="berth")
 if pilot and pilot.actor==account_id and pilot.link and issue=="voyage_changed":pilot.link.retry()
 if method=="corridor":
  if reed.consume(self,pilot,data,issue):return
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
  elif issue=="Ship still in transit":status=issue
  else:status=issue.replace("_"," ").capitalize() if issue!="" else "Dispatch identity changed."
 elif method=="manifest":
  if not data.get("offers") is Array:
   status="Dispatch returned an incomplete manifest.";ready_manifest=false;read_required=true;next_poll=Time.get_ticks_msec()+5000
  else:
   if pilot and pilot.actor==account_id and pilot.link and pilot.active():pilot.link.observe_manifest(data)
   _access=Trial.access(data,pilot,account_id)
   var position:Dictionary=data.berth
   _apply_position(position,data.get("flight"),pilot)
   service=data.service if data.get("service") is Dictionary else {}
   industry=data.industry if data.get("industry") is Dictionary else {}
   berth=position;active=data.active if data.get("active") is Dictionary else {}
   nearby=data.nearby if data.get("nearby") is Array else []
   office.enabled=data.get("corridor","")==Office.PROJECT
   if same_pilot:reed.observe(data)
   spending=data.get("spending",false)==true
   outfitting=data.get("outfitting",false)==true
   vessels=data.get("vessels",false)==true
   exchange_quote=data.get("exchange",{})
   balance=int(data.balance);offers=data.offers;read_required=false
   record_income(data.get("income",{}))
   ready_manifest=site==int(berth.port) if berth.departed==null else site<0
   _manifest_due=Time.get_ticks_msec()+MANIFEST_MS
   next_poll=_manifest_due if ready_manifest else 0
   if same_pilot and queued.is_empty():_remember_yard(pilot,data)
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

func _apply_position(position:Dictionary,flight_data:Variant,pilot) -> void:
 has_flight=host.flight_capable and flight_data is Dictionary
 var restore:bool=berth.get("revision",-1)!=position.revision
 # A new login still needs the usual revision-checked take_helm. A transfer
 # away from a live local writer must instead follow the new writer.
 var displaced:bool=has_flight and transit.control=="mine" and flight_data.control=="remote"
 # A late manifest can still show a service stop or an airborne frame.
 # Keep the server's actual berth and revision for the remaining CAS steps.
 # SharedFlight also restores on first acquiring the helm, even without restore.
 if not displaced and not transit.following and (Trial.landed(ship,pilot,_access) or Trial.on_apron(ship,pilot,_access)):
  site=Trial.Route.HOME
  restore=false
  if has_flight:flight_data=flight_data.merged({"frame":null},true)
 elif restore:
  _restore_position(position)
 if has_flight:transit.apply_manifest(ship,position,flight_data,restore)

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
 if docked and ship.outside and ship.store.shore_berth<0:ship.store.shore_berth=ship.visit_berth()
 flight.reset(index)
 ship.store.berth=index
 if not docked:
  flight.mode=flight.Mode.FLYING;flight.location+=Vector3.UP*6;flight.lab.staff_visible(false);flight.sync_view()
  if position.target!=null and flight.autopilot.mark_sector<0:flight.avionics.navigate_to(int(position.target))
 site=int(position.port) if docked else -1
 if ship.outside and docked and ship.visit_berth()>=0:ship.restore_shore()
 elif ship.outside and not docked and ship.get("footing"):
  ship.footing.resume_flight=true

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
 if _visiting():return
 if not account_enabled():
  if account_id!="":reset_account()
  return
 var physical:int=ship.computer.freight_port() if ship.store.recall.is_empty() else -1
 var selected:=course()
 if site!=physical or selected!=last_course:next_poll=0;ready_manifest=false
 last_course=selected
 poll(ship.profile,0,physical)
