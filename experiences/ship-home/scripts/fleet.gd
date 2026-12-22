# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The active ship lives in the original save slots. Berths use stable keys,
## not mutable contact indices. Only the hold travels with a hull. Deposit
## timers, freight contracts and the wallet have a single campaign owner.
const HOME:="saucer"
const INDUSTRIAL:="bison"
const MODELS:={
 "saucer":{"title":"Wayfarer","role":"Home cruiser","seats":8,"price":0,"turn":1.0,"thrust":1.0,"yield_ore":1,"lot":1},
 "bison":{"title":"Bison C6","role":"Industrial hauler","seats":4,"price":460,"turn":.74,"thrust":.70,"yield_ore":2,"lot":6}}
const SELLABLE:=["bison"]
const MINERALS:=["copper","titanium","quartz","magnetite","bauxite"]
const Hold=preload("drift_hold.gd")

static func owned(store,id:String) -> bool:
 return id==store.model or store.parked.has(id)

static func build_order(store,site:int) -> Dictionary:
 return {"berth":store.BERTH_KEYS[site],"items":[],"flight":{},"stock":{}}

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
 if w.manifest()!="" or w.Trip.aboard(w.expedition) or not w.orbital.job.is_empty():return "Complete the cargo or orbital assignment first."
 var shared=pc.captain_freight
 if shared.active.get("stage",0)==2 or shared.service_cargo():return "Deliver the dispatch load first."
 if h.flight.avionics.plant.deployed or h.fighter.active or not h.rover.berthed():return "Return the fighter and buggy first."
 if h.walker.resting_in_bed or h.riding or h.editing:return "Finish the current activity."
 return ""

static func change(pc,id:String) -> String:
 var why:=switch_block(pc,id)
 if why!="":return why
 var h=pc.ship
 var s=h.store
 var a=h.flight.avionics
 var previous:String=s.model
 var incoming:Dictionary=s.parked[id]
 var outgoing:=build_order(s,h.flight.berth)
 outgoing.items=h.rows;outgoing.flight=a.snapshot();outgoing.stock=s.drift.stock
 var shared:Array=a.installed.filter(func(key):return key not in a.fittings)
 # Build a candidate manifest without mutating the running ship. The normal
 # save hook samples the outgoing craft, so override only the ship slots.
 var parked:Dictionary=s.parked.duplicate()
 parked.erase(id);parked[previous]=outgoing
 var incoming_state:Dictionary=incoming.flight.duplicate(true)
 if not incoming_state.is_empty():incoming_state.installed=shared
 var swap:={"model":id,"parked":parked,"flight":incoming_state,"stock":incoming.stock}
 if not s.save(incoming.items,swap):return "Save failed · Ship unchanged"
 s.model=id;s.parked=parked;s.drift.stock=incoming.stock
 h.rows=incoming.items;h.undo_rows=[];h.has_undo=false;h.moving_index=-1
 a.load_systems(incoming_state)
 a.installed=a.with_fittings(shared)
 s.systems=a.snapshot()
 h.apply_hull()
 h._draw_furniture()
 h._sync_service_deck()
 return "Now flying "+str(MODELS[id].title)
