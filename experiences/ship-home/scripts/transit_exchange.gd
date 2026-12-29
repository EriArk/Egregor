# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The local timetable moves people and consignments. Only the council's
## choice of timetable is shared. No per-passenger RPCs or timers.
const Line=preload("public_line.gd")
const Service=preload("passenger_service.gd")
const WAGE:=6
const CHANGE:=12
const FEEDER_HOLD:=2
const COUNT_KEYS:=["shifts","crates","homecomings","batches","extra"]
var workers:Array=[]
var loads:Array=[]
var totals:Dictionary={}

func stats(site:int) -> Dictionary:
 if not totals.has(str(site)):totals[str(site)]={"shifts":0,"crates":0,"homecomings":0,"batches":0,"extra":0}
 return totals[str(site)]

func incoming(site:int,good:int) -> int:
 for lot:Dictionary in loads:
  if lot.dest==site and lot.good==good:return lot.units
 return 0

static func goal(row:Dictionary) -> int:
 return row.home if row.get("until",0)<0 else row.dest

static func next_line(row:Dictionary,plan:String) -> int:
 var path:=Line.path_between(row.site,goal(row),plan)
 return Line.route_at(path,0) if path.size()>1 else -1

static func aboard(row:Dictionary,line:int,run:Dictionary,plan:String) -> bool:
 return row.leg==run.number and row.site==run.origin and next_line(row,plan)==line

func riders(line:int,run:Dictionary,plan:String) -> Array:
 return workers.filter(func(r):return aboard(r,line,run,plan))

static func person_id(row:Dictionary) -> String:
 return "commute-%d-%d"%[row.home,row.dest]

static func job(w,site:int) -> String:
 if w.is_yard(site):return w.port_service(site).title
 if w.districts.has(site):return w.districts[site].title
 return w.port_service(site).title

# Keep the same outfit through transfers and the receiving workplace.
const CAST:=["OldClassy_Male","Casual_Female","Kimono_Female"]
static func member(row:Dictionary) -> Dictionary:
 var person:=Service.member(person_id(row),"Commuter",0)
 person.model=CAST[{19:0,14:1,15:2,0:0,1:1,Line.Channel.HOME:1}[row.dest]]
 person.uniform=Color({19:"527c99",14:"b66853",15:"478576",0:"bf8b54",1:"71905a",Line.Channel.HOME:"397972"}[row.dest])
 return person

static func role(w,site:int) -> String:
 if w.is_yard(site):return "Yard fitter"
 var kind:String=w.districts.get(site,{}).get("id","")
 if kind!="":return {"homes":"Baker","nursery":"Grower","council":"Archivist"}.get(kind,"Dockhand")
 return "Yard fitter" if w.is_yard(site) else "Lab technician"

static func conversation(w,row:Dictionary) -> String:
 var home:String=w.R.CONTACTS[row.home].name
 var place:String=w.R.CONTACTS[row.dest].name
 if row.until<0:
  return ("My shift in "+place+" is over. " if row.paid else "No work this shift. ")+"I'm going home to "+home+"."
 var next:int=Line.other(row.site,next_line(row,w.corridor))
 if next!=row.dest:
  var path:=Line.path_between(next,row.dest,w.corridor)
  return "I have a shift at "+place+". I change to "+Line.NAMES[Line.route_at(path,0)]+" at "+w.R.CONTACTS[next].name+"."
 return "I'm from "+home+". The "+job(w,row.dest).to_lower()+" at "+place+" needs a hand."

func assigned(site:int) -> Dictionary:
 for row:Dictionary in workers:
  if row.dest==site:return row
 return {}

func present(site:int) -> Dictionary:
 var row:=assigned(site)
 return row if row.get("until",0)>0 else {}

# Board only. Mill and relay subtract their own holds from this projection.
static func budget(w,site:int) -> int:
 var contract:Dictionary=w.jobs.get(str(site),{})
 return w.ports[str(site)].credits-(0 if contract.is_empty() else w.purchase_total(contract))

