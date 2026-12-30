# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Private captain's log for sounding-v1. Never use a remote echo as a port ID.
## One field per site. Bits 0/1 are the two checks, bit 2 means the team
## arrived. 8 closes construction. An attached launch has its own life support.
const L=preload("game_language.gd")
const Atlas=preload("atlas_catalog.gd")
const Plan=preload("atlas_region_plan.gd")
const Ports=preload("anchorages/port.gd")
const Freight=preload("frontier_freight.gd")
const LaunchDesk=preload("fares/launch_desk.gd")
const Settlement=preload("fares/settlement.gd")
const Album=preload("frontier_album.gd")
const Editions=preload("atlas_office/ledger.gd")
const Yards=preload("districts/civic_ledger.gd")
const Passengers=preload("transfers/manifest.gd")
const Moorings=preload("moorings/ledger.gd")
const Water=preload("copper/ledger.gd")
const Suppers=preload("plaza/ledger.gd")
const Shifts=preload("firstshift/orders.gd")
const Ticket=preload("firstshift/ticket.gd")
const Council=preload("ward_council/ledger.gd")
const WardNotice=preload("ward_council/notice.gd")
const Berths=preload("skyharbour/ledger.gd")
const Tides=preload("tidelands/ledger.gd")
const Springs=preload("aquifer/resonance.gd")
const Hold=preload("drift_hold.gd")
const VERSION:="atlas-v2/sounding-v1"
const SLOTS:="ABCDEF"
const LIMIT:=(Atlas.SETTLED+Atlas.WILD)*6
const TARIFF:=0 # Lantern dispatch office
const PERIOD:=240
const TRADE:={
 "fen":["copper","weave"],"reed":["titanium","coolant"],"prism":["ice","quartz"],
 "ember":["coolant","titanium"],"steppe":["ice","copper"],
 "orchard":["quartz","weave"],"autumn":["copper","spares"]}
# Orbital workshops consume ordinary goods. Each exchange replaces one
# unit and shares the existing hold, regional clock and local cooldown.
const WORKSHOPS:={"prism":["quartz","relay"],"cinder":["titanium","spares"],"sounding":["copper","ice"]}
const SAMPLES:={
 "fen":["Test the peat","Check the springs"],"reed":["Sample the reeds","Measure the current"],
 "prism":["Align the lens","Map the reef"],"ember":["Measure the vents","Test the basalt"],
 "steppe":["Measure the wind","Locate groundwater"],"orchard":["Check the roots","Sample the soil"],
 "autumn":["Gather seeds","Check the canopy"]}
static var _proof:Atlas
var freight:=Freight.new()
var album:=Album.new()
var editions:=Editions.new()
var yards:=Yards.new()
var passengers:=Passengers.new()
var settlement:=Settlement.new()
var moorings:=Moorings.new()
var water:=Water.new()
var suppers:=Suppers.new()
var shifts:=Shifts.new()
var council:=Council.new()
var berths:=Berths.new()
var tides:=Tides.new()
var springs:=Springs.new()
var sites:={}
var launches  # Bound only to the matching personal region after a checked load.
# Separate six-bit entries encode one local mechanism, not inventory.
var studies:={}
var prospect:=-1 # station job before the first physical reading
var focus:=-1 # next opening of the helm atlas, no fuel spent
var pin:=-1 # explicit journal bearing retained across jumps
var order:=-1
var towing:=false
var passage:=false # one jump to the crew's assigned region, never fuel

# The directory can read the same operator rule from a public address
# without generating the island meshes or a full regional plan.
func staffed(kind:String,established:bool,id:int)->bool:
 return kind=="station" or (kind=="island" and (established or stage(id)==2))

func serviced(plan:Plan,slot:int)->bool:
 if plan==null or slot<0 or slot>=plan.echoes.size():return false
 var e:=plan.echoes[slot]
 return staffed(e.kind,e.has("district"),site(plan.id,slot))

# Local passenger routes open as soon as two piers have operators.
# An escort launch has no berth on the carrier.
func lines(plan:Plan,source:int)->Array[int]:
 if towing:return []
 return connected(plan,source)

# The captain cannot board while escorting a launch. Everyone else's
# stops, signs and residents still exist.
func connected(plan:Plan,source:int)->Array[int]:
 var stops:Array[int]=[]
 if not serviced(plan,source):return stops
 for i in plan.echoes.size():
  if i!=source and serviced(plan,i):stops.append(i)
 return stops

func crew_pass(region:int)->bool:
 return passage and towing and order>=0 and floori(order/6.)==region

func paid_for(region:int)->bool:
 return crew_pass(region) or yards.ticket(region)!=0 or passengers.ticket(region)!=0

