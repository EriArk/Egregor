# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One production pass, at most one public lot per berth. No money or stock
## moves here. The board remains the only reservation for both kinds of pilot.
const REASONS:=["storage","supply","budget","busy","fuel","margin"]

# The same tank, pump and purse test is used during dispatch. Nominal cost
# includes fuel already aboard, but only the top-up needs cash at departure.
static func flight(w,s:Dictionary,source:int,dest:int,available:int,price:int) -> Dictionary:
 var burn:int=w.leg_fuel(s.site,source)+w.leg_fuel(source,dest)
 var topup:=maxi(0,burn-int(s.fuel))
 if burn>w.HAULER_TANK or topup>available or topup*price>s.credits:return {}
 return {"topup":topup,"cost":burn*price,"cash":int(s.credits)-topup*price}

static func net(w,job:Dictionary,cost:int,cash_after_fuel:int) -> int:
 var margin:=int(job.fee)-cost
 # Ordinary dispatch keeps its established ranking. A replacement must
 # also clear the berth charge for the ship that actually takes it.
 if job.has("waiting_since"):
  margin-=w.handling_due(cash_after_fuel+int(job.fee),job.dest,job.units)
 return margin

# Restore just the old open reservation in this read-only projection.
static func free_units(w,source:int,good:int,old:Dictionary) -> int:
 var free:int=w.exportable(source,good)
 var town:Dictionary=w.districts.get(source,{})
 if town.get("need",-1)==good:
  free=mini(free,int(w.ports[str(source)].stock[good])-w.reserved_exports(source,good)-int(town.reserve))
 return free+(int(old.units) if old.get("source",-1)==source else 0)

# Below the working-capital floor a one-credit margin can suffice. If
# unloading would absorb it all, cover the tariff once or decline the bid.
static func minimum_fee(w,trip:Dictionary,dest:int,units:int,rate:int) -> int:
 var fee:=maxi(units*rate,int(trip.cost)+1)
 if fee-trip.cost<=w.handling_due(int(trip.cash)+fee,dest,units):
  fee=int(trip.cost)+1+w.handling_tariff(units)
 return fee

# A ship already on its final leg to the supplier has burned that fuel.
# It can justify keeping the current terms, never pricing a new bid. Don't
# count future earnings, a speculative stop or a ship awaiting rescue.
static func inbound(w,old:Dictionary) -> bool:
 for id:int in w.dispatchable():
  var s:Dictionary=w.ships[str(id)]
  if s.to!=old.source or s.phase not in ["fuel_stop","flight","queue","service"]:continue
  if s.phase!="fuel_stop" and w.jobs[s.job].phase!="aboard":continue
  var landing:={"site":s.to,"fuel":s.fuel,"credits":s.credits}
  var trip:=flight(w,landing,old.source,old.dest,w.pump_stock(s.to),w.ports[str(s.to)].pump_price)
  if not trip.is_empty() and net(w,old,trip.cost,trip.cash)>0:return true
 return false

static func quote(w,dest:int,good:int,wanted:int,old:Dictionary,since:int) -> Dictionary:
 # Only the board can reuse its own open invoice. Workshop holds stay put.
 var budget:int=w.available_credits(dest,true)-w.GALLEY_FEE-w.Exchange.WAGE
 var sector:int=w.R.CONTACTS[dest].sector
 var idle:Array=[]
 for id:int in w.dispatchable():
  if w.R.CONTACTS[id].sector!=sector:continue
  var s:Dictionary=w.ships[str(id)]
  if s.phase=="idle" and s.job=="" and s.until<=w.now:idle.append(s)
 # Don't withdraw a valid offer just because the fleet is on other runs.
 if not old.is_empty() and old.fee>0 and old.units<=wanted and w.purchase_total(old)<=budget and free_units(w,old.source,good,old)>=old.units:
  if idle.is_empty():return old
  for s:Dictionary in idle:
   var trip:=flight(w,s,old.source,dest,w.pump_stock(s.site),w.ports[str(s.site)].pump_price)
   if not trip.is_empty() and net(w,old,trip.cost,trip.cash)>0:return old
  if inbound(w,old):return old
 var best:={}
 var reason:="supply"
 var over_budget:=false
 for source:int in w.PORTS:
  if source==dest or w.R.CONTACTS[source].sector!=sector:continue
  var free:=free_units(w,source,good,old)
  if free<=0:continue
  var distance:float=w.distance_between(source,dest)
  var rate:int=w.freight_quote(1,distance)
  var price:int=w.goods_unit_price(good,free)
  if reason=="supply":reason="budget"
  if budget<price+rate:continue
  if idle.is_empty():return {"reason":"busy"}
  if reason=="budget":reason="fuel"
  for s:Dictionary in idle:
   var trip:=flight(w,s,source,dest,w.pump_stock(s.site),w.ports[str(s.site)].pump_price)
   if trip.is_empty():continue
   reason="margin"
   for units in range(mini(wanted,free),0,-1):
    # Start from today's tariff, never yesterday's uplift. Even a single
    # urgent crate cannot earn more than a full lot on this route.
    var fee:=minimum_fee(w,trip,dest,units,rate)
    if fee>w.LOT*rate:continue
    if fee+units*price>budget:
     over_budget=true;continue
    var offer:={"source":source,"dest":dest,"good":good,"phase":"open","owner":-1,
     "born":w.now,"waiting_since":since,"units":units,"fee":fee,"goods_value":units*price}
    if w.PORTS[source][0]!=good:offer.surplus=true
    w.supplier_premium(offer)
    if best.is_empty() or units>best.units or (units==best.units and w.purchase_total(offer)<w.purchase_total(best)):
     best=offer
    break
 return best if not best.is_empty() else {"reason":"budget" if over_budget else reason}