static func relief(w,site:int) -> bool:
 # A charter or an existing Willow team always has priority.
 return w.duty.has(str(site)) or Service.shift_en_route(w,site) or w.fare_offers.values().any(func(hold):return hold.dest==site)

func demand(w,site:int) -> bool:
 if not assigned(site).is_empty() or w.available_credits(site)<WAGE:return false
 var port:Dictionary=w.ports[str(site)]
 if w.districts.has(site) and w.port_service(site).is_empty():
  var d:Dictionary=w.districts[site]
  return (w.stock_room(site,d.output)>=d.units and port.stock[d.need]-w.reserved_exports(site,d.need)>=w.League.shift_cost(d)) or incoming(site,d.need)>0
 return not relief(w,site) and w.Yard.queued_batches(port,w.MAX_STOCK,w.port_service(site))>0

# Reserve no public money just for riding. Pay once, on the first useful
# batch, loading job or receipt. Never touch the captain's or online wallet.
func employ(w,site:int) -> bool:
 var worker:=present(site)
 if worker.is_empty():return false
 if worker.paid:return true
 if w.available_credits(site)<WAGE:return false
 w.ports[str(site)].credits-=WAGE
 w.ports[str(worker.home)].credits+=WAGE
 worker.paid=1
 stats(site).shifts+=1
 var town:Dictionary=w.life.town(worker.home)
 town.comfort=mini(100,int(town.comfort)+4)
 return true

func district_shift(w,site:int,d:Dictionary,stock:Array) -> void:
 if w.stock_room(site,d.output)<=0 or not employ(w,site):return
 stock[d.output]+=1
 stats(site).extra+=1

static func capacity(line:int,plan:String) -> int:
 return Line.PLANS[plan].cargo if line==Line.LINK else FEEDER_HOLD

func arrive(w,line:int,run:Dictionary) -> void:
 if w.get("trade_office"):w.trade_office.arrive(w,line,run)
 for row:Dictionary in workers+loads:
  if not aboard(row,line,run,w.corridor):continue
  row.site=run.dest;row.leg=-1;row.ready=w.now+CHANGE
  if row.site!=goal(row):continue
  var site:int=row.site
  if row.has("good"):
   w.ports[str(site)].stock[row.good]+=row.units
   stats(site).crates+=row.units
   employ(w,site)
   if line==Line.ALDER:w.keel.alder_arrived(w,run,row)
   loads.erase(row)
  elif row.until<0:
   stats(site).homecomings+=1
   workers.erase(row)
  else:
   row.until=w.now+Service.SHIFT
   w.report(site,"%s · a worker from %s arrived for the next shift."%[job(w,site),w.R.CONTACTS[row.home].name])
 if line==Line.LINK and w.corridor!="research":
  var town:Dictionary=w.life.town(Line.ROUTES[Line.LINK][1])
  town.habitat=maxi(0,int(town.habitat)-2)

# Only invited dock and inspection shifts cross the Threshold boundary.
# A commuter goes to the job named on that line and returns on the same line.
static func work_route(home:int,dest:int,plan:String,districts:Dictionary)->bool:
 if home==Line.Channel.HOME or dest==Line.Channel.HOME:
  return home!=dest and home in Line.ROUTES[Line.ALDER] and dest in Line.ROUTES[Line.ALDER]
 return plan in Line.PLANS and districts.has(home) and Line.network(home)!=Line.network(dest)

func board(w,line:int,run:Dictionary) -> void:
 # Workers replace ordinary riders, never the captain, charter or field seats.
 var seats:int=run.riders-int(w.Ticket.held(w.record.memories,line,run))
 for row:Dictionary in workers:
  if not seats:break
  if row.leg!=-1 or row.site!=run.origin or row.until>0 or row.ready>w.now or next_line(row,w.corridor)!=line:continue
  row.leg=run.number;seats-=1
 for dest:int in Line.PORTS:
  if not seats:break
  if not work_route(run.origin,dest,w.corridor,w.districts):continue
  var worker:={"site":run.origin,"home":run.origin,"dest":dest,"leg":run.number,"ready":w.now,"until":0,"paid":0}
  if next_line(worker,w.corridor)!=line or not demand(w,dest):continue
  workers.append(worker);seats-=1