# A stamped itinerary includes the final automatic approach to its exact
# signal. The ticket has already paid for the jump. Neither the tank nor
# any manual manoeuvre elsewhere in that region receives a subsidy.
func approach_paid(id:int)->bool:
 if id<24:return false
 if towing and not passage and order==id:return not launches or launches.approach_paid(id)
 if yards.order>=0 and yards.goal(yards.order)==id:
  var stamp:int=yards.HOMEWARD if yards.aboard() else yards.OUTWARD
  if int(yards.records.get(yards.order,0))&stamp:return true
 if passengers.express() and passengers.goal(passengers.target)==id:
  var seal:int=passengers.TO_HOME if passengers.arrived else passengers.TO_PORT
  return (passengers.used&seal)!=0
 return false

static func t(s:String)->String:return L.t(s,"frontier")
static func key(id:int)->String:return "frontier/"+str(id)
static func address(id:int)->String:return "EG–%04d %s"%[1+floori(id/6.),SLOTS[id%6]]
static func cost(id:int)->int:return 35+5*(id%6)
static func price(id:int)->String:return t("Charter a flight  ·  %d cr")%cost(id)
static func site(region:int,slot:int)->int:return 6*region+slot
static func number(n:Variant)->bool:
 return (n is int or n is float) and is_finite(n) and n==int(n)
static func goods_for(entry:Dictionary)->Array:
 if entry.kind=="station":return WORKSHOPS[Ports.distant_style(entry)]
 return TRADE[entry.habitat.biome]

static func exchange(entry:Dictionary)->String:
 var goods:=goods_for(entry)
 return t(Hold.GOODS[goods[0]][0])+" ×1   →   "+t(Hold.GOODS[goods[1]][0])+" ×1"

static func catalogue()->Atlas:
 if not _proof:_proof=Atlas.new()
 return _proof

static func recognizes(id:int,study:bool)->bool:
 if id<24 or id>=LIMIT:return false
 if not _proof:_proof=Atlas.new()
 var region:=floori(id/6.)
 var type:=Plan.kind_at(_proof,region,id%6)
 if study:return type in ["relic","tear","knot"]
 return type=="island" and _proof.zones[region]<0

