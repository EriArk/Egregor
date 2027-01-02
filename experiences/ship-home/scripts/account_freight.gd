# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/captain_freight.gd"
const Forwarding = preload("registry/freight_permit.gd")
const YardBoard = preload("school_map/board.gd")
const Trial = preload("freight_trial.gd")
const ManifestMoney = preload("port_pay/manifest.gd")
const MANIFEST_MS := 5000
# Only the reasons emitted by captain::quote and captain::rates for local lots.
const FREIGHT_REASONS := [
 "Issuer unavailable", "Supplier has insufficient free stock",
 "Quote does not cover the goods and carriage", "Issuer cannot fund this lot",
 "Port working capital unavailable", "Regional freight budget unavailable",
 "No round trip between the freight ports"
]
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
# Optional server-side observation, valid only with this confirmed berth.
var _freight_read:Dictionary={}
var _outbound:Dictionary={}
var freight_outbound:Dictionary:
 get:return _outbound if freight_current(site) else {}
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
var starter_remaining:Variant=null
var payment_version:=0
var freight_support:Variant=null
var _manifest_cursor:=-1
var _exchange_due:Dictionary={}
var income:Dictionary={}
# The chart can attach after a regular manifest. Retain its filtered yard
# projection for the original pilot and mooring, never the full response.
var yard_reading:Dictionary={}
var logbook:=preload("haul/carrier_pages.gd").new()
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
 logbook.clear()
 if ticket!="" and ticket==_voyage_ticket:
  ticket="";writing=not queued.is_empty()
 _voyage_ticket="";_manifest_context={};yard_reading={}
 _access=Trial.WAIT;_manifest_due=0
 _forget_offers()
 ready_manifest=false;read_required=true;next_poll=0;last_course=-1

func reset_account() -> void:
 logbook.clear()
 _forget_offers()
 _exchange_due={}
 _manifest_cursor=-1;starter_remaining=null;freight_support=null;payment_version=0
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
 if site!=local_site:
  _forget_offers()
  next_poll=0
  if _manifest_context.has("site"):_manifest_context.site=-1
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
 # A spend reply also belongs to the sending pilot instance and host.
 if method in ["manifest","spend"]:
  var pilot=_pilot()
  _manifest_context={"pilot":weakref(pilot) if pilot is Object else null,"client":weakref(host),
   "profile":profile,"actor":account_id,"site":site,"started":Time.get_ticks_msec()}
 args["expected_player_id"]=account_id
 if method=="freight":
  if args.get("action")=="reserve":logbook.prepare(self,args)
  track_order(args)
 ticket=host.send_dispatch(method,args)
 _voyage_ticket=ticket if method in ["manifest","berth","flight"] else ""

func _same_pilot(context:Dictionary,pilot) -> bool:
 return context.pilot and context.pilot.get_ref()==pilot and context.client.get_ref()==host \
  and context.profile==profile and context.actor==account_id

# UI observations are bound to a particular pilot instance and confirmed visit.
# A chart-only GET cannot publish a quote or extend the manifest's lifetime.
func _forget_offers()->void:
 _freight_read={}
 _outbound={}
 if queued.get("action")=="reserve":queued={};writing=false

func freight_current(at:int)->bool:
 if at<0 or at!=site or not ready_manifest or read_required or writing or not queued.is_empty():return false
 if _freight_read.is_empty() or not account_enabled() or account_id!=host.dispatch_player or _visiting():return false
 if profile!=ship.profile or not ship.computer is Object or not ship.computer.has_method("freight_port") or ship.computer.freight_port()!=at:return false
 var pilot=_pilot()
 return _same_pilot(_freight_read,pilot) and ManifestMoney.owner(pilot,ship.profile,account_id) \
  and _freight_read.site==at and berth.get("port")==at and berth.has("departed") and berth.departed==null \
  and berth.get("revision")==_freight_read.revision and Time.get_ticks_msec()<_manifest_due

func _listed_offer(note:Dictionary)->bool:
 if not note.get("lot") is String or note.lot.is_empty():return false
 for row in offers:
  if not row is Dictionary or row.get("lot")!=null or row.get("id")!=note.lot:continue
  var lot:Dictionary=ship.computer.freight.network(row)
  if not lot.is_empty() and lot.source==site and lot.stage==0 and lot.dest==note.get("dest",lot.dest):return true
 return false

