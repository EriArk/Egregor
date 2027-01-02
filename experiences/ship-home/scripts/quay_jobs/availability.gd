# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read-only dispatch shared by the diary, coach, clerk and jobs board.
## Neither a quotation nor a map pin takes custody of a pallet.
const Proceeds=preload("../haul/proceeds.gd")
const Lang=preload("../game_language.gd")
const Places=preload("../school_map/words.gd")
const Traffic=preload("traffic.gd")
const Reading=preload("attention.gd")
const Forwarding=preload("../registry/freight_permit.gd")
const Money=preload("../port_pay/settlement.gd")
const Repair=preload("../port_pay/dock_repair.gd")
const OUTBOUND={"reserved":"net_reserved","aboard":"net_aboard","in_transit":"net_transit",
 "gathering":"gathering","buyer_funds":"unfunded","region_funds":"net_region","margin":"margin",
 "route":"net_route","transship":"net_transfer"}
const TITLES={
 "net_reserved":"Booked","net_aboard":"On board","net_transit":"Cargo in transit",
 "net_region":"Pay on hold","net_route":"No route",
 "net_transfer":"Transfer",
 "ready":"Freight available","empty":"No outbound cargo","gathering":"Waiting for stock",
 "unfunded":"Buyer short of funds","storage":"Warehouse full","busy":"Carriers busy",
 "fleet_fuel":"Fleet low on fuel","margin":"Rate too low","module":"Compression offline",
 "hold":"Hold occupied","fuel":"Low fuel","range":"Out of range","drive":"Check the drive","stale":"Listing changed",
 "pending":"Checking dispatch","away":"Ship away","restricted":"Captain unavailable","held":"Current job",
 "pickup":"Reserved for pickup","pickup_queue":"Waiting to load","loading":"Loading",
 "in_transit":"Cargo in transit","arrival_queue":"Waiting to unload","unloading":"Unloading","distress":"Carrier in distress"}
const REASONS={
 "net_reserved":"Pickup booked · %s","net_aboard":"Loaded · %s",
 "net_transit":"Under way · %s","net_region":"No pay available yet · %s",
 "net_route":"No return route · %s","net_transfer":"Check transfers on the freight board · %s",
 "empty":"Waiting for a new order here. Pickup time unknown.",
 "gathering":"%s needs supplies. No lot is ready yet.",
 "unfunded":"%s cannot cover the goods and freight.",
 "storage":"No room for a delivery at %s.",
 "busy":"%s is waiting for a carrier.",
 "fleet_fuel":"Carriers need fuel for the run to %s.",
 "margin":"No profitable offer for %s at this rate.",
 "module":"Fit your compression module in the hold below deck.",
 "hold":"Finish the current haul to free the hold.",
 "range":"Even a full tank is too little for the run to %s.",
 "drive":"Check power and flight modules before launch.",
 "stale":"Check the latest offer on the jobs board.",
 "pending":"Waiting for dispatch to confirm local orders.",
 "away":"Dock your ship here to take freight.",
 "restricted":"Check your captain profile and save access.",
 "held":"Check your current shipment in the journal."}
const ACTIONS={"freight":"See jobs","fit":"Fit module","shift":"Dock shift","watch":"Alert me",
 "unwatch":"Cancel alert","track":"Track ship","mark":"Mark port","journal":"Journal","review":"Check jobs"}

static func t(_pc,phrase:String)->String:
 return Lang.t(phrase,"quay-jobs")

# Translate a chart name only for display. Addresses and native IDs stay intact.
static func port_name(id:int,source:String,translate:bool)->String:
 if not translate or id not in Places.R.nearshore.berths or source!=Places.R.CONTACTS[id].name:return source
 return Places.port_name(id)

static func place(pc,id:int)->String:
 return port_name(id,pc.ship.flight.avionics.CATALOG[id].name,true)

static func label(pc,op:String)->String:
 return t(pc,ACTIONS[op])

static func _hold_busy(w,feed)->bool:
 return w.consignment_aboard() or feed.service.get("status")=="active" \
  or (w.expedition.get("carrier")=="private" and w.expedition.get("phase")!="done")