func read(data:Variant)->bool:
 launches=null
 freight=Freight.new()
 album=Album.new()
 editions=Editions.new()
 yards=Yards.new()
 passengers=Passengers.new()
 settlement=Settlement.new()
 moorings=Moorings.new()
 water=Water.new()
 suppers=Suppers.new()
 shifts=Shifts.new()
 council=Council.new()
 berths=Berths.new()
 tides=Tides.new()
 springs=Springs.new()
 sites={};studies={};prospect=-1;pin=-1;order=-1;towing=false;passage=false;focus=-1
 if not data is Dictionary:return false
 if data.is_empty():return true
 if data.get("chart")!=VERSION or not data.get("sites") is Array or data.sites.size()>LIMIT:return false
 var found:={}
 for code in data.sites:
  if not number(code) or code<24*16 or code>=LIMIT*16:return false
  var id:=int(code)>>4
  var value:=int(code)&15
  if found.has(id) or value<1 or value>8 or not recognizes(id,false):return false
  found[id]=value
 var visits:={}
 if not data.get("studies",[]) is Array or data.get("studies",[]).size()>LIMIT-found.size():return false
 for code in data.get("studies",[]):
  if not number(code) or code<24*64 or code>=LIMIT*64:return false
  var id:=int(code)>>6
  var value:=int(code)&63
  if value==0 or found.has(id) or visits.has(id) or not recognizes(id,true):return false
  visits[id]=value
 if not number(data.get("prospect",-1)):return false
 var lead:=int(data.get("prospect",-1))
 if lead!=-1 and (not recognizes(lead,false) or lead%6!=1 or found.has(lead) or visits.has(lead)):return false
 if not number(data.get("order",-1)) or not data.get("towing",false) is bool:return false
 var request:=int(data.get("order",-1))
 if request!=-1 and found.get(request)!=3:return false
 if request==-1 and data.get("towing",false):return false
 if not data.get("passage",false) is bool:return false
 if data.get("passage",false) and not data.get("towing",false):return false
 if not number(data.get("pin",-1)):return false
 var marker:=int(data.get("pin",-1))
 var recordings:=Album.new()
 if not recordings.restore(self,data.get("album",[])):return false
 if marker!=-1 and marker!=lead and not found.has(marker) and not visits.has(marker) and not recordings.includes(marker):return false
 if data.has("album_pin"):
  if data.has("pin") or not number(data.album_pin):return false
  marker=int(data.album_pin)
  if not recordings.includes(marker):return false
 var below:=Springs.new()
 if not below.restore(self,data.get("springs","")):return false
 if data.has("spring_pin"):
  if data.has("pin") or data.has("album_pin") or not number(data.spring_pin):return false
  marker=int(data.spring_pin)
  if not below.records.has(marker):return false
 var pools:=Tides.new()
 if not pools.restore(self,data.get("tide_pools",[])):return false
 if data.has("tide_pin"):
  if data.has("pin") or data.has("album_pin") or data.has("spring_pin") or not number(data.tide_pin):return false
  marker=int(data.tide_pin)
  if not pools.records.has(marker):return false
 var meals:=Suppers.new()
 if not meals.restore(self,found,data.get("kitchens",[])):return false
 if data.has("table_pin"):
  for tag in ["pin","album_pin","spring_pin","tide_pin"]:
   if data.has(tag):return false
  if not number(data.table_pin):return false
  marker=int(data.table_pin)
  if not meals.records.has(marker):return false
 var ferry:=Berths.new()
 if not ferry.restore(self,found,data.get("harbours",[])):return false
 if data.has("harbour_pin"):
  for tag in ["pin","album_pin","spring_pin","tide_pin","table_pin"]:
   if data.has(tag):return false
  if not number(data.harbour_pin):return false
  marker=int(data.harbour_pin)
  if not ferry.records.has(marker):return false
 var work:=Yards.new()
 if not work.restore(self,found,data.get("works",[])):return false
 var routes:=Passengers.new()
 if not routes.restore(self,found,data.get("passengers",{})):return false
 var camps:=Settlement.new()
 if not camps.restore(self,found,routes,data.get("settlement",[])):return false
 var piers:=Moorings.new()
 if not piers.restore(self,routes,data.get("moorings",[])):return false
 var works_log:=Water.new()
 if not works_log.restore(self,data.get("waterworks",[])):return false
 var accepted:=Shifts.new()
 var ward:=Council.new()
 if data.has("shifts") or data.has("ward"):
  # Votes can depend on an earlier guest, a working mill or a ferry. Present
  # one coherent candidate book before publishing any of its related ledgers.
  var candidate=get_script().new()
  candidate.sites=found
  candidate.passengers=routes
  candidate.yards=work
  candidate.suppers=meals
  candidate.tides=pools
  candidate.berths=ferry
  if data.has("shifts") and not accepted.restore(candidate,data.shifts):return false
  candidate.shifts=accepted
  candidate.moorings=piers
  if data.has("ward") and not ward.restore(candidate,data.ward):return false
 if data.has("shift_pin"):
  for tag in ["pin","album_pin","spring_pin","tide_pin","table_pin","harbour_pin"]:
   if data.has(tag):return false
  if not number(data.shift_pin) or data.shift_pin<24 or data.shift_pin>=LIMIT:return false
  marker=int(data.shift_pin)
  if not Ticket.includes(accepted,marker):return false
 var press:=Editions.new()
 if data.has("editions"):
  var sources=get_script().new()
  sources.sites=found
  sources.studies=visits
  sources.album=recordings
  sources.springs=below
  sources.tides=pools
  sources.suppers=meals
  sources.passengers=routes
  sources.berths=ferry
  if not press.restore(sources,data.editions):return false
 if not freight.restore(self,found,data.get("freight",{})):return false
 shifts=accepted
 council=ward
 berths=ferry
 suppers=meals
 tides=pools
 water=works_log
 moorings=piers
 yards=work
 album=recordings
 editions=press
 passengers=routes
 settlement=camps
 springs=below
 studies=visits;prospect=lead;pin=marker
 sites=found;order=request;towing=data.get("towing",false);passage=data.get("passage",false)
 return true

func empty()->bool:return sites.is_empty() and studies.is_empty() and prospect<0 and freight.empty() and album.empty() and yards.records.is_empty() and springs.records.is_empty() and passengers.empty() and settlement.records.is_empty() and water.records.is_empty() and tides.records.is_empty() and suppers.records.is_empty() and berths.records.is_empty() and shifts.empty() and council.empty() and editions.empty()

func snapshot()->Dictionary:
 if empty() and not launches:return {}
 var records:=[]
 for id:int in sites:records.append((id<<4)|int(sites[id]))
 var result:={"chart":VERSION,"sites":records}
 if not editions.empty():result.editions=editions.payload()
 if launches:result.launches=launches.payload()
 if not settlement.records.is_empty():result.settlement=settlement.payload()
 if not studies.is_empty():
  var puzzles:=[]
  for id:int in studies:puzzles.append((id<<6)|int(studies[id]))
  result.studies=puzzles
 if not freight.empty():result.freight=freight.payload()
 if not album.empty():result.album=album.payload()
 if not yards.records.is_empty():result.works=yards.payload()
 if not springs.records.is_empty():result.springs=springs.payload()
 if not passengers.empty():result.passengers=passengers.payload()
 if not moorings.records.is_empty():result.moorings=moorings.payload()
 if not water.records.is_empty():result.waterworks=water.payload()
 if not suppers.records.is_empty():result.kitchens=suppers.payload()
 if not shifts.empty():result.shifts=shifts.payload()
 if not council.empty():result.ward=council.payload()
 if not berths.records.is_empty():result.harbours=berths.payload()
 if not tides.records.is_empty():result.tide_pools=tides.payload()
 if prospect>=0:result.prospect=prospect
 if pin>=0:
  # Earlier chart readers reject a pin without a survey or assignment.
  if berths.records.has(pin):result.harbour_pin=pin
  elif pin!=prospect and not sites.has(pin) and album.includes(pin):result.album_pin=pin
  elif pin!=prospect and not sites.has(pin) and springs.records.has(pin):result.spring_pin=pin
  elif pin!=prospect and not sites.has(pin) and tides.records.has(pin):result.tide_pin=pin
  elif pin!=prospect and not sites.has(pin) and suppers.records.has(pin):result.table_pin=pin
  elif pin!=prospect and not sites.has(pin) and Ticket.includes(shifts,pin):result.shift_pin=pin
  else:result.pin=pin
 if order>=0:result.merge({"order":order,"towing":towing,"passage":passage})
 return result

