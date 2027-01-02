# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The active ship lives in the original save slots. Berths use stable keys,
## not mutable contact indices. Mounted kits and both holds stay aboard. Deposit
## timers, freight contracts and the wallet have a single campaign owner.
const HOME:="saucer"
const INDUSTRIAL:="bison"
const Rates=preload("yard_pricing/rates.gd")
const MODELS:={
 "saucer":{"title":"Wayfarer","role":"Home cruiser","seats":8,"price":Rates.MARKET.saucer,"turn":1.0,"thrust":1.0,"yield_ore":1,"lot":1},
 "bison":{"title":"Bison C6","role":"Industrial hauler","seats":4,"price":Rates.MARKET.bison,"turn":.74,"thrust":.70,"yield_ore":2,"lot":6}}
const SELLABLE:=Rates.SELLABLE
const MINERALS:=["copper","titanium","quartz","magnetite","bauxite"]
const Hold=preload("drift_hold.gd")

static func owned(store,id:String) -> bool:
 return id==store.model or store.parked.has(id)

# Pin the included supplies to the parked ship before its first boarding.
# Older unvisited ships with an empty flight still load their original defaults.
static func factory_flight() -> Dictionary:
 return {"fuel":Rates.Bill.CAPACITY,"missiles":Rates.Bill.MAGAZINE,"hull":Rates.NEW_CONDITION,
  "pips":[2,2,2],"modules":[true,true,true,true,true,true],"installed":[],"fittings":[]}

static func build_order(store,site:int) -> Dictionary:
 return {"berth":store.BERTH_KEYS[site],"items":[],"flight":factory_flight(),"stock":{}}

static func purchase_block(pc,id:String) -> String:
 var h=pc.ship
 if id not in SELLABLE or owned(h.store,id):return "Already in your fleet."
 if not pc.YardParts.eligible(pc):return "Dock your own ship at a shipyard."
 if not h.store.writable:return "Save unavailable."
 return ""

static func switch_block(pc,id:String) -> String:
 var h=pc.ship
 var s=h.store
 var w=h.flight.avionics.world
 if id==s.model:return "Current ship"
 if w.get("workshop") and w.workshop.aboard():return "Unload the company %s before changing ships."%("cold locker" if w.workshop.good(w)==0 else "cargo locker")
 if w.company.aboard():return "Unload the company %s before changing ships."%("cold locker" if w.company.good(w)==0 else "cargo locker")
 if id==w.company.reserved():return "Reserved by company · Manage in My business."
 if not s.parked.has(id):return "Purchase this ship first."
 if not pc.YardParts.eligible(pc):return "Dock your own ship at a shipyard."
 var site:int=s.BERTH_KEYS.find(s.parked[id].berth)
 if site!=h.flight.berth:return "Parked at "+str(h.flight.NAMES[site])
 if pc.wallet.pending() or pc.workshop.busy or pc.captain_freight.writing:return "Wait for the current transaction."
 if not s.writable:return "Save unavailable."
 if h.crew.bridge.waiting or not h.crew.group.is_empty():return "Leave Crew before changing ships."
 if not w.passage.is_empty() or s.shore_berth>=0 or not s.recall.is_empty():return "Finish your passage or recall."
 if w.passengers()>0:return "Disembark your passengers first."
 if w.get("trade_office") and w.trade_office.aboard():return w.trade_office.hint()
 if w.manifest()!="" or w.Trip.aboard(w.expedition) or not w.orbital.job.is_empty():return "Complete the cargo or orbital assignment first."
 var shared=pc.captain_freight
 if shared.active.get("stage",0)==2 or shared.service_cargo():return "Deliver the dispatch load first."
 if h.flight.avionics.plant.deployed or h.fighter.active or not h.rover.berthed():return "Return the fighter and buggy first."
 if h.walker.resting_in_bed or h.riding or h.editing:return "Finish the current activity."
 return ""

# A server-made kit is consumed once per pilot. Its hardware stays on the
# ship where it was installed, just like a part assembled from local ore.
# An inventory refresh only places previously unassigned kits on this hull.
static func account_kit(parked:Dictionary,key:String) -> String:
 for id in parked:
  var flight:Dictionary=parked[id].flight
  if key in flight.get("installed",[]) and key not in flight.get("fittings",[]):return id
 return ""

static func mounted(store,avionics,stock:Array) -> Array:
 var here:=[]
 for kit in stock:
  if kit is String and kit not in here and account_kit(store.parked,kit)=="":here.append(kit)
 return avionics.with_fittings(here)