# Only the current account's reply at the current berth can describe network
# work. Local NPCs do not take cargo from the account dispatcher's books.
static func waiting(pc)->bool:
 if not pc.use_shared_freight():return false
 var site:int=pc.freight_port()
 var feed=pc.captain_freight
 if feed.writing or not feed.ready_manifest or feed.site!=site or feed.profile!=pc.ship.profile:return true
 if not feed.account_enabled() or site<0:return false
 if feed.berth.get("port",-1)!=site or not feed.berth.has("departed") or feed.berth.departed!=null:return true
 return feed.has_method("freight_current") and not feed.freight_current(site)

# A buyer may sign here and pay when the ship comes back loaded. A
# shared collection needs current terms priced from this buyer's berth.
static func collection(lot:Dictionary,site:int)->bool:
 return Forwarding.from_buyer(lot,site) and (not lot.get("shared",true) \
  or lot.get("collection",{}).get("origin",-1)==site)

static func booking_site(lot:Dictionary,site:int)->int:
 return site if collection(lot,site) else lot.source

static func pickup_label(pc,lot:Dictionary)->String:
 return t(pc,"%s · pickup at %s")%[pc.ship.training.trip.payday.cargo_label(lot),place(pc,lot.source)]

static func stock_ready(w,job:Dictionary)->bool:
 var stock:int=w.Board.quantity(w.ports[str(job.source)],job.good)
 return stock>=job.units and (job.good!=w.Food.FOOD or stock>=w.reserved_exports(job.source,job.good))

static func _offers(pc,site:int,lots:Array)->Dictionary:
 var a=pc.ship.flight.avionics
 var w=a.world
 var fallback:Dictionary={}
 if pc.use_shared_freight():
  var feed=pc.captain_freight
  for item in feed.offers:
   if not item is Dictionary or item.get("lot")!=null:continue
   var lot:Dictionary=pc.freight.network(item)
   if lot.is_empty():fallback={"code":"stale"}
   elif lot.source==site and lot.stage==0:lots.append(lot)
   elif collection(lot,site) and feed.account_enabled() and Forwarding.remote(w):lots.append(lot)
  var note:Variant=feed.get("freight_outbound")
  if feed.account_enabled() and note is Dictionary and note.get("site")==site:
   var code:Variant=note.get("code")
   if code is String and OUTBOUND.has(code):
    fallback={"code":OUTBOUND[code],"network":true}
    if Money.whole(note.get("dest"),0,a.CATALOG.size()-1):
     var target:=int(note.dest)
     if target!=site and w.ports.has(str(target)) and a.CATALOG[target].sector==a.sector:fallback.dest=target
    if code in ["reserved","aboard","in_transit"] and note.get("ship") is String and note.get("name") is String:
     # Public ship IDs are not local contacts. Only mark the known destination.
     fallback.lot_id="npc/"+str(note.ship)
     fallback.carrier_name=str(note.name).replace("\n"," ").replace("\r"," ").strip_edges().left(32)
  return fallback
 var nearest:=INF
 for key:String in w.jobs:
  var job:Dictionary=w.jobs[key]
  var dest:int=job.get("dest",-1)
  var source:int=job.get("source",-1)
  var inbound:=source!=site
  if inbound and (dest!=site or job.get("owner")!=-1 or job.get("phase")!="open" \
    or not Forwarding.remote(w) or not w.ports.has(str(source)) or source<0 or source>=a.CATALOG.size() \
    or a.CATALOG[source].sector!=a.sector):continue
  if str(dest)!=key or dest==source or not w.ports.has(key) or not job.has_all(["owner","phase","born","good","units","fee","goods_value"]):
   if fallback.is_empty():fallback={"code":"stale"}
   continue
  if job.owner>=0:
   var carrier:=Traffic.carrier(w,job)
   if carrier.is_empty() or job.owner>=a.CATALOG.size():
    if fallback.is_empty():fallback={"code":"stale"}
    continue
   # Prefer the ship physically at this quay, then the closest route.
   var distance:float=0. if carrier.code in ["loading","pickup_queue"] else w.distance_between(site,dest)
   if distance<nearest:
    nearest=distance
    fallback=carrier
   continue
  if job.has("manifest") or job.has("lines"):continue
  if job.owner!=-1 or job.phase!="open" or job.units<=0:
   if fallback.is_empty():fallback={"code":"stale"}
   continue
  if not stock_ready(w,job):
   if not inbound and fallback.is_empty():fallback={"code":"gathering","dest":dest}
   continue
  lots.append(pc.freight.local(job))
 if fallback.is_empty() and lots.is_empty():return Traffic.demand(w,site)
 return fallback