func bearing(region:int,echoes:Array[Dictionary],fallback:=0)->int:
 var terminal_slot:=berths.terminal.bearing(self,region,echoes)
 var ward_slot:=council.bearing(self,region,echoes)
 if terminal_slot>=0:return terminal_slot
 if ward_slot>=0:return ward_slot
 var mill:=water.bearing(region)
 if mill>=0 and mill<echoes.size():return mill
 var cargo:=freight.goal()
 var project:=yards.goal(yards.follow)
 var supply:=yards.goal(yards.order)
 var rider:=passengers.goal(passengers.follow)
 var waiting_at:=passengers.goal(passengers.target)
 for id in [cargo if freight.follow else -1,project,rider,pin,order if towing else -1,supply,cargo,waiting_at]:
  if id<0 or floori(id/6.)!=region:continue
  var slot:int=id%6
  if slot>=echoes.size():continue
  if id==pin and berths.records.has(pin) and echoes[slot].kind=="station":return slot
  if id in [cargo,project,supply,rider,waiting_at] and echoes[slot].kind=="station":return slot
  if echoes[slot].kind=="island" or (studies.has(id) and echoes[slot].kind in ["relic","tear","knot"]):return slot
 return fallback

# Slot B is an island in every wild sounding-v1 region. The station
# proposes the nearest unclaimed project; simply viewing it has no effect.
func discover(trip)->int:
 if prospect>=0:return prospect
 var chart:Atlas=trip.chart
 var pick:=-1
 var best:=INF
 var origin:Vector3=chart.positions[trip.region]
 for i in chart.positions.size():
  if chart.zones[i]>=0 or chart.ports.has(i):continue
  var slot:=site(i,1)
  if sites.has(slot):continue
  var gap:=chart.positions[i].distance_squared_to(origin)
  if gap<best:pick=slot;best=gap
 return pick

func mark(ship,id:int,accept:=false,release:=false)->bool:
 if not available(ship):return false
 var v=ship.frontier
 var store=ship.store
 var old:=[pin,prospect,store.tracked_job,store.region_state,store.systems]
 if release:
  if prospect!=id or id<0:return false
  prospect=-1
  if pin==id:pin=-1
  if store.tracked_job==key(id):store.tracked_job=""
 else:
  if accept:
   if not v.active or not v.visiting or v.entry.kind!="station" or v.nearby()!="desk":return false
   if id<0 or id!=discover(ship.flight.expedition):return false
   prospect=id
  if id<0:return false
  if not sites.has(id) and not studies.has(id) and prospect!=id and not album.includes(id) and not springs.records.has(id) and not tides.records.has(id) and not suppers.records.has(id) and not berths.records.has(id) and not Ticket.includes(shifts,id):
   return council.mark(ship,id)
  pin=id
 if store.save(ship.rows):
  if release and focus==id:focus=-1
  if not release:focus=id;freight.follow=false;yards.follow=-1;passengers.follow=-1;water.follow=-1
  return true
 pin=old[0];prospect=old[1];store.tracked_job=old[2]
 store.region_state=old[3];store.systems=old[4]
 return false

func record(ship,id:int,value:int)->bool:
 var v=ship.frontier
 if not available(ship) or not v.active or not v.visiting or v.id!=id:return false
 if v.entry.kind not in ["relic","tear","knot"] or sites.has(id) or id==prospect:return false
 if value<1 or value>63 or not v.shore.relic or not v.shore.relic.valid(v.entry,value):return false
 var previous:int=studies.get(id,0)
 if previous==63 or value==previous:return false
 var store=ship.store
 var saved:=[store.tracked_job,store.region_state,store.systems]
 var deed = preload("pilot_deeds/deeds.gd").watch(ship,"study",id)
 studies[id]=value
 if value==63 and store.tracked_job==key(id):store.tracked_job=""
 if deed.save():return true
 if previous==0:studies.erase(id)
 else:studies[id]=previous
 store.tracked_job=saved[0];store.region_state=saved[1];store.systems=saved[2]
 return false

