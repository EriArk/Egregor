# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## This is a local pilot log, not a new player claim. The public atlas is
## immutable. Finishing commissioning cannot pay for an undelivered load.
const Course=preload("course.gd")
const Net=Course.Net
const Words=preload("../game_language.gd")
const PREFIX:="frontier/water/"
const LOCATIONS:={"port":"Ore terminal","garden":"Water garden","dam":"Old intake","drive":"Ring drive","mine":"Sunken lift"}
const READINGS:={"garden":"Compare the old water levels","dam":"Trace the current","mine":"Read the depth gauge","drive":"Inspect the drive"}
const FEE:=10
const STOCK:=["ice","relay"]
const ORE:="titanium"
var records:Dictionary[int,Course]={}
var routes:Dictionary[int,Net]={}
var follow:=-1
var pointed:=-1

static func t(text:String)->String:return Words.t(text,"frontier-water")
static func key(region:int)->String:return PREFIX+str(region)

func payload()->Array:
 var out:=[]
 for region:int in records:out.append(records[region].row(region))
 return out

func restore(book,rows:Variant)->bool:
 if not rows is Array or rows.size()>Net.Chart.SETTLED:return false
 var fresh:Dictionary[int,Course]={}
 var found:Dictionary[int,Net]={}
 for row:Variant in rows:
  if not row is Array or row.size()!=4 or not book.number(row[0]) or row[0]<4 or row[0]>=book.LIMIT/6:return false
  var region:=int(row[0])
  if fresh.has(region):return false
  var net:=Net.new(book.catalogue(),region)
  var run:=Course.new()
  if not net.ready() or not run.parse(row):return false
  fresh[region]=run;found[region]=net
 records=fresh;routes=found;follow=-1;pointed=-1
 return true

func for_site(book,id:int,plan:Net.Plan=null)->Net:
 if id<24 or id>=book.LIMIT:return null
 var region:=floori(id/6.)
 if not routes.has(region):
  var net:=Net.new(book.catalogue(),region,plan)
  if not net.ready():return null
  routes[region]=net
 var found:Net=routes[region]
 return null if found.role(id)=="" else found

func run_for(region:int)->Course:
 if records.has(region):return records[region]
 return Course.new()

static func clock(ship)->int:return ship.flight.avionics.world.now

func goal(region:int,now:int)->int:
 if not records.has(region) or not routes.has(region):return -1
 return routes[region].sites[records[region].needs(now)]

func mark(ship,region:int,destination:=-1)->bool:
 var book=ship.store.frontier
 if self!=book.water or not book.available(ship) or not records.has(region):return false
 var id:=goal(region,clock(ship)) if destination<0 else destination
 if id<0 or not routes.has(region) or routes[region].role(id)=="":return false
 follow=region;pointed=id;book.focus=id
 book.freight.follow=false;book.yards.follow=-1;book.passengers.follow=-1
 return true

func bearing(region:int)->int:
 if follow!=region or pointed<0 or not routes.has(region):return -1
 return pointed%6 if routes[region].role(pointed)!="" else -1

func active_keys(keys:Dictionary)->void:
 for region:int in records:
  if not records[region].complete():keys[key(region)]=true

static func line(run:Course,now:int)->String:
 if run.complete():
  return t("Ore service restored") if run.carries(now) else t("Water is draining from the mine")
 if run.stamped:return t("Deliver ice and a relay to the mine")
 if run.understood():return t("Align the ring drive")
 return t(READINGS[run.needs(now)])

func direction(ship,region:int)->String:
 var id:=goal(region,clock(ship))
 if id<0:return ship.store.frontier.t("Check the current assignment")
 var book=ship.store.frontier
 var run:=records[region]
 return book.address(id)+"  ·  "+line(run,clock(ship))

func card(ship,region:int,archive:bool)->Dictionary:
 if not records.has(region) or not routes.has(region):return {}
 var run:=records[region]
 if run.complete()!=archive:return {}
 var book=ship.store.frontier
 var now:=clock(ship)
 var net:=routes[region]
 var id:=goal(region,now)
 var steps:=[]
 for name:String in Net.TASKS:
  steps.append([book.address(net.sites[name])+"   "+t(READINGS[name]),run.found(name)])
 steps.append([book.address(net.sites.drive)+"   "+t("Align the ring drive"),archive])
 var tip:=line(run,now)
 var left:=run.remaining(now)
 if left>0:tip+="   ·   "+t("Pump %s")%duration(left)
 return {"key":key(region),"water":region,"frontier":id,"title":title(net),
  "art":"survey","goal":-1,"tip":tip,"pay":0,"drop":"","locked":"",
  "origin":book.address(net.sites.port),"endpoint":book.address(id),"steps":steps}

static func title(net:Net)->String:
 var name:=t("Copper Gardens") if net.region==96 else t("The reversed current")
 return name+"  ·  EG–%04d"%(1+net.region)

static func duration(seconds:int)->String:return "%02d:%02d"%[floori(seconds/60.),seconds%60]

