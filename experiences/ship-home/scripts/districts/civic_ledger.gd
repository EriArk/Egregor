# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Addressed work at the island forge, in the personal campaign only.
## No server inventory, hold space, ticket or currency is represented by a
## kit. Its two travel stamps can be used once, even after a cancellation.
const Plan=preload("../atlas_region_plan.gd")
const Freight=preload("../frontier_freight.gd")
const Survey=preload("survey.gd")
const Works=preload("works/public_works.gd")
const Lang=preload("../game_language.gd")
const PREFIX:="frontier/workshop/"
const PROJECTS:={
 "conservatory":["Rooftop greenhouse","Heat valve","weave","coolant"],
 "condenser":["Mist collector","Cold coil","coolant","ice"],
 "mill":["Sail mill","Wind governor","weave","spares"],
 "kiln":["Lantern furnace","Kiln lining","titanium","quartz"],
 "observatory":["Survey dome","Tracking lens","relay","quartz"],
 "derrick":["Cargo crane","Hoist drum","spares","titanium"]}
enum {PAUSED,REQUESTED,IN_TRANSIT,DELIVERED,SPONSORED,OPEN,CHARTERED}
const STAGE:=7
const OUTWARD:=8
const HOMEWARD:=16
const STAMPS:=OUTWARD|HOMEWARD
var records:={}
# Cache only values derived from this version of the Atlas. The helm
# refreshes its pin twice a second while travelling.
var _crafts:={}
var _sources:={}
var order:=-1 # Single sealed case. Prepared kits already at a desk are independent.
var office:=-1
var follow:=-1 # Transient compass preference. No region jump on receipt.

static func t(s:String)->String:return Lang.t(s,"frontier-project")
static func key(id:int)->String:return PREFIX+str(id)
static func family(craft:String)->String:return Works.FAMILY[craft]
static func blueprint(craft:String)->Array:return PROJECTS[family(craft)]
static func title(craft:String)->String:return t(blueprint(craft)[0])
static func part(craft:String)->String:return t(blueprint(craft)[1])
static func service(book,entry:Dictionary,craft:String)->Array:
 # Turn local output into fittings. An established island which already
 # exports that part instead works the material into a second product.
 var product:String=book.goods_for(entry)[1]
 var spec:=blueprint(craft)
 return [product,spec[2] if product!=spec[2] else spec[3]]

func phase(id:int)->int:return records.get(id,0)&STAGE
func ready(id:int)->bool:return phase(id) in [DELIVERED,SPONSORED]
func running(id:int)->bool:return phase(id) in [OPEN,CHARTERED]
func aboard()->bool:return order>=0 and phase(order)==IN_TRANSIT
func goal(id:int)->int:
 if phase(id)==PAUSED:return -1
 return office if phase(id)==REQUESTED else id

static func valid_site(book,sites:Dictionary,id:int)->bool:
 if id<24 or id>=book.LIMIT:return false
 var chart=book.catalogue()
 var region:=floori(id/6.)
 return (chart.zones[region]>=0 or sites.get(id,0)==8) and Plan.kind_at(chart,region,id%6)=="island"

static func source(book,id:int)->int:
 var region:=floori(id/6.)
 var cache:Dictionary=book.yards._sources
 if not cache.has(region):
  var port:=Freight.office(book.catalogue(),region)
  cache[region]=book.site(port,0) if port>=0 else -1
 return cache[region]

static func profession(book,id:int)->String:
 var cache:Dictionary=book.yards._crafts
 if not cache.has(id):
  var e:Dictionary=Plan.new(book.catalogue(),floori(id/6.)).echoes[id%6]
  cache[id]=e.get("district",Survey.COLONIES[e.habitat.biome])
 return cache[id]

func restore(book,sites:Dictionary,data:Variant)->bool:
 if not data is Array or data.size()>book.LIMIT:return false
 var found:={}
 var pending:=-1
 var depot:=-1
 for packed in data:
  if not book.number(packed) or packed<0 or packed>=book.LIMIT*32:return false
  var code:=int(packed)
  var id:=code>>5
  var stage:=code&STAGE
  var stamps:=code&STAMPS
  if found.has(id) or not valid_site(book,sites,id):return false
  if stage>CHARTERED or (stage==PAUSED and not stamps):return false
  if stage>=DELIVERED and stamps:return false
  if stamps and book.catalogue().zones[floori(id/6.)]>=0:return false
  if stage in [REQUESTED,IN_TRANSIT]:
   if pending>=0:return false
   pending=id;depot=source(book,id)
   if depot<0:return false
  found[id]=stage|stamps
 records=found;order=pending;office=depot;follow=-1
 return true

func payload()->Array:
 var out:=[]
 for id:int in records:out.append((id<<5)|int(records[id]))
 return out

# A crew's existing free flight has priority. The second trip never draws
# two tickets. There is no fuel grant. The expedition saves the stamp and
# travel state together, or restores both.
func ticket(region:int)->int:
 if order<0 or floori(order/6.)==floori(office/6.) or floori(goal(order)/6.)!=region:return 0
 var stamp:=HOMEWARD if aboard() else OUTWARD
 return 0 if (records[order]&stamp) else stamp

# A launch cannot board the passenger line. A personal ship can still
# approach either stop and the existing escort must not be dismissed.
static func tram(book,origin:int,destination:int)->bool:
 return origin!=destination and not book.towing and floori(origin/6.)==floori(destination/6.)