func _observe_freight(context:Dictionary,data:Dictionary)->void:
 _outbound={}
 _freight_read={}
 if not ready_manifest or site<0 or berth.departed!=null:return
 if context.get("site")!=site or Time.get_ticks_msec()-context.started>=MANIFEST_MS:
  next_poll=0
  return
 _freight_read=context.merged({"revision":int(berth.revision)})
 var note:Variant=data.get("freight_outbound")
 if note is Dictionary and ManifestMoney.Money.whole(note.get("site"),site,site) and note.get("code") is String:
  if note.code=="ready" and not _listed_offer(note):
   # A hint with no corresponding row cannot authorize another shipment.
   _freight_read={}
   next_poll=Time.get_ticks_msec()+1000
   return
  _outbound=note.duplicate()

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

# Recheck exactly the displayed warehouse offer, also after an intervening GET.
# Never send the UI snapshot with the wire command.
func _can_reserve(order:Dictionary,shown:Dictionary)->bool:
 if not freight_current(order.site) or not active.is_empty() or service.get("status")=="active":return false
 var pc=ship.computer
 if pc.visiting() or pc.freight_port()!=site or not pc.use_shared_freight() or not ship.store.writable:return false
 if ship.store.owner!=profile or ship.crew.seat or ship.flight.remote_helm or ship.instruments.radio.pending!="":return false
 if shown.get("id")!=order.lot or shown.get("fee")!=order.fee or shown.get("attempt")!=order.attempt:return false
 if shown.get("stage")!=0 or not shown.get("shared",false) or site not in [shown.get("source"),shown.get("dest")]:return false
 var w=ship.flight.avionics.world
 if not w.devices.online() or w.consignment_aboard() or (w.expedition.get("carrier")=="private" and w.expedition.get("phase")!="done"):return false
 for item in offers:
  if item is Dictionary and item.get("lot")==null and item.get("id")==order.lot and pc.freight.network(item)==shown:
   if shown.source==site:return not pc.freight.recommend([shown]).is_empty()
   return Forwarding.remote(w) and pc.freight.can_collect(shown)
 return false

func _changed_offer()->void:
 status=preload("game_language.gd").t("Listing changed","quay-jobs")
 next_poll=0

func submit(row:Dictionary,local_site:int) -> void:
 if _visiting():return
 if row.freight_op in ["reserve","load"] and ship and ship.flight.avionics.world.get("trade_office") and ship.flight.avionics.world.trade_office.aboard():
  status=ship.flight.avionics.world.trade_office.hint();changed.emit();return
 if row.freight_op in ["reserve","load"] and ship and not ship.flight.avionics.world.devices.online():
  status=ship.flight.avionics.world.devices.HINT;changed.emit();return
 if row.freight_op=="reserve" and ship and not account_enabled():
  var idx:=offers.find_custom(func(o):return o is Dictionary and o.get("id")==row.lot and o.get("source")=="port-%d"%local_site)
  if idx<0 and not Forwarding.remote(ship.flight.avionics.world):
   status=Forwarding.why(ship.flight.avionics.world);changed.emit();return
 if not account_enabled():
  super.submit(row,local_site);return
 if not ready_manifest or writing or berth.is_empty() or berth.departed!=null or local_site<0 or local_site!=int(berth.port):return
 var order:Dictionary={"action":row.freight_op,"lot":row.lot,"site":local_site,"revision":int(berth.revision),"fee":int(row.fee),"attempt":int(row.attempt)}
 if row.freight_op=="reserve":
  if not _can_reserve(order,row.get("shipment",{})) or (not ticket.is_empty() and _manifest_context.has("berth")):
   _changed_offer();changed.emit();return
 if ticket.is_empty():_send("freight",order)
 else:
  queued=order;writing=true
  if order.action=="reserve":queued._shown=row.shipment.duplicate()
 status="Sending to dispatch…";changed.emit()

func exchange(lots:int,cursor:int) -> bool:
 if _visiting():return false
 if ship.computer.wallet.pending():return false
 if not account_enabled() or not ready_manifest or not ticket.is_empty() or not host.pending.is_empty():return false
 if site!=ship.flight.Regions.BAZAAR_CONTACT or berth.get("port")!=site or berth.get("departed")!=null:return false
 if exchange_quote.get("policy")!="carrier-v1" or exchange_quote.cursor!=cursor:return false
 if lots<1 or lots>exchange_quote.limit or lots*exchange_quote.cost>balance:return false
 # A replay may include later transactions, but must cover this exact lot count.
 _exchange_due={"cursor":cursor+lots*ManifestMoney.LOT_COST,"award":lots*ManifestMoney.LOT_SPARKS}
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

# A delayed read cannot undo a payment already confirmed by dispatch.
func require_manifest_cursor(value:int)->void:
 _manifest_cursor=maxi(_manifest_cursor,value)