func pages(ship,out:Array,history:bool,compact:bool)->void:
 for r:int in records:
  if records[r].complete()!=history:continue
  out.append({"key":key(r),"field_card":goal(r,clock(ship))} if compact else card(ship,r,history))

static func needs_stock(ship)->String:
 var book=ship.store.frontier
 if not ship.flight.avionics.world.devices.online():return book.Freight.t("Install the compression module on the lower deck first.")
 for good:String in STOCK:
  if ship.store.drift.stock.get(good,0)<1:return t("Missing %s")%book.t(book.Hold.GOODS[good][0])
 return ""

func present(ship,id:int)->bool:
 var store=ship.store
 var book=store.frontier
 if self!=book.water or ship.profile=="" or ship.profile!=store.owner or ship.paused or not book.available(ship):return false
 var v=ship.frontier
 var trip=ship.flight.expedition
 if not v.active or not v.visiting or v.ship!=ship or v.id!=id or not v.hydro.inside():return false
 if not trip.plan or trip.plan.id!=trip.region or trip.selected<0 or trip.selected>=trip.plan.echoes.size():return false
 if book.site(trip.region,trip.selected)!=id or trip.plan.echoes[trip.selected].key!=v.entry.key:return false
 var net:=for_site(book,id,trip.plan)
 return net!=null and v.hydro.network==net and net.region==trip.region

# All irreversible changes are checked at their actual interaction point.
# The caller can give a location and action, never a price, item or result.
func change(ship,id:int,action:String)->String:
 var store=ship.store
 var book=store.frontier
 var wrong:String=book.t("Check the current assignment")
 if not present(ship,id):return wrong
 var v=ship.frontier
 var net:Net=v.hydro.network
 var region:=net.region
 var deed = preload("../pilot_deeds/deeds.gd").watch(ship,"water",id)
 var old:Course=records.get(region)
 var run:=Course.new()
 if old!=null:run=old.copy()
 var world=ship.flight.avionics.world
 var now:=clock(ship)
 var site:=net.role(id)
 var here:String=v.nearby()
 var stock:Dictionary=store.drift.stock
 var debit:=false
 var ore:=false
 match action:
  "water_note":
   if here!="water_clue":return wrong
   if site=="port":
    if old!=null:return wrong
   elif not run.observe(site):return wrong
  "water_ticket":
   if site!="port" or here!="water_station" or not run.sign_ticket(now):return wrong
   var reason:=needs_stock(ship)
   if reason!="":return reason
  "water_cancel":
   if not run.stamped or here!="water_station" or site not in ["port","mine"]:return wrong
   run.stamped=false
  "water_supply":
   if here!="water_station" or site!="mine" or not run.deliver(now):return wrong
   var reason:=needs_stock(ship)
   if reason!="":return reason
   debit=true
  "water_restore":
   if here!="water_station" or site!="drive" or not v.hydro.solved(net) or not run.align(now):return wrong
  "water_survey","water_crew":
   if here!="water_vista" or site!="mine":return wrong
   if not run.assign(Course.Access.SURVEY if action=="water_survey" else Course.Access.CREW,now):return wrong
  "water_sample":
   if here!="water_vista" or site!="mine" or not run.complete() or not run.carries(now):return wrong
   if run.access!=Course.Access.CREW or run.samples>=Course.LIMIT:return wrong
   if not world.devices.online():return book.Freight.t("Install the compression module on the lower deck first.")
   if stock.get(ORE,0)>=Course.FOREVER:return book.t("Hold full")
   run.samples+=1;ore=true
  _:return wrong
 if stock.size()>4096:return book.t("Hold full")
 var prev:=[store.tracked_job,store.region_state,store.systems,store.suit,store.meadows,store.territories,
  stock.duplicate(),store.drift.deadlines.duplicate()]
 var paid:=0
 if debit:
  paid=world.pay_local(book.TARIFF,FEE)
  if not paid:return t("The terminal has no funds. Cargo stays aboard.")
  for item:String in STOCK:
   stock[item]-=1
   if stock[item]==0:stock.erase(item)
 if ore:stock[ORE]=stock.get(ORE,0)+1
 records[region]=run
 if run.complete() and store.tracked_job==key(region):store.tracked_job=""
 elif not run.complete() and store.tracked_job=="":store.tracked_job=key(region)
 if deed.save():
  if run.complete() and follow==region:
   if book.focus==pointed:book.focus=-1
   follow=-1;pointed=-1
  elif not run.complete() and (follow==region or store.tracked_job==key(region)):mark(ship,region)
  return ""
 if paid:world.undo_local_payment(book.TARIFF,paid)
 if old!=null:records[region]=old
 else:records.erase(region)
 store.tracked_job=prev[0];store.region_state=prev[1];store.systems=prev[2]
 store.suit=prev[3];store.meadows=prev[4];store.territories=prev[5]
 stock.clear();stock.merge(prev[6])
 store.drift.deadlines=prev[7]
 return book.t("Save failed. Nothing changed.")