static func _read(pc,site:int)->Dictionary:
 var h=pc.ship
 var f=h.flight
 var a=f.avionics
 var w=a.world
 var feed=pc.captain_freight
 if site<0 or pc.visiting() or not w.ports.has(str(site)):return {"code":"away"}
 if h.crew.bridge.guest or h.crew.seat or f.remote_helm or h.profile=="" or h.store.owner!=h.profile or not h.store.writable:return {"code":"restricted"}
 if feed.writing or h.instruments.radio.pending!="" or waiting(pc):return {"code":"pending"}
 if not pc.freight.manifest().is_empty():return {"code":"held"}
 if _hold_busy(w,feed):return {"code":"hold"}
 var lots:=[]
 var fallback:=_offers(pc,site,lots)
 if lots.is_empty():return {"code":"empty"} if fallback.is_empty() else fallback
 var choices:=[]
 var blocked:Dictionary={}
 var smallest_need:=INF
 for lot:Dictionary in lots:
  var collect:=collection(lot,site)
  if lot.stage!=0 or (lot.dest==site and not collect) or lot.dest<0 or lot.dest>=a.CATALOG.size() or lot.units<=0 or lot.id=="":
   if blocked.is_empty():blocked={"code":"stale"}
   continue
  if a.CATALOG[lot.dest].sector!=a.sector and not pc.freight.gate_quoted(lot,site):
   if blocked.is_empty():blocked={"code":"net_route","dest":lot.dest}
   continue
  var bill:Dictionary=pc.freight.estimate(lot)
  if bill.is_empty() or bill.get("fee")!=lot.fee:
   if blocked.is_empty():blocked={"code":"stale"}
   continue
  # Never advertise a speculative return load or a pickup which needs
  # a payment at the far dock before this captain has earned anything.
  if collect and (not bill.get("pickup",false) or not bill.funded or bill.net<=0):continue
  var next_stop:int=lot.source if collect else lot.dest
  if not bill.funded or bill.net<=0 or lot.fee<=0:
   if blocked.get("code")!="fuel":blocked={"code":"unfunded" if not bill.funded else "margin","dest":lot.dest}
   continue
  # Estimate already carries the reserve through every dry stop. Adding
  # return_fuel here would count some legs twice.
  var need:int=bill.need
  if bill.beyond:
   if blocked.is_empty():blocked={"code":"range","dest":next_stop}
   continue
  if bill.dry or a.fuel<need:
   if need<smallest_need:
    smallest_need=need
    blocked={"code":"fuel","dest":next_stop}
   continue
  if collect and bill.upfront>0:continue
  choices.append(lot)
 if choices.is_empty():
  if not blocked.is_empty():return blocked
  return {"code":"empty"} if fallback.is_empty() else fallback
 if not a.enabled[0] or not a.enabled[4] or a.deployed or a.airlock_busy or a.charge>0 or a.transit>0 or w.devices.launch_blocker()!="":
  return {"code":"drive"}
 var fitted:bool=w.devices.online()
 if not fitted and w.devices.blocked(h)!="":return {"code":"module"}
 # A nearer offer must not displace a still valid choice mid-sentence.
 var shown:=Reading.selected(w)
 if not shown.is_empty():
  for lot:Dictionary in choices:
   if lot.id==shown.id:
    choices=[lot]
    break
 var best:Dictionary=pc.freight.recommend(choices,true)
 if best.is_empty():return {"code":"stale"}
 return {"code":"ready" if fitted else "module","dest":best.source if collection(best,site) else best.dest,"lot":best}

