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

# The port can only retain part of a profitable trip. Protect the fuel
# used on both legs even when it was already in the tank, and at least
# one credit of earned pay. Never increase an existing purchase invoice.
static func limit_for(job:Dictionary,cost:int) -> int:
 return maxi(0,int(job.fee)-cost-1)

static func handling(w,job:Dictionary,cost:int,cash_after_fuel:int) -> int:
 return w.handling_due(cash_after_fuel+int(job.fee),job.dest,job.units,limit_for(job,cost))

static func net(w,job:Dictionary,cost:int,cash_after_fuel:int) -> int:
 return int(job.fee)-cost-handling(w,job,cost,cash_after_fuel)

# A district with inputs on hand cannot start another batch while its
# finished goods fill the shelf. Inbound stock already owns its space.
static func backed_up(w,site:int) -> bool:
 var info:Dictionary=w.districts.get(site,{})
 if info.is_empty() or w.stock_room(site,info.output)>=info.units:return false
 var free:int=w.ports[str(site)].stock[info.need]-w.reserved_exports(site,info.need)
 return free>=w.League.shift_cost(info)

static func ordinary(job:Dictionary) -> bool:
 return not job.has("lines") and not job.has("manifest") and not job.has("facility")

# Only defer a new empty out-and-back for ordinary district supplies.
static func can_wait(w,job:Dictionary) -> bool:
 return ordinary(job) and job.good==w.districts.get(job.dest,{}).get("need",-1) \
  and w.now-int(job.get("waiting_since",job.born))<w.Service.SHIFT and backed_up(w,job.dest)

# One pickup must free a full run at the producer. This particular load
# must also cover the missing input of an idle, otherwise ready workshop.
static func restarts(w,job:Dictionary) -> bool:
 var info:Dictionary=w.districts.get(job.source,{})
 if not ordinary(job) or info.get("output",-1)!=job.good or not backed_up(w,job.source):return false
 var room:int=w.stock_room(job.source,job.good)
 # This open lot is already counted by reserved_exports.
 var other:int=w.reserved_exports(job.source,job.good)-job.units
 if room+job.units<info.units or room+other>=info.units:return false
 var recipe:Dictionary=w.port_service(job.dest)
 if recipe.is_empty() or not recipe.inputs.has(job.good):return false
 var buyer:Dictionary=w.ports[str(job.dest)]
 var space:int=w.stock_room(job.dest,job.good)
 if buyer.batch_due>0 or w.Yard.cast_waiting(buyer) or space<0:return false
 # stock_room already counts this order. Another booked delivery may suffice.
 var incoming:int=w.MAX_STOCK-space-buyer.stock[job.good]-job.units
 var capacity:int=buyer.stock[recipe.good]+w.stock_room(job.dest,recipe.good)
 if w.Yard.output_slots(buyer,capacity,recipe)==0:return false
 for good:int in recipe.inputs:
  var missing:int=recipe.inputs[good]+w.reserved_exports(job.dest,good)-buyer.stock[good]
  if good==job.good:
   if missing<=incoming or missing>job.units:return false
  elif missing>0:return false
 return w.available_credits(job.dest,true)>=w.purchase_total(job)

# Use the same uncommitted stock as Yard.ready. An open bid cannot
# supply a batch, and a complete batch need not fill the whole buffer.
static func _has_batch_input(w,site:int,good:int) -> bool:
 var free:int=w.ports[str(site)].stock[good]-w.reserved_exports(site,good)
 return free>=w.port_service(site).inputs[good]

# A different ingredient may take the single import slot. Keep only the
# clock of the missing input, never the quote, supplier, goods or money.
static func defer_margin(w,site:int,next_good:int) -> void:
 var p:Dictionary=w.ports[str(site)]
 var wait:Dictionary=p.get("freight_wait",{})
 if wait.get("reason")!="margin":return
 var missing:=int(wait.good)
 var recipe:Dictionary=w.port_service(site)
 if recipe.is_empty() or missing==next_good or not recipe.inputs.has(next_good) or not recipe.inputs.has(missing):return
 if _has_batch_input(w,site,missing) or p.batch_due!=0 or w.Yard.cast_waiting(p):return
 for good:int in recipe.inputs:
  if good!=missing and not _has_batch_input(w,site,good):return
 p.deferred_margin={"good":missing,"since":int(wait.since)}