# The tracker has one line. The journal keeps the full sequence. These are
# read-only directions. Only the pilot may select a signal or fire the drive.
func compass(ship,row:Dictionary)->String:
 var cargo:=row.has("waybill")
 var id:int=freight.goal() if cargo else row.frontier
 if id<0:return row.tip
 var f=ship.flight
 var trip=f.expedition
 if not cargo and not row.has("aquifer") and not row.has("water") and not row.has("tidal") and not row.has("supper") and order==id and not towing:
  if port(ship):return t("Journal · Collect the launch")
  if not trip.away():return t("Dock at a station first")
  if not trip.plan or not trip.plan.settled:return t("Return to network")
  id=site(trip.region,0)
 if not ship.walker.seated and not trip.away():return t("Open the atlas at the helm")
 var name:=address(id)
 if trip.moving() or trip.region!=floori(id/6.) or not trip.plan:return t("Atlas  ·  %s")%name
 if trip.selected!=id%6:return t("Select signal  ·  %s")%name
 if trip.following:return t("On approach to %s")%name
 if trip.can_land(f):return t("Land at %s")%name
 return t("Approach")+"  ·  "+name

func state(id:int)->int:return sites.get(id,0)
func stage(id:int)->int:return state(id)>>2
func status(id:int)->String:
 if id==order:return t("Escort the launch") if towing else t("Collect the launch")
 if settlement.filed(id):return Settlement.t("Camp handed over")
 if settlement.phase(id)>=Settlement.OPEN:return Settlement.t("Resettlement post")
 return t(["Survey","Field camp","Trade post"][stage(id)])

static func port(ship)->bool:
 var f=ship.flight
 if f.expedition.away() or f.mode!=f.Mode.BERTH or f.berth<0:return false
 var contact:int=f.Regions.BERTH_CONTACT[f.berth]
 return f.Regions.CONTACTS[contact].kind=="station" and not ship.outside and not ship.riding

func waiting(ship,id:int)->int:
 return maxi(0,ship.store.drift.deadlines.get(key(id),0)-ship.flight.avionics.world.now)

func at_site(ship,id:int)->bool:
 var v=ship.frontier
 return v.active and v.visiting and v.id==id and v.entry.kind=="island"

func available(ship)->bool:
 return not (ship.crew.bridge.guest or ship.flight.remote_helm or ship.crew.roster.size()>1)