static func _reason(pc,state:Dictionary)->String:
 var a=pc.ship.flight.avionics
 var destination:=place(pc,state.dest) if state.dest>=0 else ""
 if state.ship>=0:
  var route:=t(pc,"%s · to %s")%[a.CATALOG[state.ship].name,destination]
  if state.track=="":return route
  return route+". "+t(pc,"Track it on the map." if state.track=="track" else "See the destination on the map.")
 match state.code:
  "ready":return state.route
  "fuel":return t(pc,"Refuel before flying to %s.")%destination
  "module":
   if state.lot.is_empty():return t(pc,"No compression module. Check your gear or other ship.")
 if state.get("network",false) and destination=="":return state.get("carrier_name",state.title)
 var phrase:=t(pc,REASONS[state.code])
 var line:String=phrase%destination if "%s" in phrase else phrase
 if state.get("carrier_name","")!="":line=state.carrier_name+" · "+line
 return line

static func _shift(pc)->Dictionary:
 if not pc.get("wallet") or not pc.wallet.port_shift_available():return {}
 return pc.wallet.port_shift_offer()

# The name shown on the board can be an inspection, an emergency
# watch or a crane repair. Never promise a shift from a stale row.
static func shift_hint(pc)->String:
 var offer:=_shift(pc)
 if offer.is_empty():return ""
 return t(pc,"Jobs · %s")%offer.get("name",label(pc,"shift"))

static func describe(pc)->Dictionary:
 var site:int=pc.freight_port()
 var state:=_read(pc,site)
 state.scope=_scope(pc)
 state.merge({"ship":-1,"dest":-1,"site":site,"lot":{},"track":"","shift":false,"shift_offer":{},"alert":""})
 var h=pc.ship
 var a=h.flight.avionics
 if state.ship>=0:
  var contacts:Array=a.chart_contacts(a.sector)
  if state.ship in contacts:state.track="track"
  elif state.dest in contacts:state.track="mark"
 elif state.get("network",false) and state.dest>=0 and state.dest in a.chart_contacts(a.sector):
  state.track="mark"
 state.route=""
 if not state.lot.is_empty():
  if collection(state.lot,site):state.route=pickup_label(pc,state.lot)
  else:state.route=t(pc,"%s · to %s")%[h.training.trip.payday.cargo_label(state.lot),place(pc,state.dest)]
 state.title=t(pc,TITLES[state.code])
 state.reason=_reason(pc,state)
 var op:="review"
 if state.code=="held":op="journal"
 elif state.code=="ready":op="freight"
 elif state.code not in ["away","restricted"]:
  if not a.world.devices.online() and state.code not in ["module","hold"]:
   state.reason+=" "+t(pc,"Compression is also offline.")
  state.shift_offer=_shift(pc)
  state.shift=not state.shift_offer.is_empty()
  if state.lot.is_empty() and h.training.trip.story.available():
   state.alert="unwatch" if watching(pc) else "watch"
  if not state.lot.is_empty():op="fit"
  elif state.shift:op="shift"
  elif state.alert!="":op=state.alert
 state.op=op
 state.action=_caption(pc,state,op)
 return state

# A displayed offer conveys no right to a later lot or to changed terms.
static func same(a:Dictionary,b:Dictionary)->bool:
 for key in ["scope","op","site","code","lot","lot_id","ship","dest"]:
  if a.get(key)!=b.get(key):return false
 return a.op!="shift" or a.shift_offer==b.shift_offer

# A late arrival may add a better flight. It cannot cancel a different
# job the captain is already considering at this desk.
static func current(pc,shown:Dictionary)->bool:
 if shown.scope!=_scope(pc) or pc.visiting():return false
 if shown.op=="shift":return shown.shift_offer==_shift(pc)
 return same(shown,describe(pc))

static func detail(pc,state:Dictionary)->String:
 var why:String=state.reason
 if state.op=="shift":why+="\n"+state.shift_offer.measure
 elif state.op=="watch":why+="\n"+t(pc,"One alert while docked here. No reservation.")
 return why

static func spoken(pc,state:Dictionary)->String:
 return state.title+" · "+detail(pc,state).replace("\n"," ")

# Paid inspections have their own receipt at the issuing port. A prior
# shift is not a filed delivery and never replaces the first voyage.
static func first_shift(pc)->String:
 if not pc.get("wallet") or pc.freight_port()<0 or pc.visiting():return ""
 var receipt:Dictionary=pc.wallet.port_shift_receipt(pc.freight_port(),true)
 if receipt.is_empty():return ""
 return t(pc,"First shift here · +%d cr")%receipt.pay

