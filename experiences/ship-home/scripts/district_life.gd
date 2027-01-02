# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Campaign only. Stock earmarked for freight is never used by the galley.
const PRODUCE={"nursery":"greens","range":"milk","fishery":"fillet"}
const ShoreRoutes=preload("lifeline/routes.gd")
const MENU=[
 ["fillet","Line-caught fish","steak",{"health":30,"energy":15},"Reserve a fresh catch"],
 ["greens","Garden salad","salad",{"mana":20,"energy":25},"Visit a plant nursery"],
 ["milk","Pasture pancakes","pancakes",{"health":20,"energy":25},"Visit a pasture"],
 ["game","Wild steak","steak",{"health":20,"energy":35},"Track a herd · Aim Pulse"]]
# Prepared food has no pantry ingredient, recipe or cooking reward.
# Keep the cookable prefix in plate-atlas order.
const LOAF := ["bread","Atoll sourdough","",{"energy":18}]
const MEALS := MENU + [LOAF]
const CAP=8
const PARTS:=1
const SERVICE_INTERVAL:=180
var towns:={}
var pantry:={}
var meals:={}
var shipments:=0
var last_convoy:=-1

static func meal_name(row:Array)->String:
 return preload("game_language.gd").t(row[1],"bread") if row[0]==LOAF[0] else row[1]

func read_town(site:int)->Dictionary:
 return towns.get(str(site),{"comfort":70,"habitat":90,"herd":12,"basket":-1})

func town(site:int)->Dictionary:
 var key:=str(site)
 if not towns.has(key):towns[key]=read_town(site)
 return towns[key]

func snapshot()->Dictionary:
 return {"towns":towns,"pantry":pantry,"meals":meals,"shipments":shipments,"last":last_convoy}.duplicate(true)

static func bounded(v,lo:int,hi:int)->bool:
 return typeof(v) in [TYPE_INT,TYPE_FLOAT] and v>=lo and v<=hi and int(v)==v

static func valid(d,sites:Dictionary,now:int)->bool:
 if not d is Dictionary or not d.get("towns") is Dictionary or not bounded(d.get("shipments"),0,2147483647) or not bounded(d.get("last"),-1,now):return false
 for key in d.towns:
  if not key is String or str(int(key))!=key or not sites.has(int(key)):return false
  var t=d.towns[key]
  if not t is Dictionary or not bounded(t.get("comfort"),0,100) or not bounded(t.get("habitat"),0,100) or not bounded(t.get("herd"),0,12) or not bounded(t.get("basket"),-1,now):return false
  if t.has("serviced") and (sites[int(key)][1]!=PARTS or not bounded(t.serviced,1,now) or int(t.serviced)%30!=0):return false
  if t.has("parked") and (not t.has("serviced") or not bounded(t.parked,1,now) or t.parked!=t.serviced or int(t.parked)%SERVICE_INTERVAL!=0):return false
 for kind in ["pantry","meals"]:
  var bag=d.get(kind)
  if not bag is Dictionary:return false
  for sku in bag:
   if not bounded(bag[sku],0,CAP):return false
   if kind=="meals" and sku==LOAF[0]:continue
   if sku!="game" and sku not in PRODUCE.values():return false
 return true

func restore(d:Dictionary):
 towns=d.get("towns",{}).duplicate(true);pantry=d.get("pantry",{}).duplicate();meals=d.get("meals",{}).duplicate()
 shipments=int(d.get("shipments",0));last_convoy=int(d.get("last",-1))
 for row in towns.values():
  for key in row:row[key]=int(row[key])
 for bag in [pantry,meals]:
  for key in bag:bag[key]=int(bag[key])

func harvest(site:int,hunt:bool,cost:int):
 var t:=town(site)
 t.habitat=maxi(0,t.habitat-cost)
 if hunt:t.herd=maxi(0,t.herd-1)

static func awaiting_collection(info:Dictionary,stock:Array,capacity:int) -> bool:
 return capacity-stock[info.output]<info.units