static func expire_margin(w,site:int,current:Dictionary) -> void:
 var p:Dictionary=w.ports[str(site)]
 var good:int=p.deferred_margin.good
 if _has_batch_input(w,site,good) or p.batch_due!=0 or w.Yard.cast_waiting(p) or \
   (current.get("good")==good and current.phase!="open") or w.supply_gap(site,good,true)==0:
  p.erase("deferred_margin")

# Restore just the old open reservation in this read-only projection.
static func free_units(w,source:int,good:int,old:Dictionary) -> int:
 var free:int=w.exportable(source,good)
 var town:Dictionary=w.districts.get(source,{})
 if town.get("need",-1)==good:
  free=mini(free,int(w.ports[str(source)].stock[good])-w.reserved_exports(source,good)-int(town.reserve))
 return free+(int(old.units) if old.get("source",-1)==source else 0)

# Reprice only an unclaimed lot. Do not make the buyer pay the port
# twice by adding the port's own variable handling share to the quote.
static func minimum_fee(trip:Dictionary,units:int,rate:int) -> int:
 return maxi(units*rate,int(trip.cost)+1)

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

static func ready_ships(w,sector:int) -> Array:
 var idle:Array=[]
 for id:int in w.dispatchable():
  if w.R.CONTACTS[id].sector!=sector:continue
  var s:Dictionary=w.ships[str(id)]
  if s.phase=="idle" and s.job=="" and s.until<=w.now:idle.append(s)
 return idle

static func profitable(w,job:Dictionary,idle:Array) -> bool:
 for s:Dictionary in idle:
  var trip:=flight(w,s,job.source,job.dest,w.pump_stock(s.site),w.ports[str(s.site)].pump_price)
  if not trip.is_empty() and net(w,job,trip.cost,trip.cash)>0:return true
 return false

# Before publication only. Keep a usable short run. A full lot at the
# ordinary rate can instead free a blocked supplier's next production turn.
static func first_lot(w,small:Dictionary,wanted:int) -> Dictionary:
 if wanted!=w.LOT or small.units>=wanted or small.has("surplus") or small.good in [w.Food.FOOD,w.Board.FUEL]:return small
 var district:Dictionary=w.districts.get(small.dest,{})
 if district.get("need")!=small.good or w.Reading.browsing(w,small):return small
 var sector:int=w.R.CONTACTS[small.dest].sector
 for other:Dictionary in w.jobs.values():
  if other.phase=="open" and other.good in [w.Food.FOOD,w.Board.FUEL] and w.R.CONTACTS[other.dest].sector==sector:return small
 var idle:=ready_ships(w,sector)
 if idle.is_empty() or profitable(w,small,idle) or inbound(w,small):return small
 # No old stock to release. At age zero a full lot cannot exceed LOT * rate.
 var full:=quote(w,small.dest,small.good,wanted,{},w.now)
 if full.get("units")!=wanted or full.has("surplus"):return small
 var producer:Dictionary=w.districts.get(full.source,{})
 var room:int=w.stock_room(full.source,full.good)
 if producer.get("output")!=full.good or room>=producer.units or room+full.units<producer.units:return small
 full.erase("waiting_since")
 if w.purchase_total(full)>w.new_work_budget(full.dest,true):return small
 # Keep a funded offer available both at pickup and at the buyer.
 if w.captain_quote(small,small.source).funded and not w.captain_quote(full,full.source).funded:return small
 if w.captain_quote(small,small.dest).funded and not w.captain_quote(full,full.dest).funded:return small
 return full

# Releasing a small supply elsewhere must not turn a viable meal into
# a surcharged fragment that cannot complete even one workshop batch.
static func prefer_food(w,old:Dictionary,bid:Dictionary,idle:Array) -> bool:
 if bid.is_empty() or not ordinary(old) or bid.units>=old.units or bid.good==w.Food.FOOD:return false
 if bid.fee<=w.freight_quote(bid.units,w.distance_between(bid.source,bid.dest)):return false
 var inputs:Dictionary=w.port_service(bid.dest).get("inputs",{})
 if not inputs.has(w.Food.FOOD) or not inputs.has(bid.good):return false
 # Count stock and other booked deliveries, replacing just this open lot.
 var kept:int=w.MAX_STOCK-w.stock_room(bid.dest,bid.good)-old.units-w.reserved_exports(bid.dest,bid.good)
 if kept+bid.units>=inputs[bid.good]:return false
 var food:int=w.MAX_STOCK-w.stock_room(bid.dest,w.Food.FOOD)-w.reserved_exports(bid.dest,w.Food.FOOD)
 if food>inputs[w.Food.FOOD]:return false
 var wanted:=mini(w.LOT,w.supply_gap(bid.dest,w.Food.FOOD))
 if wanted<inputs[w.Food.FOOD]:return false
 var meal:Dictionary=w.freight_offer(bid.dest,w.Food.FOOD,wanted)
 return meal.get("units",0)>=inputs[w.Food.FOOD] and profitable(w,meal,idle)