static func reward(pc,lot:Dictionary)->String:
 var pay:=Proceeds.quote(pc,lot)
 if pay!=lot.fee:return Proceeds.Sheet.label("After loan payment ≈%s")%Proceeds.Sheet.cash(pay)
 return t(pc,"Delivery reward · %d cr")%pay

static func brief(pc,state:Dictionary)->String:
 var next:String=state.action
 if state.op in ["shift","watch","unwatch"]:next=t(pc,"Jobs · %s")%next
 return state.title+" · "+next

# A single opt-in alert lasts for this visit, even if the captain closes
# the diary or walks away. It is not a booking or a shared world flag.
static func _scope(pc)->Dictionary:
 var h=pc.ship
 var actor:Variant=null
 if pc.use_shared_freight():
  var feed=pc.captain_freight
  actor=feed.host.dispatch_player if feed.account_enabled() and feed.get("host") else feed.get("account_id")
 return {"site":pc.freight_port(),"pilot":h.profile,"session":h.store.pilot.get_instance_id() if h.store.pilot else 0,
  "account":actor}

static func watching(pc)->bool:
 var scope:Dictionary=pc.ship.training.trip.quay_watch.get("scope",{})
 return not scope.is_empty() and scope==_scope(pc)

static func alert(pc,op:String)->String:
 var trip=pc.ship.training.trip
 if op=="unwatch" and watching(pc):
  trip.quay_watch={}
  return t(pc,"Alert cancelled.")
 if op=="watch" and describe(pc).alert=="watch":
  trip.quay_watch={"scope":_scope(pc),"due":0}
  return t(pc,"One alert while docked here. No reservation.")
 return t(pc,"Listing changed")

static func poll(pc)->void:
 var h=pc.ship
 var trip=h.training.trip
 if trip.quay_watch.is_empty():return
 var feed=pc.captain_freight
 if not watching(pc) or not trip.story.available() or (pc.use_shared_freight() and feed.account_enabled() and feed.berth.get("departed")!=null):
  trip.quay_watch={}
  return
 var now:=Time.get_ticks_msec()
 if now<trip.quay_watch.due:return
 trip.quay_watch.due=now+750
 # Leave the current interaction and any earlier notification intact.
 # Re-read on the first quiet tick. Never announce a vanished shipment.
 if h.training._covered():return
 if (h.flight.avionics.reply_time if h.walker.seated else h.message_time)>0:return
 var state:=describe(pc)
 if state.code=="held":
  trip.quay_watch={}
  return
 if state.lot.is_empty():return
 trip.quay_watch={}
 var where:=place(pc,state.dest)
 if collection(state.lot,state.site):
  h.notify(t(pc,"Jobs · %s")%state.route+(" · "+label(pc,"fit") if state.code=="module" else ""))
  return
 h.notify(t(pc,"Jobs · Cargo for %s." if state.code=="ready" else "Jobs · Cargo for %s. Fit module first.")%where)

static func _caption(pc,state:Dictionary,op:String)->String:
 if op=="shift" and state.shift_offer.get("id")==Repair.WORK:
  return Lang.t("Wire the crane","dock-repair")
 return label(pc,op)

static func _row(pc,state:Dictionary,op:String,first:bool)->Dictionary:
 var caption:=_caption(pc,state,op)
 var note:String=state.reason
 if op=="shift":
  # The constraint belongs to the cargo card, never to the paid shift.
  note=state.shift_offer.body
 if op in ["watch","unwatch"]:note+="\n"+t(pc,"One alert while docked here. No reservation.")
 var map:bool=op in ["track","mark"]
 return {"id":"quay-"+op,"name":state.title if first else caption,"measure":caption if first else state.title,
  "body":note,"symbol":"ship" if map else ("radio" if op!="shift" else "cargo"),
  "cta":caption,"office":3,"quay_terms":state.shift_offer if op=="shift" else {},"quay_op":op,"quay_scope":_scope(pc),
  "quay_target":state.ship if op=="track" else state.dest,"quay_lot":state.get("lot_id","")}