func _clear_manifest_money()->void:
 balance=0;starter_remaining=null;freight_support=null;payment_version=0;exchange_quote={}
 spending=false;outfitting=false;vessels=false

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
 if method in ["manifest","spend"] and (not account_enabled() or profile!=ship.profile or account_id!=host.dispatch_player \
   or not same_pilot or (method=="spend" and context.is_empty())):
  _forget_offers()
  ticket="";writing=false;ready_manifest=false;read_required=true;next_poll=Time.get_ticks_msec()+1000
  _clear_manifest_money()
  changed.emit()
  return
 if not account_enabled() or account_id!=host.dispatch_player:return
 ticket="";writing=false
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
  var due:=_exchange_due
  _exchange_due={}
  if issue=="" and (data.get("player_id","")!=account_id or due.is_empty()
    or not ManifestMoney.Money.whole(data.get("cursor"),maxi(_manifest_cursor,due.cursor))
    or not ManifestMoney.Money.whole(data.get("received"),due.award,due.award)
    or not ManifestMoney.Money.whole(data.get("balance")) or not ManifestMoney.Money.whole(data.get("sparks"))):
   issue="invalid_exchange_receipt"
  if issue=="":
   require_manifest_cursor(int(data.cursor))
   balance=int(data.balance)
   host.refresh_workshop()
  exchanged.emit(data if issue=="" else {},issue)
  changed.emit()
  return
 if issue!="" or data.get("player_id","")!=account_id:
  if method=="manifest":_clear_manifest_money()
  ready_manifest=false;read_required=true;next_poll=Time.get_ticks_msec()+1000
  if issue in ["service_busy","backend_unavailable","dispatch_timeout","dispatch_unavailable"]:
   status="Reconnecting to the station…" if method=="manifest" else "Checking the station for updates…"
  elif issue=="Ship still in transit":status=issue
  else:status=issue.replace("_"," ").capitalize() if issue!="" else "Dispatch identity changed."
 elif method=="manifest":
  var funds:=ManifestMoney.read(data,pilot,profile,account_id,_manifest_cursor)
  if funds.is_empty() or not data.get("offers") is Array:
   _clear_manifest_money()
   status="Dispatch returned an incomplete manifest.";ready_manifest=false;read_required=true;next_poll=Time.get_ticks_msec()+5000
  else:
   if pilot.link:pilot.link.observe_manifest(data)
   # Observing a voyage can reload the pilot before its balance is published.
   if _pilot()!=pilot or not account_enabled() or profile!=ship.profile or account_id!=host.dispatch_player \
     or not ManifestMoney.owner(pilot,profile,account_id) or (not context.is_empty() and not _same_pilot(context,pilot)):
    _clear_manifest_money()
    _forget_offers()
    ready_manifest=false;read_required=true;next_poll=Time.get_ticks_msec()+1000
    changed.emit()
    return
   _access=Trial.access(data,pilot,account_id)
   var position:Dictionary=data.berth
   _apply_position(position,data.get("flight"),pilot)
   service=data.service if data.get("service") is Dictionary else {}
   industry=data.industry if data.get("industry") is Dictionary else {}
   berth=position;active=data.active if data.get("active") is Dictionary else {}
   nearby=data.nearby if data.get("nearby") is Array else []
   office.enabled=data.get("corridor","")==Office.PROJECT
   if same_pilot:reed.observe(data)
   spending=funds.spending;outfitting=funds.outfitting;vessels=funds.vessels
   exchange_quote=funds.exchange
   if exchange_quote.has("cursor"):_manifest_cursor=exchange_quote.cursor
   starter_remaining=funds.starter;freight_support=funds.support;payment_version=funds.version
   balance=funds.balance;offers=data.offers;read_required=false
   logbook.observe(self,pilot,data)
   record_income(funds.income)
   ready_manifest=site==int(berth.port) if berth.departed==null else site<0
   _manifest_due=Time.get_ticks_msec()+MANIFEST_MS
   next_poll=_manifest_due if ready_manifest else 0
   _observe_freight(context,data)
   if same_pilot and queued.is_empty():_remember_yard(pilot,data)
   if has_flight and position.departed!=null and transit.control!="mine" and not transit.following:next_poll=0
   if status!="Ship still in transit" or ready_manifest:status=""
   if ready_manifest and offers.is_empty() and active.is_empty() and data.get("freight_unavailable") in FREIGHT_REASONS:
    status=data.freight_unavailable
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
   var shown:Dictionary=order.get("_shown",{})
   order.erase("_shown")
   if order.action=="reserve" and not _can_reserve(order,shown):_changed_offer()
   else:_send("freight",order)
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