func load_hold(w,line:int,run:Dictionary) -> void:
 var space:=capacity(line,w.corridor)
 # Through freight stays off the public shelves while changing boats.
 for lot:Dictionary in loads:
  if lot.leg!=-1 or lot.site!=run.origin or lot.ready>w.now or next_line(lot,w.corridor)!=line:continue
  if lot.units>space:continue
  lot.leg=run.number;space-=lot.units
 if space<=0:
  if w.get("trade_office"):w.trade_office.depart(w,line,run,0)
  return
 var priority:=[2,0,1] if w.corridor=="research" else [1,0,2]
 for good:int in priority:
  space=load_product(w,line,run,space,good)
  if space==0:break
 if w.get("trade_office"):w.trade_office.depart(w,line,run,space)

func load_product(w,line:int,run:Dictionary,space:int,good:int) -> int:
 var source:int=run.origin
 var depot:Dictionary=w.ports[str(source)]
 var district:Dictionary=w.districts.get(source,{})
 var reserve:int=district.get("reserve",3)
 # Keep input buffers at both ends, even for through traffic.
 var inputs:Dictionary=w.port_service(source).get("inputs",{})
 if inputs.has(good):reserve=maxi(reserve,inputs[good]*w.Yard.BUFFER_BATCHES)
 var free:int=depot.stock[good]-w.reserved_exports(source,good)-reserve
 if free<=0:return space
 var bids:Array=[]
 for dest:int in Line.PORTS:
  if dest==source or incoming(dest,good)>0:continue
  if w.corridor=="" and dest not in Line.ROUTES[Line.ALDER]:continue
  var recipe:Dictionary=w.port_service(dest)
  if not recipe.get("inputs",{w.PORTS[dest][1]:1}).has(good):continue
  var gap:=mini(w.supply_gap(dest,good),w.stock_room(dest,good))
  if gap<=0:continue
  var path:=Line.path_between(source,dest,w.corridor)
  if Line.route_at(path,0)!=line:continue
  var limit:=space
  for i in path.size()-1:limit=mini(limit,capacity(Line.route_at(path,i),w.corridor))
  bids.append({"dest":dest,"gap":gap,"limit":limit})
 bids.sort_custom(func(a,b):return a.gap>b.gap)
 for bid:Dictionary in bids:
  var cost:int=w.goods_unit_price(good,free)
  var affordable:int=w.available_credits(bid.dest)/cost
  var units:=mini(mini(space,free),mini(bid.limit,mini(bid.gap,affordable)))
  if units<=0:continue
  depot.stock[good]-=units;free-=units;space-=units
  w.supply.draw(source,good,units)
  w.ports[str(bid.dest)].credits-=cost*units
  depot.credits+=cost*units
  loads.append({"site":source,"home":source,"dest":bid.dest,"leg":run.number,"ready":w.now,"good":good,"units":units})
  if line==Line.ALDER:w.keel.alder_loaded(w,loads.back(),cost)
  employ(w,source)
  if space==0 or free==0:break
 return space

func tick(w) -> void:
 for row:Dictionary in workers:
  if row.until>0 and w.now>=row.until:row.until=-1;row.ready=w.now
 for line in Line.ROUTES.size():
  if line!=Line.ALDER and w.corridor=="":continue
  if w.now%Line.period(line,w.corridor)==0:arrive(w,line,Line.service(w.now-1,line,w.corridor))
 for line in Line.ROUTES.size():
  if line!=Line.ALDER and w.corridor=="":continue
  var at:int=w.now%Line.period(line,w.corridor)
  # Seat workers as the doors open, before the captain enters the cabin.
  if at==0 or w.now==1:board(w,line,Line.service(w.now,line,w.corridor))
  if at==Line.DWELL:load_hold(w,line,Line.service(w.now,line,w.corridor))