# All setters pass through one atomic home write. A failed commit leaves
# cargo, credits, assignment, selected tracker and the *previous* file intact.
func change(ship,id:int,action:String,shown:Dictionary={})->String:
 if not available(ship):return t("Solo flight required")
 var world=ship.flight.avionics.world
 var error:=t("Check the current assignment")
 var refusal:=Settlement.why(world,action)
 if refusal!="":return refusal
 if action in ["charter","connect"] or action in Settlement.ACTIONS:
  if not Settlement.present(self,ship,id):return error
 var terms:={}
 if action in Settlement.ACTIONS:
  terms=settlement.offer(self,ship,id,action,str(shown.get("good","")))
  if not Settlement.matches(terms,shown):return LaunchDesk.t("Terms changed. Check the new offer.")
  if not terms.funded:return terms.settlement_hint
 if launches and action in ["request","escort","charter","load","cancel","land"]:
  return _launch_change(ship,id,action,shown)
 var v=ship.frontier
 var here:=at_site(ship,id)
 var store=ship.store
 var stock:Dictionary=store.drift.stock
 var depot:Dictionary=world.ports[str(TARIFF)]
 var old:=[state(id),order,towing,world.captain_credits,depot.credits,store.region_state,store.systems,store.tracked_job,pin,prospect,passage]
 var phase:=settlement.phase(id)
 var trading:=action in ["trade","workshop_trade","guest_trade","quay_trade","branch_trade"]
 var deed = preload("pilot_deeds/deeds.gd").watch(ship,"exchange" if trading else "island",id)
 var goods:Dictionary=stock.duplicate() if trading or action=="camp_supply" else {}
 var timers:Dictionary=store.drift.deadlines.duplicate()
 var value:=state(id)
 # Boarding and cancellation can also be issued in the ship's journal.
 if action=="load" or action=="cancel":
  if order!=id or value!=3 or (towing and action=="load"):return error
  var at_port:bool=port(ship) or (v.active and v.visiting and v.entry.kind=="station" and v.nearby()=="desk")
  if action=="load":
   if not at_port:return t("Dock at a station first")
   towing=true;pin=id;passage=true
  else:
   if towing and not at_port:return t("Return the launch at a station")
   order=-1;towing=false;passage=false
 else:
  var exchange_here:bool=action=="trade" and v.active and v.visiting and v.id==id and v.trade_counter(v.nearby())
  if not here and not exchange_here:return error
  var terminal:bool=v.nearby()=="desk"
  if trading:
   var special:=action=="workshop_trade"
   if special:
    if not here or not yards.running(id) or not v.shop or v.nearby()!="worker":return error
   elif action=="quay_trade":
    if not moorings.present(ship,id) or moorings.phase(id)!=Moorings.OPEN:return error
    if v.nearby()!="partner" or not v.waterfront.on_deck():return error
   elif action=="guest_trade":
    if not passengers.records.has(id) or not here or v.nearby()!="town" or ship.paused:return error
   elif action=="branch_trade":
    if not terminal or phase<Settlement.OPEN or not passengers.records.has(id):return error
   elif not exchange_here and (v.nearby() not in ["town","desk"] or not (value==8 or v.entry.has("district"))):return error
   if not world.devices.online():return Freight.t("Install the compression module on the lower deck first.")
   if waiting(ship,id)>0:return t("Next shipment in %d s")%waiting(ship,id)
   var pair:=Yards.service(self,v.entry,v.shop.craft) if special else goods_for(v.entry)
   if action=="guest_trade":pair=Passengers.exchange(self,v.entry,id)
   if action=="branch_trade":pair=settlement.pair(self,v.entry,id)
   if action=="quay_trade":pair=Moorings.exchange(self,v.entry,id)
   if stock.get(pair[0],0)<1:return t("Bring 1 %s in the hold")%t(Hold.GOODS[pair[0]][0])
   if stock.get(pair[1],0)>=2147483647 or world.now>2147483647-PERIOD:return t("Hold full")
   if not store.drift.deadlines.has(key(id)) and store.drift.deadlines.size()>=4096:return t("Hold full")
   stock[pair[0]]-=1
   if stock[pair[0]]==0:stock.erase(pair[0])
   stock[pair[1]]=stock.get(pair[1],0)+1
   # A regular inbound ferry brings the next local stock sooner. Existing
   # deadlines, special contracts and exchanges keep their original rates.
   var interval:int=berths.interval(id,PERIOD) if action=="trade" else PERIOD
   store.drift.deadlines[key(id)]=world.now+interval
  elif action in Settlement.ACTIONS:
   # The same save owns the physical delivery, the port's wages and the
   # handover. No second launch, claim on the bank or fictitious resident.
   if terms.pay>0 and world.pay_local(TARIFF,terms.pay)!=terms.pay:return error
   match action:
    "relay_report":settlement.records[id]=Settlement.HANDED_OVER
    "resettle":settlement.records[id]=Settlement.PLANNED
    "branch":settlement.records[id]=Settlement.OPEN
    "reverse_line":settlement.records[id]=Settlement.RETURNING if phase==Settlement.OPEN else Settlement.OPEN
    "camp_supply":
     stock[terms.good]-=1
     if stock[terms.good]==0:stock.erase(terms.good)
     store.drift.deadlines[key(id)]=world.now+PERIOD
     if phase==Settlement.PLANNED:settlement.records[id]=Settlement.SUPPLIED
  elif v.entry.has("district") or value>=8:return error
  elif action in ["left","right"]:
   if action!=v.nearby():return error
   var mask:=1 if action=="left" else 2
   if value&mask:return error
   sites[id]=value|mask
   if prospect==id:prospect=-1
  elif not terminal:return error
  elif value==7 and action=="connect":
   sites[id]=8
   settlement.records.erase(id)
  elif value!=3:return error
  elif action=="request":
   if order>=0:return t("The launch is bound for %s")%address(order)
   order=id
  elif action=="land":
   if order!=id or not towing:return error
   order=-1;towing=false;passage=false;sites[id]=4
  elif action=="charter":
   if order==id:return error
   if world.captain_credits<cost(id):return t("Short on credits? You can escort the launch for free.")
   if depot.credits>2147483647-cost(id):return error
   world.captain_credits-=cost(id);depot.credits+=cost(id)
   sites[id]=4
  else:return error
 if (state(id)==8 or settlement.filed(id)) and store.tracked_job==key(id):store.tracked_job=""
 if deed.save():
  if action=="load":focus=id;freight.follow=false;yards.follow=-1;passengers.follow=-1;water.follow=-1
  return ""
 if old[0]==0:sites.erase(id)
 else:sites[id]=old[0]
 order=old[1];towing=old[2];world.captain_credits=old[3];depot.credits=old[4]
 store.region_state=old[5];store.systems=old[6];store.tracked_job=old[7];pin=old[8];prospect=old[9];passage=old[10]
 if phase:settlement.records[id]=phase
 else:settlement.records.erase(id)
 if trading or action=="camp_supply":store.drift.stock=goods
 store.drift.deadlines=timers
 return t("Save failed. Nothing changed.")