# The technical order identifies both hulls, berth and origin of the
# actual installation. No inventory call, payment or new part is needed.
static func refit_offer(pc,key:String) -> Dictionary:
 var h=pc.ship
 var s=h.store
 var a=h.flight.avionics
 if key not in pc.YardParts.KITS or not a.world.devices.online():return {}
 var send:bool=key in a.installed
 for id in s.parked:
  var remote:Dictionary=s.parked[id].flight
  if (key in remote.get("installed",[]))==send or switch_block(pc,id)!="":continue
  var made:bool=key in a.fittings if send else key in remote.get("fittings",[])
  return {"move":key,"parked":id,"donor":s.model if send else id,"target":id if send else s.model,"site":pc.freight_port(),"made":made}
 return {}

static func refit(pc,offer:Dictionary) -> String:
 var key:String=offer.get("move","")
 if key.is_empty() or refit_offer(pc,key)!=offer:return "Yard offer changed · Review again"
 var h=pc.ship
 var s=h.store
 var a=h.flight.avionics
 var prior:Dictionary=s.parked
 var saved:Dictionary=s.systems
 var installed:Array=a.installed
 var fittings:Array=a.fittings
 s.parked=prior.duplicate(true)
 var remote:Dictionary=s.parked[offer.parked].flight
 # An unvisited new hull has the same defaults as load_systems({}).
 if remote.is_empty():remote.merge(factory_flight())
 if not remote.has("installed"):remote.installed=[]
 if not remote.has("fittings"):remote.fittings=[]
 a.installed=installed.duplicate()
 a.fittings=fittings.duplicate()
 if offer.donor==s.model:
  a.installed.erase(key)
  remote.installed.append(key)
  if offer.made:
   a.fittings.erase(key)
   remote.fittings.append(key)
 else:
  remote.installed.erase(key)
  a.installed.append(key)
  if offer.made:
   remote.fittings.erase(key)
   a.fittings.append(key)
 s.systems=a.snapshot()
 if not s.save(h.rows):
  s.parked=prior;s.systems=saved
  a.installed=installed;a.fittings=fittings
  return "Save failed · Ship unchanged"
 h._sync_service_deck()
 return preload("game_language.gd").t("Module transferred","devices")

# Rehousing a kit shares berth/ownership checks, never cockpit movement.
static func boarding_block(pc,id:String,from_desk:=false) -> String:
 var why:=switch_block(pc,id)
 if why!="" or not pc.ship is Node3D:return why
 return pc.ship.hull_fit.blocked(pc.ship,from_desk)

static func change(pc,id:String) -> String:
 var why:=boarding_block(pc,id)
 if why!="":return why
 var h=pc.ship
 var s=h.store
 var a=h.flight.avionics
 var previous:String=s.model
 var incoming:Dictionary=s.parked[id]
 var outgoing:=build_order(s,h.flight.berth)
 outgoing.items=h.rows;outgoing.flight=a.snapshot();outgoing.stock=s.drift.stock
 if not s.locker.held.is_empty():outgoing.locker=s.locker.held.duplicate()
 # Build a candidate manifest without mutating the running ship. The normal
 # save hook samples the outgoing craft, so override only the ship slots.
 var parked:Dictionary=s.parked.duplicate()
 parked.erase(id);parked[previous]=outgoing
 var incoming_state:Dictionary=incoming.flight.duplicate(true)
 # Older garages mirrored account kits on every visited ship. The
 # departing ship keeps its mounts. Never remove an independent local kit.
 if incoming_state.get("installed") is Array:
  var fitted:Array=incoming_state.get("fittings",[])
  var active:Array=outgoing.flight.installed
  incoming_state.installed=incoming_state.installed.filter(func(key):
   return key in fitted or key not in active or key in outgoing.flight.fittings)
 var swap:={"model":id,"parked":parked,"flight":incoming_state,"stock":incoming.stock,"locker":incoming.get("locker",{})}
 # A physical Home owns the reversible install and the only disk write.
 # Non-spatial fleet ledgers have no scene, walker or camera to mount.
 if h is Node3D:
  var refusal:String=h.hull_fit.exchange(h,incoming.items,swap)
  if refusal!="":return refusal
 elif not s.save(incoming.items,swap):return "Save failed · Ship unchanged"
 s.model=id;s.parked=parked;s.drift.stock=incoming.stock
 h.rows=incoming.items;h.undo_rows=[];h.has_undo=false;h.moving_index=-1
 a.load_systems(incoming_state)
 s.locker.restore(swap.locker)
 s.systems=a.snapshot()
 h.apply_hull()
 h._draw_furniture()
 h._sync_service_deck()
 if h is Node3D:h.hull_fit.arrive(h)
 return "Now flying "+str(MODELS[id].title)