func direction(ship,id:int)->String:
 var book=ship.store.frontier
 var dest:=goal(id)
 if dest<0:return book.t("Check the current assignment")
 var v=ship.frontier
 if v.active and v.visiting:
  if dest==v.id:
   if phase(id)==REQUESTED:return book.t("Freight exchange") if v.room else book.t("Lift to the exchange")
   return t("Start the machinery") if v.shop and ready(id) else Lang.t("Find the workshop","frontier-workshop")
  if tram(book,v.id,dest) and dest%6 in book.lines(ship.flight.expedition.plan,v.id%6):
   return t("Take the tram to %s")%book.address(dest)
 return t("Open the atlas for %s")%book.address(dest)

func mark(ship,id:int)->bool:
 var book=ship.store.frontier
 if self!=book.yards or not book.available(ship) or goal(id)<0:return false
 follow=id;book.focus=goal(id);book.freight.follow=false;book.passengers.follow=-1;book.water.follow=-1
 return true

func change(ship,action:String,id:int)->String:
 var store=ship.store
 var book=store.frontier
 var v=ship.frontier
 var world=ship.flight.avionics.world
 var err:String=book.t("Check the current assignment")
 if self!=book.yards or not book.available(ship) or not valid_site(book,book.sites,id):return err
 var phase_now:=phase(id)
 var personal:bool=v.active and v.visiting and not ship.paused and v.nearby()=="worker" and v.id==id and v.shop!=null
 var station:bool=v.active and v.visiting and not ship.paused and v.trade_counter(v.nearby()) and v.id==office and order==id
 var next:=PAUSED
 var charge:=0
 var depot:Dictionary=world.ports[str(book.TARIFF)]
 var provider:=office
 match action:
  "kit_order":
   if not personal or phase_now!=PAUSED:return err
   if order>=0:return t("Finish the run to %s first")%book.address(order)
   provider=source(book,id)
   if provider<0:return err
   next=REQUESTED
  "kit_load":
   if not station or phase_now!=REQUESTED:return err
   next=IN_TRANSIT
  "kit_return":
   if not station or phase_now!=IN_TRANSIT:return err
  "kit_decline":
   if order!=id or phase_now!=REQUESTED or not (station or personal or ship.paused):return err
  "kit_deliver":
   if not personal or order!=id or phase_now!=IN_TRANSIT:return err
   next=DELIVERED
  "kit_pay":
   if not personal or phase_now not in [PAUSED,REQUESTED]:return err
   charge=book.cost(id)
   if world.captain_credits<charge:return t("Short on credits for delivery. Pickup is free.")
   if depot.credits>2147483647-charge:return err
   next=SPONSORED
  "kit_start":
   if not personal or not ready(id):return err
   next=OPEN if phase_now==DELIVERED else CHARTERED
  _:return err
 var old:int=records.get(id,0)
 var deed = preload("../pilot_deeds/deeds.gd").watch(ship,"island",id)
 var rollback:=[order,office,store.tracked_job,store.region_state,store.systems]
 var code:=next|((old&STAMPS) if next<DELIVERED else 0)
 if code:records[id]=code
 else:records.erase(id)
 if next==REQUESTED:
  order=id;office=provider
 elif order==id and next!=IN_TRANSIT:
  order=-1;office=-1
 if charge:
  world.captain_credits-=charge
  depot.credits+=charge
 if (running(id) or next==PAUSED) and store.tracked_job==key(id):store.tracked_job=""
 if deed.save():
  if next==PAUSED:
   if follow==id:follow=-1
   if book.focus==id or (rollback[0]==id and book.focus==rollback[1]):book.focus=-1
  elif running(id):
   if follow==id:follow=-1
  else:mark(ship,id)
  return ""
 if old:records[id]=old
 else:records.erase(id)
 order=rollback[0];office=rollback[1];store.tracked_job=rollback[2]
 store.region_state=rollback[3];store.systems=rollback[4]
 if charge:
  world.captain_credits+=charge
  depot.credits-=charge
 return book.t("Save failed. Nothing changed.")

func active_keys(keys:Dictionary)->void:
 for id:int in records:
  if phase(id) in [REQUESTED,IN_TRANSIT,DELIVERED,SPONSORED]:keys[key(id)]=true

func card(book,id:int,history:bool)->Dictionary:
 if phase(id)==PAUSED or running(id)!=history:return {}
 var craft:=profession(book,id)
 var place:String=book.address(id)
 var dest:=goal(id)
 var name:String=book.address(dest)
 var stage:=phase(id)
 var funded:=stage in [SPONSORED,CHARTERED]
 var steps:=[]
 if funded:steps.append([t("Hire a courier"),true])
 else:
  var depot:=office if order==id else source(book,id)
  steps.append([t("Collect %s at %s")%[part(craft),book.address(depot)],stage!=REQUESTED])
  steps.append([t("Deliver to the workshop at %s")%place,stage>=DELIVERED])
 steps.append([t("Start the machinery"),history])
 var tip:String=steps[0][0] if stage==REQUESTED else steps[-1][0]
 if stage==IN_TRANSIT:tip=steps[1][0]
 if history:tip=t("Workshop open for trade")
 return {"key":key(id),"project":id,"frontier":dest,"title":title(craft)+"  ·  "+place,
  "art":"yard","goal":-1,"tip":tip,"pay":0,"steps":steps,
  "drop":"","locked":"","origin":place,"endpoint":name}

func pages(book,out:Array,history:bool,compact:bool)->void:
 for id:int in records:
  if phase(id)==PAUSED or running(id)!=history:continue
  var row:Dictionary={"key":key(id),"field_card":id} if compact else card(book,id,history)
  if order==id:out.push_front(row)
  else:out.append(row)