func snapshot() -> Dictionary:
 if workers.is_empty() and loads.is_empty() and totals.is_empty():return {}
 return {"workers":workers,"loads":loads,"totals":totals}

func restore(value:Dictionary) -> void:
 workers=value.get("workers",[]).duplicate(true);loads=value.get("loads",[]).duplicate(true)
 totals=value.get("totals",{}).duplicate(true)
 for row:Dictionary in workers+loads+totals.values():
  for key in row:row[key]=int(row[key])

# JSON restores numbers as floats. Accept only small, integral, routable
# manifests. A booking cannot occupy two boats or be paid on the way out.
static func valid(v:Variant,now:int,plan:String,ports:Dictionary,districts:Dictionary) -> bool:
 if not v is Dictionary:return false
 if v.is_empty():return true
 if (plan!="" and plan not in Line.PLANS) or not v.get("workers") is Array or not v.get("loads") is Array or not v.get("totals") is Dictionary:return false
 if v.workers.size()>Line.PORTS.size() or v.loads.size()>3*Line.PORTS.size() or v.totals.size()>Line.PORTS.size():return false
 for key in v.totals:
  var counts:Variant=v.totals[key]
  if not key is String or str(int(key))!=key or int(key) not in Line.PORTS:return false
  if not counts is Dictionary or not counts.has_all(COUNT_KEYS) or counts.size()!=COUNT_KEYS.size():return false
  for n in counts.values():
   if not Line.whole(n) or n<0 or n>now:return false
 var booked:={}
 var passengers:={}
 var cargo:={}
 for people in [true,false]:
  for row:Variant in (v.workers if people else v.loads):
   if not row is Dictionary or row.size()!=7 or not row.has_all(["home","dest","site","leg","ready"]):return false
   for n in row.values():
    if not Line.whole(n) or n< -1 or n>2147483647:return false
   for site in [row.site,row.dest,row.home]:
    if int(site) not in Line.PORTS:return false
    if plan=="" and int(site) not in Line.ROUTES[Line.ALDER]:return false
   if row.home==row.dest or row.ready>now+CHANGE:return false
   var key:=str(int(row.dest))
   if people:
    if not row.has_all(["until","paid"]) or row.paid>1 or row.paid<0:return false
    if not work_route(int(row.home),int(row.dest),plan,districts):return false
    if row.until==0 and row.paid!=0:return false
    if row.until>0 and (row.until<=now or row.until>now+Service.SHIFT or row.leg!=-1 or row.site!=row.dest):return false
   else:
    if not row.has_all(["good","units"]) or row.good<0 or row.good>2 or row.units<1:return false
    if int(row.dest)==Line.Channel.HOME:
     if not preload("yard_production.gd").INPUTS.has(int(row.good)):return false
    elif districts.has(int(row.dest)):
     if ports[int(row.dest)][1]!=row.good:return false
    elif ports[int(row.dest)][0]==row.good:return false
    key+="/"+str(int(row.good))
   if booked.has(key):return false
   booked[key]=true
   if people and row.until>0:continue
   var end:=goal(row)
   var path:=Line.path_between(row.dest if end==row.home else row.home,end,plan)
   if not int(row.site) in path or row.site==end:return false
   if not people:
    for i in path.size()-1:
     if row.units>capacity(Line.route_at(path,i),plan):return false
   if row.leg<0:continue
   var line:=next_line(row,plan)
   var run:=Line.service(now,line,plan)
   if (not people and run.docked) or row.ready>run.leave or not aboard(row,line,run,plan):return false
   if people:
    passengers[line]=passengers.get(line,0)+1
    if passengers[line]>run.riders:return false
   else:
    cargo[line]=cargo.get(line,0)+row.units
    if cargo[line]>capacity(line,plan):return false
 return true