# Above half full a depot still owes no routine refill. A real hauler may
# need more for the empty approach plus the loaded leg. Request a canister
# only if its purchasable fuel makes an outstanding bid possible. No preview
# can evict an existing cargo, spend credits or reserve an extra unit.
static func stranded(w,site:int,space:int) -> bool:
 if space<=0 or site==w.fuel_platform(site) or w.jobs.has(str(site)):return false
 var sector:int=w.R.CONTACTS[site].sector
 var idle:=ready_ships(w,sector).filter(func(s):return s.site==site)
 if idle.is_empty():return false
 var supply:Dictionary=w.freight_offer(site,w.Board.FUEL,space)
 if supply.is_empty():return false
 var cost:int=w.purchase_total(supply)
 var amount:int=supply.units*w.Board.CANISTER
 var available:int=w.pump_stock(site)
 var pump:=ceili(float(cost)/amount)
 for other:int in w.PORTS:
  if w.R.CONTACTS[other].sector!=sector:continue
  var wait:Dictionary=w.ports[str(other)].get("freight_wait",{})
  if wait.get("reason")!="fuel" or wait.good==w.Board.FUEL or w.jobs.has(str(other)):continue
  var wanted:=mini(w.LOT,w.supply_gap(other,wait.good))
  if wanted<=0:continue
  var bid:=quote(w,other,wait.good,wanted,{},wait.since,{"idle":idle,"available":available+amount,"price":pump})
  if not bid.has("source"):continue
  if other==site and cost+w.purchase_total(bid)>w.new_work_budget(site):continue
  var burn:int=w.leg_fuel(site,bid.source)+w.leg_fuel(bid.source,other)
  for ship:Dictionary in idle:
   if burn>available+int(ship.fuel) and not flight(w,ship,bid.source,other,available+amount,pump).is_empty():return true
 return false

static func quote(w,dest:int,good:int,wanted:int,old:Dictionary,since:int,refill:Dictionary={}) -> Dictionary:
 # Only the board can reuse its own open invoice. Workshop holds stay put.
 var budget:int=w.new_work_budget(dest,true)
 var sector:int=w.R.CONTACTS[dest].sector
 var idle:Array=ready_ships(w,sector) if refill.is_empty() else refill.idle
 # Don't withdraw a valid offer just because the fleet is on other runs.
 var valid:bool=not old.is_empty() and old.fee>0 and old.units<=wanted and w.purchase_total(old)<=budget \
  and free_units(w,old.source,good,old)>=old.units
 if valid and (idle.is_empty() or profitable(w,old,idle) or inbound(w,old)):return old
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
   var price_at_pump:int=w.ports[str(s.site)].pump_price if refill.is_empty() else refill.price
   var stock:int=w.pump_stock(s.site) if refill.is_empty() else refill.available
   var trip:=flight(w,s,source,dest,stock,price_at_pump)
   if trip.is_empty():continue
   reason="margin"
   for units in range(mini(wanted,free),0,-1):
    # A full lot caps the first reoffer. After two shifts a solvent
    # buyer may cover an actual empty approach, at most at the normal
    # pump rate. The crew keeps one credit after the two legs.
    var fee:=minimum_fee(trip,units,rate)
    var relief:={}
    if fee>w.LOT*rate:
     if w.now-since<2*w.Service.SHIFT:continue
     var via:int=s.site
     var pump:=price_at_pump
     if pump>w.WorkshopBill.FUEL_PRICE or fee>w.LOT*rate+w.leg_fuel(via,source)*pump:continue
     relief={"via":via,"price":pump}
    if fee+units*price>budget:
     over_budget=true;continue
    var offer:={"source":source,"dest":dest,"good":good,"phase":"open","owner":-1,
     "born":w.now,"waiting_since":since,"units":units,"fee":fee,"goods_value":units*price}
    if not relief.is_empty():offer.relief=relief
    if w.PORTS[source][0]!=good:offer.surplus=true
    w.supplier_premium(offer)
    if best.is_empty() or units>best.units or (units==best.units and w.purchase_total(offer)<w.purchase_total(best)):
     best=offer
    break
 if valid and prefer_food(w,old,best,idle):return {"reason":"margin"}
 return best if not best.is_empty() else {"reason":"budget" if over_budget else reason}