func shift(w,site:int,info:Dictionary,stock:Array,held:int):
 if w.now%int(info.period)!=0:return
 var t:=town(site)
 var supplied:bool=stock[info.need]-held>=w.League.shift_cost(info)
 # A maintenance interval is covered by a real parts kit used in a shift.
 # When a full store stops the line, service it once and put it in standby.
 # A pickup must actually free enough space for production to restart.
 # Food and lab supplies have their own consumption, even during downtime.
 # Keep room for promised output, even when it is still being processed.
 var capacity:int=stock[info.output]+w.stock_room(site,info.output)
 var idle:=awaiting_collection(info,stock,capacity)
 var machinery:bool=info.need==PARTS
 if machinery and not idle:t.erase("parked")
 var covered:bool=machinery and (t.has("parked") or w.now-t.get("serviced",-SERVICE_INTERVAL)<SERVICE_INTERVAL)
 var service_due:bool=w.now%SERVICE_INTERVAL==0 and not covered
 var upkeep:bool=idle and service_due
 if idle:supplied=stock[info.need]>held
 var industrial:bool=info.id in ["mine","exchange"]
 var care:=0
 # A staffed, supplied plant can recycle waste. Under stress it runs shorter shifts.
 if not idle and supplied and industrial and t.habitat<60 and stock[2]>w.reserved_exports(site,2)+(w.League.shift_cost(info) if info.need==2 else 0):
  stock[2]-=1;care=8
  if info.need==2:w.supply.draw(site,2,1)
 var prior:int=stock[info.output]
 var inputs:int=stock[info.need]
 if idle:
  if upkeep and supplied:stock[info.need]-=1
 else:w.League.shift(info,stock,w.now,held,capacity)
 var penalty:=int(t.comfort<35)+int(t.habitat<45)+int(info.id=="lodge" and t.herd<5)
 if not idle and penalty>0:stock[info.output]=maxi(prior+1,stock[info.output]-penalty)
 var active:bool=stock[info.output]>prior
 var regular:int=stock[info.output]
 if w.corridor!="" and active and supplied and penalty==0:
  w.transit.district_shift(w,site,info,stock)
 if inputs>stock[info.need]:
  var team:Dictionary=w.supply.workforce(w,site) if stock[info.output]>regular else {}
  w.supply.draw(site,info.need,inputs-stock[info.need],w.now if active else -1,team)
  if active:w.supply.finish(w,site,info.output,stock[info.output]-prior)
 var pressure:=4 if industrial else (2 if info.id in ["lodge","range","fishery"] else 0)
 if active and site==ShoreRoutes.CONTACT[9] and info.id=="fishery":
  pressure-=ShoreRoutes.buffer(w.record.marks,w.now,info.period)
 t.habitat=clampi(t.habitat+care+(1-pressure if active else 4),0,100)
 if machinery and inputs>stock[info.need] and w.now>0:
  t.serviced=w.now
  if upkeep:t.parked=w.now
 # Every short shift still loses output. A missed service affects the
 # residents once when due, not once per attempt to restart the sorter.
 if not idle or upkeep:
  var welfare:=3+int(active) if supplied else (-6 if not machinery or service_due else 0)
  t.comfort=clampi(t.comfort+welfare-int(t.habitat<40)*3,0,100)
 if w.now%1800==0 and t.habitat>=55:t.herd=mini(12,t.herd+1)
 elif t.habitat<20:t.herd=maxi(0,t.herd-1)

# Workshops lend capacity, not inventory. At most one cooperative shipment per
# five simulated minutes across all clans, even after a save/load or rejoin.
func convoy(w,capacity:Array)->int:
 if capacity.size()!=2 or w.now-last_convoy<300:return -1
 var dest:=-1;var best:=0;var good:=0
 for site:int in w.districts:
  var k:int=w.districts[site].need
  if k not in [1,2] or capacity[k-1]<1:continue
  var gap:int=w.supply_gap(site,k)
  if gap<=0:continue
  var rank:int=gap*10+100-town(site).comfort
  if rank>best:best=rank;dest=site;good=k
 if dest>=0:
  var stock:Array=w.ports[str(dest)].stock
  var count:=mini(2,mini(capacity[good-1],w.supply_gap(dest,good)))
  stock[good]+=count;shipments+=count;last_convoy=w.now
 return dest

func basket_reason(w,site:int)->String:
 var sku:String=PRODUCE.get(w.districts.get(site,{}).get("id",""),"")
 if sku=="":return "No fresh produce here"
 if pantry.get(sku,0)>=CAP:return "Pantry full"
 var wait:int=120-(w.now-town(site).basket)
 if town(site).basket>=0 and wait>0:return "Next basket in %d s"%wait
 # Labels and anonymous claims are disjoint here. Apply the pantry floor once.
 var loose:int=w.ports[str(site)].stock[0]-w.reserved_exports(site,0)
 if loose<=w.districts[site].reserve:return "Reserved for residents"
 return ""

func basket(w,site:int)->bool:
 if basket_reason(w,site)!="":return false
 var sku=PRODUCE[w.districts[site].id]
 w.ports[str(site)].stock[0]-=1
 town(site).basket=w.now
 pantry[sku]=pantry.get(sku,0)+1
 return true
