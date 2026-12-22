# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Build a proposal in integer units against today's travel requirement.
## At most TANK + 7 cells. Huge stacks add only log2(TANK) distinct packs.
const Sources=preload("splitter_sources.gd")
const Plan=preload("passage_plan.gd")
const WEIGHTS={"hull_scrap":1,"magnetite":6,"bauxite":6,"copper":9,"ice":13}
const UNAVAILABLE:=-1

static func weight(row:Dictionary,n:int)->int:
 # No specimens, fish or parts for the shipyard in an automatic offer.
 # Keep the last usable portion of a recipe for its intended purpose.
 if row.kind=="salvage":return WEIGHTS.get(row.sku,UNAVAILABLE)
 if row.kind=="bloom":return 2 if n>1 else UNAVAILABLE
 if row.kind=="pantry":return 3 if n>1 else UNAVAILABLE
 return UNAVAILABLE

static func suggest(home,entries:Array,needed:float)->Dictionary:
 var a=home.flight.avionics
 var target:=ceili(minf(needed,a.TANK)-a.fuel)
 if target<=0:return {}
 var limit:=target+Sources.MAX_TRANSFER-1
 var dp:={0:{"worth":0,"size":0,"units":{}}}
 for index in entries.size():
  var entry:Dictionary=entries[index]
  var n:=Sources.stock(home,entry)
  var cost:=weight(entry,n)
  if cost<0:continue
  if entry.kind!="salvage":n-=1
  n=mini(n,ceili(float(limit)/entry.rate))
  var pack:=1
  while n>0:
   var units:=mini(pack,n)
   n-=units;pack*=2
   var gain:int=entry.rate*units
   for previous in range(target-1,-1,-1):
    var after:int=previous+gain
    if after>limit or not dp.has(previous):continue
    var original:Dictionary=dp[previous]
    var value:int=original.worth+units*cost
    var size:int=original.size+units
    if dp.has(after) and (dp[after].worth<value or (dp[after].worth==value and dp[after].size<=size)):continue
    var selected:Dictionary=original.units.duplicate()
    selected[index]=selected.get(index,0)+units
    dp[after]={"worth":value,"size":size,"units":selected}
 # Never add another unit after meeting the goal. Near a full tank avoid
 # throwing away even part of a rare input whenever a smaller load fits.
 var best:=0
 for amount in dp:
  if amount<target:
   if best<target and amount>best:best=amount
   continue
  if best<target:best=amount;continue
  var waste:=maxf(0.,a.fuel+amount-a.TANK)
  var prev:=maxf(0.,a.fuel+best-a.TANK)
  if waste<prev or (is_equal_approx(waste,prev) and (dp[amount].worth<dp[best].worth or (dp[amount].worth==dp[best].worth and amount<best))):
   best=amount
 return dp[best].units

static func trim(home,entries:Array,draft:Dictionary)->Dictionary:
 # Drop whole redundant units, largest first. Allows only the last
 # indivisible fraction to overflow. Keep display order deterministic.
 var spare:float=home.flight.avionics.TANK-home.flight.avionics.fuel
 if spare<=0.:return {}
 var total:=0
 var clean:={}
 for idx in draft:
  if idx<0 or idx>=entries.size():continue
  var entry:Dictionary=entries[idx]
  var n:=mini(int(draft[idx]),mini(Sources.stock(home,entry),ceili(spare/entry.rate)))
  if n<=0:continue
  total+=entry.rate*n;clean[idx]=n
 var keys:=clean.keys()
 keys.sort_custom(func(x,y):return entries[x].rate>entries[y].rate)
 for idx in keys:
  var rate:int=entries[idx].rate
  var excess:=mini(clean[idx],floori(maxf(0.,total-spare)/rate))
  total-=excess*rate
  clean[idx]-=excess
  if clean[idx]<=0:clean.erase(idx)
 return clean

static func route(home)->int:
 var f=home.flight
 var a=f.avionics
 var pilot=f.autopilot
 if f.expedition.away():return 0
 if pilot.mark_sector>=0:return pilot.route_fuel(f,pilot.mark_sector,-1)
 var id:int=a.arrival_target if a.route>=0 else a.target
 if a.itinerary.next()==id and id>=0:
  var plan:=Plan.forecast(f,a.itinerary.pending)
  if not plan.is_empty():return plan.legs[0].minimum
 if id>=0 and id<a.CATALOG.size() and id!=Plan.here(f):
  var item:Dictionary=a.CATALOG[id]
  if item.has("site") or item.has("drift") or item.has("stand_off"):return pilot.route_fuel(f,item.sector,id)
 return 0

static func nearest(home)->Dictionary:
 var f=home.flight
 var a=f.avionics
 if f.expedition.away():return {}
 var best:={}
 for id in Plan.R.PORT_CONTACT:
  if not Plan.port(a,id) or not Plan.known(a,id):continue
  var pad:Vector3=f.landing_point(a.CATALOG[id].site)
  if f.landing.busy(f,pad):continue
  if id==Plan.here(f):return {"id":id,"need":0,"seconds":0.}
  var leg:=Plan.leg(f,-1,id)
  if leg.is_empty() or leg.need>a.TANK:continue
  if leg.jumps>0 and not a.enabled[4]:continue
  # A station in this region is reachable on ordinary thrust even without
  # fuel. The cruise quote is an optional time-saving choice.
  if best.is_empty() or leg.jumps<best.jumps or (leg.jumps==best.jumps and leg.seconds<best.seconds):best=leg
 if best.is_empty():return {}
 return {"id":best.to,"need":best.need,"seconds":best.seconds,"local":best.jumps==0}