# Keep voluntary service accessible without a wallet. Financial orders need
# the offer displayed at the island. Neither the price nor the pilot is read
# from the current focus after confirmation.
func _launch_change(ship,id:int,action:String,shown:Dictionary)->String:
 var row:Dictionary=launches.active()
 var invalid:=t("Check the current assignment")
 var wrote:=false
 if action in ["request","escort","charter"]:
  var mode:String=launches.PERSONAL if action=="request" else action
  var now:Dictionary=launches.quote(ship.profile,self,ship.flight.avionics,id,mode)
  if action=="request" and shown.is_empty():shown=now
  if now.is_empty() or now!=shown:return invalid
  if not now.funded:return LaunchDesk.reason(now)
  wrote=launches.charter(ship,id,shown) if action=="charter" else launches.request(ship,id,mode,shown)
 else:
  if order!=id or row.is_empty():return invalid
  if not shown.is_empty() and shown!=row:return invalid
  match action:
   "land":wrote=launches.land(ship,id,row.serial)
   "load","cancel":
    if action=="load" and towing:return invalid
    if towing or action=="load":
     var v=ship.frontier
     if not port(ship) and not (v.active and v.visiting and v.entry.kind=="station" and v.nearby()=="desk"):
      return t("Return the launch at a station") if towing else t("Dock at a station first")
    if action=="load":
     wrote=launches.collect(ship,id,row.serial)
     if wrote:focus=id;freight.follow=false;yards.follow=-1;passengers.follow=-1;water.follow=-1
    else:wrote=launches.cancel(ship,id,row.serial)
 return "" if wrote else t("Save failed. Nothing changed.")

# Save and the half-second tracker tick only need keys or one card. Do not
# format every island and mechanism each time the pilot checks a bearing.
func active_keys(ship,keys:Dictionary)->void:
 if ship.crew.bridge.guest or ship.flight.remote_helm:return
 yards.active_keys(keys)
 springs.active_keys(keys)
 passengers.active_keys(keys)
 moorings.active_keys(keys)
 water.active_keys(keys)
 tides.active_keys(keys)
 suppers.active_keys(keys)
 Ticket.keys(shifts,keys)
 berths.active_keys(keys)
 if not council.pending.is_empty() and council.visible_to(ship):keys[council.key()]=true
 if not freight.bill.is_empty():keys[Freight.ACTIVE]=true
 if order>=0:keys[key(order)]=true
 for id:int in studies:
  if studies[id]!=63:keys[key(id)]=true
 if prospect>=0:keys[key(prospect)]=true
 for id:int in sites:
  if sites[id]!=8 and not settlement.filed(id):keys[key(id)]=true

func lookup(ship,tag:String,archive:=false)->Dictionary:
 if tag.begins_with(Council.PREFIX):
  return WardNotice.page(self,tag,archive) if council.visible_to(ship) else {}
 if tag.begins_with(Berths.Terminal.PREFIX):return berths.terminal.lookup(self,ship,tag,archive)
 var ferry_prefix:String=Berths.HISTORY if archive else Berths.PREFIX
 if tag.begins_with(ferry_prefix):
  if ship.crew.bridge.guest or ship.flight.remote_helm:return {}
  var port:=int(tag.trim_prefix(ferry_prefix))
  return berths.card(self,port,archive) if port>=24 and port<LIMIT and Berths.key(port,archive)==tag else {}
 if tag.begins_with(Ticket.PREFIX):
  if ship.crew.bridge.guest or ship.flight.remote_helm:return {}
  return Ticket.page(self,ship,tag,archive)
 if tag.begins_with(Suppers.PREFIX):
  if ship.crew.bridge.guest or ship.flight.remote_helm:return {}
  var house:=int(tag.trim_prefix(Suppers.PREFIX))
  return suppers.card(self,house,archive) if house>=24 and house<LIMIT and Suppers.key(house)==tag else {}
 if tag.begins_with(Tides.PREFIX):
  if ship.crew.bridge.guest or ship.flight.remote_helm:return {}
  var beach:=int(tag.trim_prefix(Tides.PREFIX))
  return tides.card(self,beach,archive) if beach>=24 and beach<LIMIT and Tides.key(beach)==tag else {}
 if tag.begins_with(Water.PREFIX):
  if ship.crew.bridge.guest or ship.flight.remote_helm:return {}
  var region:=int(tag.trim_prefix(Water.PREFIX))
  return water.card(ship,region,archive) if Water.key(region)==tag else {}
 if tag.begins_with(Moorings.PREFIX):
  if ship.crew.bridge.guest or ship.flight.remote_helm:return {}
  var quay:=int(tag.trim_prefix(Moorings.PREFIX))
  return moorings.card(self,quay,archive) if quay>=24 and quay<LIMIT and Moorings.key(quay)==tag else {}
 if tag.begins_with(Passengers.PREFIX):
  if ship.crew.bridge.guest or ship.flight.remote_helm:return {}
  var island:=int(tag.trim_prefix(Passengers.PREFIX))
  return passengers.card(self,island,archive) if island>=24 and island<LIMIT and Passengers.key(island)==tag else {}
 if tag.begins_with(Springs.PREFIX):
  if ship.crew.bridge.guest or ship.flight.remote_helm:return {}
  var spring:=int(tag.trim_prefix(Springs.PREFIX))
  return springs.card(self,spring,archive) if spring>=24 and spring<LIMIT and Springs.key(spring)==tag else {}
 if tag.begins_with(Yards.PREFIX):
  if ship.crew.bridge.guest or ship.flight.remote_helm:return {}
  var project:=int(tag.trim_prefix(Yards.PREFIX))
  return yards.card(self,project,archive) if project>=24 and project<LIMIT and Yards.key(project)==tag else {}
 if tag==Freight.ACTIVE:
  if archive or ship.crew.bridge.guest or ship.flight.remote_helm or freight.bill.is_empty():return {}
  return freight.card(self,freight.bill,false)
 var id:=int(tag.trim_prefix("frontier/"))
 if id<24 or id>=LIMIT or key(id)!=tag:return {}
 var rows:=assignments(ship,archive,id)
 return rows[0] if rows.size()==1 else {}

