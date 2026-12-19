# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Each boat unloads exactly when its bow reaches its berth. No wall clock,
## offline stockpiling or independent timer on reopening the harbour.
const Hold=preload("res://scripts/drift_hold.gd")
const PORTS:=["Pale Harbour","Lantern Gardens","Sailwrights' Reach"]
const GOODS:=["quartz","weave","relay"]
const COST:=["","ice","magnetite"]
const NAMES:=["Miri","Seli","Taro"]
const PERIOD:=96
const STOP:=19
const SLOTS:=["parcel","garden","loft"]

static func batch(now:int,site:int)->int:
 return floori((now+site*PERIOD/3.)/PERIOD)

static func phase(clock:float,site:int)->float:
 return fposmod(clock+site*PERIOD/3.,PERIOD)

static func valid(data:Variant,now:int)->bool:
 if not data is Dictionary:return false
 for key in data:
  var n:Variant=data[key]
  if not (n is int or n is float) or not is_finite(n) or int(n)!=n:return false
  if key=="to":
   if int(n) not in [1,2] or not data.has("parcel"):return false
  elif key not in SLOTS or n<0 or n>batch(now,SLOTS.find(key)):return false
 return true

static func served(world,site:int)->bool:
 return world.lumi_market.get(SLOTS[site],-1)>=batch(world.now,site)

static func heading(world,site:int)->String:
 var to:=int(world.lumi_market.get("to",0))
 if site==0:
  if to:return "Carry the spool to "+NAMES[to]
  return "Deliver a spool to "+NAMES[1+batch(world.now,0)%2]+"   ·   +1 Quartz"
 if to==site:return "Deliver spool   ·   +1 Quartz"
 return "Trade 1 "+Hold.GOODS[COST[site]][0]+"   →   1 "+Hold.GOODS[GOODS[site]][0]

static func waiting(world,site:int)->bool:
 var to:=int(world.lumi_market.get("to",0))
 return served(world,site) and not (to and (site==0 or to==site))

static func wait_text(world,site:int)->String:
 return "Next delivery in %d s"%ceili(PERIOD-phase(world.now+world.fraction,site))

static func deal(ship,site:int)->String:
 var world=ship.flight.avionics.world
 if not world.devices.online():return world.devices.HINT
 var ledger:Dictionary=world.lumi_market
 var to:=int(ledger.get("to",0))
 var stock:Dictionary=ship.store.drift.stock
 var delivery:=site>0 and to==site
 if site==0 and to:return "Take the spool to "+NAMES[to]+" at "+PORTS[to]
 if not delivery and served(world,site):return wait_text(world,site)
 var prize:String="quartz" if delivery else GOODS[site]
 if site and not delivery and stock.get(COST[site],0)<1:return "Bring 1 "+Hold.GOODS[COST[site]][0]+" from your hold"
 if site and stock.get(prize,0)>=2147483647:return "Cargo stack full"
 var previous:=ledger.duplicate()
 var saved:=stock.duplicate()
 var state:Dictionary=ship.store.region_state
 if delivery:ledger.erase("to")
 else:
  ledger[SLOTS[site]]=batch(world.now,site)
  if site==0:ledger.to=1+int(ledger.parcel)%2
  else:
   var cost:String=COST[site]
   stock[cost]-=1
   if stock[cost]==0:stock.erase(cost)
 if site:stock[prize]=stock.get(prize,0)+1
 if not ship.store.save(ship.rows):
  world.lumi_market=previous;ship.store.drift.stock=saved;ship.store.region_state=state
  return "Could not save  ·  Please try again"
 if not site:return "Spool aboard  ·  Find "+NAMES[ledger.to]+" at "+PORTS[ledger.to]
 return ("Spool delivered" if delivery else "Trade complete")+"   ·   +1 "+Hold.GOODS[prize][0]+" in hold"