static func rows(pc,state:Dictionary={})->Array:
 var has_card:bool=not state.is_empty() and pc.use_shared_freight()
 if state.is_empty():state=describe(pc)
 var result:=[]
 # Carrying freight still makes the journal the primary action. The
 # captain can also work ashore without giving up the consignment.
 if state.code in ["ready","held"] or (state.code=="away" and pc.visiting()):
  state=state.duplicate()
  state.shift_offer=_shift(pc)
 if not state.shift_offer.is_empty():
  var row:=_row(pc,state,"shift",true)
  row.name=state.shift_offer.get("name",row.cta)
  row.measure=state.shift_offer.measure
  row.symbol="tune"
  result.append(row)
 if state.alert!="":result.append(_row(pc,state,state.alert,not has_card))
 if state.track!="":result.append(_row(pc,state,state.track,not has_card and result.is_empty()))
 return result

# The board may waive the ship requirement only for this live workshop ticket.
static func visiting_job(pc,row:Dictionary)->bool:
 if row.get("id")!="quay-shift" or row.get("quay_op")!="shift" or not pc.visiting():return false
 if row.has("shipment") or row.has("freight_op") or row.has("operation"):return false
 var terms:Dictionary=row.get("quay_terms",{})
 return terms.get("id")==Repair.WORK and row.get("quay_scope")==_scope(pc) and terms==pc.wallet.port_shift_offer()

static func button(pc,row:Dictionary)->void:
 pc.action.show()
 pc.action.disabled=false
 pc.action.text=row.cta

# Keep the controller on the same ID, or on its replacement. A price or
# attempt change can leave the stable UI ID untouched.
static func restore_offer(pc,previous:Dictionary,old_slot:int)->void:
 if pc.items.is_empty():return
 var slot:int=pc.items.find_custom(func(item):return item.id==previous.id)
 pc.select(slot if slot>=0 else clampi(old_slot,0,pc.items.size()-1))
 var next:Dictionary=pc.items[pc.index]
 if slot<0 or previous.get("shipment")!=next.get("shipment") or previous.get("quay_scope")!=next.get("quay_scope"):
  pc.notice.text=t(pc,"Listing changed")

static func _refresh(pc,row:Dictionary,note:String)->void:
 var slot:int=pc.index
 pc.refresh()
 var same:int=pc.items.find_custom(func(item):return item.get("id")==row.id)
 if not pc.items.is_empty():pc.select(same if same>=0 else mini(slot,pc.items.size()-1))
 pc.notice.text=note

static func activate(pc,row:Dictionary)->bool:
 if row.get("freight_op")=="reserve" or (row.get("id")=="native-freight" and row.get("shipment",{}).get("stage")==0):
  if row.get("quay_scope")!=_scope(pc) or pc.visiting() or not pc.use_shared_freight() or waiting(pc):
   _refresh(pc,row,t(pc,"Listing changed"))
   return true
  return false
 if not row.has("quay_op"):
  # The board ID survives an NPC pickup. Do not try a second reservation
  # on that ID while the old card still says "load".
  if row.get("operation") not in ["load","reserve"] or row.get("shipment",{}).get("stage")!=0:return false
  if row.shipment.shared or not row.has("key"):return false
  var order:Dictionary=pc.ship.flight.avionics.world.jobs.get(row.key,{})
  if order.get("phase")=="open" and order.get("owner")==-1:return false
  _refresh(pc,row,t(pc,"Listing changed"))
  return true
 var op:String=row.quay_op
 var changed:=t(pc,"Listing changed")
 if op=="shift":
  var valid:bool=visiting_job(pc,row) if pc.visiting() else (
   row.quay_scope==_scope(pc) and row.quay_terms==_shift(pc))
  if not valid:_refresh(pc,row,changed)
  elif not pc.wallet.open_port_shift() and pc.visible:pc.notice.text=changed
  return true
 if row.quay_scope!=_scope(pc) or pc.visiting():
  _refresh(pc,row,changed)
  return true
 var state:=describe(pc)
 if op in ["watch","unwatch"] and state.alert==op:
  _refresh(pc,row,alert(pc,op))
 elif op in ["track","mark"] and state.track==op and state.get("lot_id","")==row.quay_lot \
  and row.quay_target==(state.ship if op=="track" else state.dest):
  var a=pc.ship.flight.avionics
  if a.navigate_to(row.quay_target):pc.notice.text=t(pc,"Marked on the map.")
  else:_refresh(pc,row,changed)
 else:_refresh(pc,row,changed)
 return true