func assignments(ship,history:bool,only:=-1,compact:=false)->Array:
 var result:=[]
 if ship.crew.bridge.guest or ship.flight.remote_helm:return result
 if only<0:
  yards.pages(self,result,history,compact)
  springs.pages(self,result,history,compact)
  freight.append_pages(self,result,history)
  passengers.pages(self,result,history,compact)
  moorings.pages(self,result,history,compact)
  water.pages(ship,result,history,compact)
  tides.pages(self,result,history,compact)
  suppers.pages(self,result,history,compact)
  Ticket.pages(self,ship,result,history,compact)
  berths.pages(self,result,history,compact)
  if council.visible_to(ship):WardNotice.pages(self,result,history,compact)
 var signals:=studies.keys() if only<0 else ([only] if studies.has(only) else [])
 for id:int in signals:
  var complete:bool=studies[id]==63
  if history!=complete:continue
  if compact:
   result.append({"key":key(id),"field_card":id})
   continue
  var title:=t("Signal survey")
  var goal:=t("Follow the markers and activate the instruments")
  var step:=t("Survey complete") if complete else goal
  result.append({"key":key(id),"title":title+"  ·  "+address(id),"art":"receiver",
   "frontier":id,"goal":-1,"pay":0,"tip":step,"steps":[[t("Land"),true],[goal,complete]],
   "drop":"","locked":"","origin":t("Personal log"),"endpoint":address(id)})
 var active:=sites.keys() if only<0 else ([only] if sites.has(only) else [])
 if prospect>=0 and not history and only in [-1,prospect]:active.push_front(prospect)
 for id:int in active:
  var n:=state(id)
  var handed:=settlement.filed(id)
  if history!=(n==8 or handed):continue
  if compact:
   var ref:={"key":key(id),"field_card":id}
   if order==id:result.push_front(ref)
   else:result.append(ref)
   continue
  var name:=address(id)
  var base:=n>=4
  var commissioned:=n==8
  var issued:=order==id
  var checked:=n>=3
  var title:=t("First landing") if not base else t("Freight line")
  var steps:=[[t("Check both survey stakes"),checked],[t("Charter or escort a launch"),base or issued]]
  var finish:=t("Open the freight line") if commissioned else Settlement.t("Hand over the relays")
  if base:steps.append_array([[t("Meet the settlers"),true],[t("Align both relays"),n>=7],[finish,commissioned or handed]])
  elif issued:steps.append_array([[t("Collect the launch"),towing],[t("Land at %s")%name,false]])
  var tip:=t("Check both survey stakes")
  if n==3:tip=t("Visit the survey beacon")
  if base:tip=t("Align both relays") if n<7 else finish
  if handed:tip=Settlement.t("Camp handed over")
  if issued:tip=t("Escort the launch") if towing else t("Dock at any station, then choose “Collect the launch” here.")
  if issued and passage:tip=t("Jump to %s paid for by the expedition")%name
  if commissioned:tip=t("Trade post")
  var item:={"key":key(id),"title":title+"  ·  "+name,"art":"atoll" if not base else "yard",
   "frontier":id,"goal":-1,"pay":0,"tip":tip,"steps":steps,"drop":"","locked":"",
   "origin":t("Personal log"),"endpoint":name}
  if issued and launches:
   var contract:Dictionary=launches.active()
   if contract.get("site")==id:
    item.launch=contract
    item.pay=contract.shares.captain
    if contract.shares.own_fuel:
     var warning:=LaunchDesk.t("Used pass · Fly on your fuel")
     item.tip=warning if towing else t("Dock at any station, then choose “Collect the launch” here.")+" "+warning
  if issued:result.push_front(item)
  else:result.append(item)
 if history and only<0 and not album.empty():album.append_pages(ship,result)
 return result
