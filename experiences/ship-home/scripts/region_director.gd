# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One simulation per captain. Stores only IDs, quantities and simulation deadlines.
const R:=preload("res://scripts/egregore_regions.gd")
const Deck:=preload("res://scripts/mission_deck.gd")
const Fleet=preload("fleet.gd")
const LaunchCash=preload("fares/launch_cash.gd")
const YardParts=preload("res://scripts/yard_catalog.gd")
const SupplyTrace=preload("supply_trace.gd")
var supply:=SupplyTrace.new()
const LindenSupply=preload("linden_supply/proof.gd")
var linden_supply:Dictionary={}
const KeelBook=preload("keel_book/fund.gd")
const ArmoryPayment=preload("armory/payment.gd")
const WorkshopBill=preload("ship_service/bill.gd")
var keel:=KeelBook.new()
# Ephemeral local command authority. Reattached from the authenticated pilot.
const Forwarding=preload("registry/freight_permit.gd")
var captain_duty:WeakRef
# Transient presence. A passenger cannot displace a visible host at supper.
var cafe_host:WeakRef
const DeviceSlots=preload("device_slots.gd")
# Saved with flight, never copied into the captain's regional ledger.
var devices:=DeviceSlots.new()
const Yard:=preload("res://scripts/yard_production.gd")
const Board:=preload("res://scripts/contract_board.gd")
const Reading:=preload("quay_jobs/attention.gd")
const FreightReview:=preload("res://scripts/freight_review.gd")
const Connections=preload("residents/connections.gd")
const Food=Connections.Food
const Relay=Connections.Relay
const Service:=preload("res://scripts/passenger_service.gd")
const Life=preload("district_life.gd")
var life:=Life.new()
const Strategic=preload("strategic_line/ledger.gd")
var strategic:=Strategic.new()
const TradeOffice=preload("trade_office/office.gd")
var trade_office:=TradeOffice.new()
const HarbourWorks=preload("harbour_works/settings.gd")
var harbour_works:=HarbourWorks.new()
var cooperative:Array=[]
var departures:Dictionary={}
var fare_offers:Dictionary={}
var duty:Dictionary={}
var guest_parties:Dictionary={}
# One packed meal per traveller, carried with their party.
var eaten:Dictionary={}
const Rescue:=preload("res://scripts/derelict_rescue.gd")
const Cat:=preload("res://scripts/black_cat.gd")
const Replay=preload("story_replay.gd")
var replays:Dictionary={}
var rescue_story:="silent"
var lumi:=false
var lumi_market:={}
var beacons:Dictionary={}
var cat_story:="silent"
const Survey:=preload("res://scripts/surface_survey.gd")
var survey:=Survey.new(self)
const Planner:=preload("res://scripts/regional_planner.gd")
const GOODS:=["provisions","components","samples","fuel canisters"]
# A site's export and its local demand. Other goods can be added independently.
static var PORTS:Dictionary={0:[1,0],1:[0,2],8:[2,1],9:[0,1],10:[1,0],15:[2,1],18:[0,2],
 2:[1,2],16:[2,0],14:[0,2],19:[2,1],11:[1,0],12:[0,1],13:[0,2],17:[2,1],20:[1,2]}.merged(R.frontier.ports).merged(R.nearshore.ports)
const League=preload("res://scripts/island_confederation.gd")
static var districts:=League.catalog(R,PORTS)
# Home port, speciality, cruise speed. All coordinates are derived from real berths.
static var FLEET:Dictionary={3:[0,0,73],6:[2,2,62],21:[17,1,64],22:[16,2,76],23:[0,1,70]}.merged(R.frontier.fleet).merged(R.nearshore.fleet)
# Only FLEET is exported to public traffic or used to seed old radio slots.
const Cutter=preload("siskin/incident.gd")
const CutterProof=preload("siskin/proof.gd")
var siskin:=Cutter.new()
static var HAULERS:Dictionary=FLEET.merged({R.SISKIN:[Cutter.PIER,0,54]})

func carriers() -> Dictionary:
 return HAULERS if siskin.met() else FLEET

func dispatchable() -> Dictionary:
 return HAULERS if siskin.released() else FLEET
static var RESPONDERS:Array=[27,28,29]+R.frontier.responders+R.nearshore.responders
# Local campaign policy. A quote is frozen when published, including for short lots.
const STATION_FLOAT:=4096
const CONTINUITY_FLOAT:=STATION_FLOAT*3/4
const Continuity=preload("haul/continuity.gd")
const Haul=preload("haul/tariff.gd")
var authority:=Haul.Fund.new()
const Finance=preload("yard_finance/ledger.gd")
var finance:=Finance.new()
var carrier_log:=preload("haul/carrier_meter.gd").new()
# Non-owning index, rebuilt after loading or rolling back the region.
var _running_hire:Dictionary={}:
 set(value):
  _running_hire=value
  authority.freight=int(value.get("support",0))

func captain_quote(job:Dictionary,at:int) -> Dictionary:
 return Haul.offer(self,job,at)

static func captain_fee(job:Dictionary) -> int:
 return Haul.fee(job)

# Expose the optional instruction only with both settlement adapters installed.
func yard_repayment_version() -> int: return 1

func burn_log(before:float,after:float) -> void:
 if before>after:
  finance.meter(before,after)
  carrier_log.meter(Haul.Bill.reading(before)-Haul.Bill.reading(after))
 if not _running_hire.is_empty() and before>after:
  _running_hire.meter+=Haul.Bill.reading(before)-Haul.Bill.reading(after)

const RIFT_FEE:=12
const PATROL_FEE:=24
const GALLEY_FEE:=10
# Unit values for provisions, components and samples at a well-stocked supplier.
const StockPrice=preload("haul/stock_price.gd")
const GOODS_BASE_PRICE:=StockPrice.GOODS_BASE_PRICE
const FREIGHT_PER_UNIT:=2
const FREIGHT_DISTANCE_STEP:=2000.0
const FUEL_RANGE_PER_UNIT:=4000.0
const HAULER_TANK:=32
const DEPOT_CAPACITY:=Board.DEPOT_CAPACITY
const REORDER_FUEL:=DEPOT_CAPACITY/2
const PLATFORM_FLIGHT_RESERVE:=16
const SERVICE_DISPATCH_DELAY:=180
const PUMP_PRICE:=1
const Line:=preload("res://scripts/public_line.gd")
const Exchange=preload("transit_exchange.gd")
var transit:=Exchange.new()
const Artel=preload("artel.gd")
var company:=Artel.new()
const Workshop=preload("workrooms/partner.gd")
var workshop:=Workshop.new()
var passage:Dictionary={}
# Debited on acceptance. Held separately from port jobs and the online wallet.
var pier_freight:Dictionary={}
var corridor:="" # Published timetable only. Contributions and ballots live on the server.
const Record=preload("captain_record.gd")
const Ticket=preload("orchard_passage.gd")
var record:=Record.new()
var courier_notice:=false
const Trip=preload("res://scripts/field_expedition.gd")
var expedition:Dictionary={}
const Orders=preload("drift_orders.gd")
const Calls=preload("stray_calls.gd")
var calls:=Calls.new()
var orbital:=Orders.new()
var commuters:Dictionary={}
var captain_credits:=0
# Keep the validated balance through restore until the corresponding
# captain's log is attached. Later home writes always sample the live fund.
var _launch_cash:Dictionary={}
func launch_account()->Dictionary:
 if has_meta(LaunchCash.BINDING):return get_meta(LaunchCash.BINDING).account()
 return _launch_cash.duplicate(true)

# Confirmed external payments are the only inflow to the closed port simulation.
var bank_inflow:=0
var pending_debit:Dictionary={}

static func company_fee(home:int,dest:int,units:int) -> int:
 var distance:float=R.CONTACTS[home].p.distance_to(R.CONTACTS[dest].p)
 return 8*units+freight_quote(units,distance)

static func freight_quote(units:int,distance:float) -> int:
 return units*(FREIGHT_PER_UNIT+ceili(distance/FREIGHT_DISTANCE_STEP))

# A supplier holding fewer than two full uncommitted lots asks a scarcity premium.
static func goods_unit_price(good:int,free:int) -> int:
 return StockPrice.unit(good,free)

static func purchase_total(order:Dictionary) -> int:
 # A signed yard pays its part of this delivery only. Release removes hire.
 var hire:Variant=order.get("hire")
 if hire is Dictionary and hire.get("v")==Haul.YARD_HIRE:
  return int(hire.base)+int(order.goods_value)
 return int(order.fee)+int(order.goods_value)

# One unloading slot per buyer. The accepted lot itself is the escrow record.
func freight_held(site:int) -> int:
 var order:Dictionary=jobs.get(str(site),{})
 return purchase_total(order) if order.get("phase","open")!="open" else 0

# Holds still in the till. Mill and feeder escrows have already left it.
func workshop_held(site:int) -> int:
 var port:Dictionary=ports[str(site)]
 return int(port.get("mill",{}).get("held",0))+int(port.get("bakery",{}).get("held",{}).get(Food.Shop.TILL,0))

const GalleyHold=preload("shore_income/kitchen/hold.gd")

func kitchen_held(site:int) -> int:
 return GalleyHold.cash(self,site)

# External buyers, wages and local commissions must leave the entire
# posted invoice intact. Only the board may replace its own open order.
func available_credits(site:int,replace_order:=false) -> int:
 var order:Dictionary=jobs.get(str(site),{})
 var budget:=int(ports[str(site)].credits)-workshop_held(site)-trade_office.held(site)-PortShift.held(self,site)-survey.reading(site)-kitchen_held(site)
 budget-=preload("port_pay/repair_fund.gd").held(self,site)
 return budget if replace_order or order.is_empty() else budget-purchase_total(order)

# Discretionary orders must leave enough for the next meal and worker.
# Existing invoices and wages settle against available_credits instead.
func new_work_budget(site:int,replace_order:=false)->int:
 return maxi(0,available_credits(site,replace_order)-GALLEY_FEE-Exchange.WAGE)

# Campaign work draws from the commissioning port. Even an unaccepted
# consignment needs its quoted goods and freight covered. Never mint money
# from a local save into the online wallet.
func pay_local(site:int,amount:int) -> int:
 var key:=str(site)
 if not ports.has(key) or amount<=0:return 0
 if available_credits(site)<amount:return 0
 ports[key].credits-=amount
 captain_credits+=amount
 return amount

func undo_local_payment(site:int,paid:int) -> void:
 if paid<=0:return
 ports[str(site)].credits+=paid
 captain_credits-=paid

const LOT:=StockPrice.LOT
const MAX_STOCK:=StockPrice.MAX_STOCK
const SERVICE_TIME:=12
const APPROACH_TIME:=4.5
const MOORING:=Vector3(54,74,-60)
const HISTORY:=24
var now:=0
var fraction:=0.0
var ports:Dictionary={}
var ships:Dictionary={}
var holding:Dictionary={}
var jobs:Dictionary={}
var tenders:Dictionary={}
var pirate_quiet_until:=0
var news:Array=[]
var _bulletin_copy:=preload("broadcast/wire.gd").new()

func _init(publish:=true) -> void:
 for site:int in PORTS:
  var stock:=[6,6,6]
  stock[PORTS[site][0]]=18
  ports[str(site)]={"stock":stock,"queue":[],"credits":STATION_FLOAT,"fuel":DEPOT_CAPACITY,"pump_price":PUMP_PRICE}
  if not port_service(site).is_empty():
   ports[str(site)].merge({"batch_due":0,"batches":0})
 for id:int in FLEET:
  var site:int=FLEET[id][0]
  # A distinct holding point for each lane. A queued vessel never sits
  # above the one being unloaded or on the responders' outbound path.
  var lane:=0
  for other in holding:
   if R.CONTACTS[other].sector==R.CONTACTS[id].sector:lane+=1
  var side:=-1. if lane%2==0 else 1.
  holding[id]=MOORING+Vector3(side*(13.+floori(lane*.5)*16.),15.,23.)
  ships[str(id)]=new_hauler(site)
 holding[R.SISKIN]=Cutter.SHELF
 for region in RESPONDERS.size():
  var home:int=R.GATE_CONTACT[region]
  holding[RESPONDERS[region]]=MOORING+Vector3(31.,22.,-12.)
  tenders[str(RESPONDERS[region])]={"site":home,"to":home,"phase":"standby","start":0,"until":0,"patient":-1}
 if publish:post_jobs()

static func new_hauler(site:int) -> Dictionary:
 return {"site":site,"to":site,"phase":"idle","start":0,"until":0,"job":"","plan":[],"runs":0,"credits":0,"fuel":HAULER_TANK,"raided":false}

func distance_between(a:int,b:int) -> float:
 return R.CONTACTS[a].p.distance_to(R.CONTACTS[b].p)

static func is_yard(site:int) -> bool:
 return R.CONTACTS[site].get("shipyard",false)

static func port_service(site:int) -> Dictionary:
 return Yard.recipe_at(R.CONTACTS[site])

static func fuel_platform(site:int) -> int:
 return int(R.GATE_CONTACT[R.CONTACTS[site].sector])

# Uncollected canisters and pump sales draw on the same tank.
func pump_stock(site:int) -> int:
 return int(ports[str(site)].fuel)-Board.CANISTER*reserved_exports(site,Board.FUEL)

# Physical stock unavailable to anonymous withdrawals. A named claim
# overlaps its supplier's label until loading, never sum the two.
func reserved_exports(site:int,good:int) -> int:
 var units:int=ports[str(site)].get("food_crates",{}).size() if good==Food.FOOD else 0
 for job:Dictionary in jobs.values():
  if job.source==site and job.good==good and job.phase!="aboard" and not job.has("lines"):units+=int(job.units)
 return units+trade_office.outgoing(site,good)

# Places promised outside the normal order, ferry and company books.
func workshop_incoming(site:int,good:int) -> int:
 if good!=Food.FOOD:return 0
 if site==Relay.HUB:return Relay.inbound(self)
 return int(ports[str(site)].get("mill",{}).get("work",{}).get("units",0))

func stock_room(site:int,good:int) -> int:
 var order:Dictionary=jobs.get(str(site),{})
 var booked:=int(order.units) if order.get("good",-1)==good and not order.has("lines") else 0
 booked+=trade_office.incoming(site,good)+orbital.incoming(site,good)
 if good==Board.FUEL:return (DEPOT_CAPACITY-int(ports[str(site)].fuel))/Board.CANISTER-booked
 booked+=company.incoming(site,good,PORTS)+workshop.incoming(site,good,PORTS)+transit.incoming(site,good)+workshop_incoming(site,good)
 return MAX_STOCK-int(ports[str(site)].stock[good])-booked-GalleyHold.incoming(self,site,good)

func supply_gap(site:int,good:int,review_open:=false) -> int:
 var port:Dictionary=ports[str(site)]
 var incoming:Dictionary=jobs.get(str(site),{})
 var booked:=int(incoming.units) if incoming.get("good",-1)==good and not incoming.has("lines") else 0
 if review_open and incoming.get("phase")=="open":booked=0
 booked+=trade_office.incoming(site,good)+orbital.incoming(site,good)
 if good==Board.FUEL:
  var space:=maxi(0,floori(float(DEPOT_CAPACITY-port.fuel)/Board.CANISTER)-booked)
  if port.fuel<=REORDER_FUEL:return space
  return space if booked==0 and space>0 and FreightReview.stranded(self,site,space) else 0
 booked+=company.incoming(site,good,PORTS)+workshop.incoming(site,good,PORTS)
 if site in Line.PORTS:booked+=transit.incoming(site,good)
 var target:=int(districts.get(site,{}).get("reserve",10))
 var recipe:=port_service(site)
 if not recipe.is_empty():
  if not recipe.inputs.has(good):return 0
  # Freight can replenish for committed exports. Only physical space counts for staffing.
  var slots:=Yard.output_slots(port,MAX_STOCK+reserved_exports(site,recipe.good),recipe)
  target=recipe.inputs[good]*mini(slots,Yard.BUFFER_BATCHES)
 var current:=int(port.stock[good])
 if good==Food.FOOD:
  # A through pallet occupies the dock but cannot feed the district.
  target=mini(target+port.get("food_crates",{}).size(),MAX_STOCK-workshop_incoming(site,good))
 return maxi(0,target-current-booked-GalleyHold.incoming(self,site,good))

func product_name(site:int,good:int) -> String:
 if districts.has(site) and districts[site].output==good:return districts[site].product
 return GOODS[good].capitalize()

# Only show viable counterparties. Generic stock at a warehouse is not a
# promise of an open order, and routes to other sectors may require jumps.
func trade_links(site:int) -> Array[Dictionary]:
 var links:Array[Dictionary]=[]
 for peer:int in PORTS:
  if peer==site:continue
  var profile:Dictionary=districts.get(peer,{})
  var need:int=PORTS[site][1]
  var export_good:int=PORTS[site][0]
  var needs:Dictionary=port_service(peer).get("inputs",{PORTS[peer][1]:1})
  var buys:=needs.has(export_good)
  var sells:bool=PORTS[peer][0]==need
  if R.CONTACTS[site].sector!=R.CONTACTS[peer].sector or (not buys and not sells):continue
  const PortNews=preload("broadcast/harbour.gd")
  var journal:=PortNews.t("Supplies · %s")%PortNews.product(product_name(peer,need)) if sells else ""
  if buys:journal+=("\n" if sells else "")+PortNews.t("Buys · %s")%PortNews.product(product_name(site,export_good))
  links.append({"peer":peer,"name":R.CONTACTS[peer].name,"measure":profile.get("title",port_service(peer).get("title","Station")),"body":journal,"id":"trade-link"})
 return links

func post_jobs() -> void:
 for dest:int in PORTS:
  var key:=str(dest)
  var current:Dictionary=jobs.get(key,{})
  if ports[key].has("deferred_margin"):FreightReview.expire_margin(self,dest,current)
  if Reading.reading(self,current):continue
  # Reassign an unclaimed import slot when fuel runs low. A claimed contract always stands.
  if dest!=fuel_platform(dest) and (current.is_empty() or (current.phase=="open" and current.good!=Board.FUEL and current.born<now)):
   var needed:=supply_gap(dest,Board.FUEL)
   if needed>0:
    var fuel_order:=freight_offer(dest,Board.FUEL,needed)
    if not fuel_order.is_empty():
     ports[key].erase("freight_wait")
     jobs[key]=fuel_order;continue
  if not current.is_empty() or ports[key].has("freight_wait"):
   review_freight(dest)
   if jobs.has(key):continue
  if dest==Relay.TOWN and Connections.dispatch(self,true):continue
  var goods:Array=[PORTS[dest][1]]
  var recipe:=port_service(dest)
  if not recipe.is_empty():
   goods=recipe.inputs.keys()
   # Prioritise the ingredient that runs out first, even when its order is smaller.
   var stock:Array=ports[key].stock
   goods.sort_custom(func(a:int,b:int):
    var coverage_a:=int(stock[a])*int(recipe.inputs[b])
    var coverage_b:=int(stock[b])*int(recipe.inputs[a])
    return coverage_a<coverage_b if coverage_a!=coverage_b else supply_gap(dest,a)>supply_gap(dest,b))
  for good:int in goods:
   if ports[key].get("freight_wait",{}).get("good")==good:continue
   var wanted:=mini(LOT,supply_gap(dest,good))
   if wanted==0:continue
   var offer:=freight_offer(dest,good,wanted)
   if not offer.is_empty():
    if ports[key].has("freight_wait"):FreightReview.defer_margin(self,dest,good)
    ports[key].erase("freight_wait")
    jobs[key]=FreightReview.first_lot(self,offer,wanted)
    break

# A free dry-cargo bid gets one shift at its published terms. Tankers
# already have a separate physical fallback through dispatch_fuel.
func review_freight(dest:int) -> void:
 var key:=str(dest)
 var port:Dictionary=ports[key]
 var old:Dictionary=jobs.get(key,{})
 if Reading.reading(self,old):return
 var wait:Dictionary=port.get("freight_wait",{})
 if old.is_empty():
  if wait.is_empty():return
 elif old.phase!="open" or old.owner!=-1 or old.good==Board.FUEL or now-old.born<Service.SHIFT:return
 var good:int=old.good if not old.is_empty() else wait.good
 var since:int=old.get("waiting_since",old.born) if not old.is_empty() else wait.since
 var wanted:=mini(LOT,supply_gap(dest,good,true))
 # Only a normal review of the replacement can use the older clock.
 # Its first posted terms, age for dispatch and reader window stay intact.
 var published_since:=since
 var deferred:bool=port.has("deferred_margin") and int(port.deferred_margin.good)==good
 if deferred:
  FreightReview.expire_margin(self,dest,old)
  if port.has("deferred_margin"):since=mini(since,int(port.deferred_margin.since))
 var result:={}
 if wanted>0:
  result=FreightReview.quote(self,dest,good,wanted,old,since)
  if result.has("source") and purchase_total(result)>new_work_budget(dest,true):
   result={"reason":"budget"}
 else:
  var recipe:=port_service(dest)
  if port.stock[good]>=MAX_STOCK or (not recipe.is_empty() and Yard.output_slots(port,MAX_STOCK,recipe)==0):
   result={"reason":"storage"}
 if deferred and not is_same(result,old):
  # Do not give an ordinary substitute extra dispatch priority.
  if result.has("source") and not result.has("relief"):result.waiting_since=published_since
  port.erase("deferred_margin")
 if dest==Cutter.YARD and siskin.met():Cutter.Refit.changed(self,old,result)
 if result.has("source"):
  jobs[key]=result
  port.erase("freight_wait")
  return
 # Release both sides together. Linden and the artel can now bid for
 # the real shortage, without carrying an imaginary inbound pallet.
 jobs.erase(key)
 if result.is_empty():port.erase("freight_wait")
 else:port.freight_wait={"since":since,"good":good,"reason":result.reason}

# Uncommitted stock above the port's own buffer can cover another port's
# shortage. This mirrors the facility agent's market fallback in spaceprojectsim.
func exportable(site:int,good:int) -> int:
 var free:=Board.quantity(ports[str(site)],good)-reserved_exports(site,good)
 if good==Board.FUEL:return free-PLATFORM_FLIGHT_RESERVE/Board.CANISTER
 if good==Food.FOOD and not ports[str(site)].get("food_crates",{}).is_empty():
  return free-int(districts[site].reserve)
 if PORTS[site][0]==good:return free
 var recipe:=port_service(site)
 var buffer:=maxi(10,int(recipe.get("inputs",{}).get(good,0))*Yard.BUFFER_BATCHES)
 return free-buffer

func freight_offer(dest:int,good:int,wanted:int) -> Dictionary:
 var offer:={}
 var best_primary:=false
 var best_free:=0
 var best_rate:=2147483647
 var best_distance:=INF
 var budget:=new_work_budget(dest,true)
 for site:int in PORTS:
  if site==dest or R.CONTACTS[site].sector!=R.CONTACTS[dest].sector:continue
  if good==Board.FUEL and site!=fuel_platform(dest):continue
  var primary:bool=good==Board.FUEL or PORTS[site][0]==good
  if best_primary and not primary:continue
  var free:=exportable(site,good)
  if free<=0:continue
  var distance:=distance_between(site,dest)
  var haul:=freight_quote(1,distance)
  var price:=goods_unit_price(good,free)
  var rate:=price+haul
  var units:=mini(mini(wanted,free),floori(float(budget)/rate))
  if units<=0:continue
  if not offer.is_empty() and primary==best_primary:
   if not primary and free<best_free:continue
   if (primary or free==best_free) and (rate>best_rate or (rate==best_rate and distance>=best_distance)):continue
  best_primary=primary;best_free=free;best_rate=rate;best_distance=distance
  offer={"source":site,"dest":dest,"good":good,"phase":"open","born":now,"owner":-1,
   "units":units,"fee":units*haul,"goods_value":units*price}
  if not primary:offer.surplus=true
 supplier_premium(offer)
 return offer

func supplier_premium(offer:Dictionary) -> void:
 # Pay a continuity premium only on an actual purchase. The selected
 # producer, public carrier fee and quantity are already fixed. Keep
 # the buyer's normal operating float intact after the whole invoice.
 if not offer.is_empty() and offer.good!=Board.FUEL:
  var surplus:=available_credits(offer.dest,true)-STATION_FLOAT-purchase_total(offer)
  var gap:=CONTINUITY_FLOAT-int(ports[str(offer.source)].credits)
  if surplus>0 and gap>0:
   var premium:=ceili(float(gap)*4.*GOODS_BASE_PRICE[offer.good]/STATION_FLOAT)
   offer.goods_value+=mini(mini(gap,surplus)/int(offer.units),premium)*int(offer.units)

static func leg_fuel(origin:int,dest:int) -> int:
 if origin==dest:return 0
 return maxi(1,ceili(R.CONTACTS[origin].p.distance_to(R.CONTACTS[dest].p)/FUEL_RANGE_PER_UNIT))

# Invite available haulers in approach-distance order. Each still checks its fuel,
# funds and margin through the same dispatch rules as autonomous departures.
func request_collection(key:String,site:int,lot:String) -> bool:
 var job:Dictionary=jobs.get(key,{})
 if job.is_empty() or job.source!=site or job.phase!="open" or Board.freight_id(job)!=lot:return false
 var fleet:=dispatchable().keys()
 fleet.sort_custom(func(a:int,b:int):return distance_between(ships[str(a)].site,site)<distance_between(ships[str(b)].site,site))
 for id:int in fleet:
  var vessel:Dictionary=ships[str(id)]
  if vessel.until>now or R.CONTACTS[id].sector!=R.CONTACTS[site].sector:continue
  assign_job(id,vessel,key,true)
  if job.owner==id:return true
 return false

func assign_job(id:int,s:Dictionary,requested:="",called_by_captain:=false) -> void:
 if id==R.SISKIN and (not siskin.met() or (not siskin.released() and siskin.book.has("lot"))):return
 if s.phase!="idle" or s.job!="":return
 var depot:Dictionary=ports[str(s.site)]
 var available:=pump_stock(s.site)
 var price:int=depot.pump_price
 var selected_trip:={}
 var selected_net:=0
 var waiting:Array[Dictionary]=[]
 var selected:=""
 var best:=-INF
 for site:int in PORTS:
  var key:=str(site)
  if requested!="" and key!=requested:continue
  if not jobs.has(key):
   # A ship can come and go between production ticks. Retry a waiting
   # bid on the next normal dispatch in the same sector.
   if requested!="" or R.CONTACTS[site].sector!=R.CONTACTS[id].sector:continue
   if ports[key].get("freight_wait",{}).get("reason")!="busy":continue
   review_freight(site)
   if not jobs.has(key):continue
  var j:Dictionary=jobs[key]
  if not called_by_captain and Reading.reading(self,j):continue
  if j.phase!="open" or R.CONTACTS[j.dest].sector!=R.CONTACTS[id].sector:continue
  if id==R.SISKIN and (j.has("lines") or j.has("manifest") or j.has("facility")):continue
  var trip:=FreightReview.flight(self,s,j.source,j.dest,available,price)
  if trip.is_empty():continue
  var net:=FreightReview.net(self,j,trip.cost,trip.cash)
  if net<=0:continue
  # Compare earnings per simulated minute, including empty approach and both berth stops.
  var distance:=distance_between(s.site,j.source)+distance_between(j.source,j.dest)
  var minutes:=(2*SERVICE_TIME+distance/float(HAULERS[id][2]))/60.0
  var age:=now-int(j.get("waiting_since",j.born))
  var values:=[1.0-Board.quantity(ports[key],j.good)/16.0,float(age)/360.0,
   1.0 if j.good==HAULERS[id][1] else 0.0,distance_between(s.site,j.source)/30000.0]
  # The handling charge stays in the region. Rank feasible runs by
  # margin before that transfer, still require a profit after settlement.
  var score:=Planner.utility(values,[1.0,2.0,0.4,-0.8])+(float(j.fee)-float(trip.cost))/minutes
  if j.good==Board.FUEL and ports[key].fuel<=Board.CANISTER:score+=4.0
  if score>best:best=score;selected=key;selected_trip=trip;selected_net=net
  # An alternative must pass the very same attention, tank and margin checks.
  if requested=="" and not called_by_captain and j.dest!=s.site and age>=Service.SHIFT and districts.has(j.source):
   waiting.append({"key":key,"trip":trip,"net":net,"age":age})
 if selected=="":
  if requested=="" and (now+id)%30==0:consider_fuel_stop(id,s)
  return
 # Check shelves after the last busy bid was reviewed. Never trade down
 # the crew's net or reserve any future return load.
 if not waiting.is_empty() and selected==str(s.site) and FreightReview.can_wait(self,jobs[selected]):
  var oldest:=-1
  for alt:Dictionary in waiting:
   if alt.net<selected_net or (alt.net==selected_net and alt.age<=oldest):continue
   if not FreightReview.restarts(self,jobs[alt.key]):continue
   selected=alt.key;selected_trip=alt.trip;selected_net=alt.net;oldest=alt.age
 var j:Dictionary=jobs[selected]
 var plan:=Planner.itinerary(s.site,j.source,j.dest,false,distance_between)
 if plan.is_empty() or not claim_freight(j,id):return
 # Only a new, accepted NPC run records this ceiling. Pump tariffs can
 # change in flight. Earlier jobs retain their original settlement.
 j.handling_limit=FreightReview.limit_for(j,selected_trip.cost)
 s.plan=plan
 buy_flight_fuel(id,s,selected_trip.topup,Board.freight_id(j))
 s.job=selected;s.raided=false
 next_step(id,s)

func buy_flight_fuel(id:int,s:Dictionary,units:int,reason:String) -> void:
 if units==0:return
 var depot:Dictionary=ports[str(s.site)]
 var cost:=units*int(depot.pump_price)
 depot.fuel-=units;depot.credits+=cost
 s.fuel+=units;s.credits-=cost
 trade_office.fueled(s.site,id)
 _report_with_copy(id,"%s bought %d fuel for %d cr at %s · %s"%[R.CONTACTS[id].name,units,cost,R.CONTACTS[s.site].name,reason],{"kind":"pump","ship":id,"site":s.site,"units":units,"cost":cost,"reason":reason})

# Keep the platform as the usual stop. A remote port's tariff can make
# that detour cost more than every open order, even with a full depot.
func consider_fuel_stop(id:int,s:Dictionary) -> void:
 var hub:=fuel_platform(s.site)
 if hub==s.site or try_stop(id,s,hub):return
 var price:int=ports[str(s.site)].pump_price
 for site:int in PORTS:
  if site==hub or fuel_platform(site)!=hub or ports[str(site)].pump_price>=price:continue
  if try_stop(id,s,site):return

func try_stop(id:int,s:Dictionary,stop:int) -> bool:
 var hop:=leg_fuel(s.site,stop)
 var topup:=maxi(0,hop-int(s.fuel))
 var price:int=ports[str(s.site)].pump_price
 var cash_left:=int(s.credits)-topup*price
 if hop>HAULER_TANK or cash_left<0 or topup>pump_stock(s.site):return false
 var spare:=maxi(0,int(s.fuel)-hop)
 var available:=pump_stock(stop)
 var tariff:int=ports[str(stop)].pump_price
 # Count an onward load only when it can be picked up at the delivery
 # berth and paid for at that pump. Both orders remain available to others.
 for order:Dictionary in jobs.values():
  if order.phase!="open" or fuel_platform(order.dest)!=fuel_platform(stop):continue
  var route:=leg_fuel(stop,order.source)+leg_fuel(order.source,order.dest)
  var needed:=maxi(0,route-spare)
  if route>HAULER_TANK or needed>available or needed*tariff>cash_left:continue
  var net:=FreightReview.net(self,order,route*tariff,cash_left-needed*tariff)
  if net<=0:continue
  if net<=hop*price:
   var margin:=0
   var onward_price:int=ports[str(int(order.dest))].pump_price
   var stock:=pump_stock(order.dest)-(needed if order.dest==stop else 0)
   var cash_after:=cash_left-needed*tariff+route*tariff+net
   for onward:Dictionary in jobs.values():
    if onward.phase!="open" or onward.source!=order.dest:continue
    var fuel:=leg_fuel(onward.source,onward.dest)
    var cost:=fuel*onward_price
    if fuel>HAULER_TANK or fuel>stock or cost>cash_after:continue
    margin=maxi(margin,FreightReview.net(self,onward,cost,cash_after-cost))
   if net+margin<=hop*price:continue
  buy_flight_fuel(id,s,topup,"Fuel stop")
  s.fuel-=hop;s.to=stop;s.start=now;s.phase="fuel_stop"
  trade_office.flew(s.site,id)
  s.until=now+maxi(12,ceili(distance_between(s.site,stop)/float(HAULERS[id][2])))
  return true
 return false

func next_step(id:int,s:Dictionary) -> void:
 if s.plan.is_empty():
  s.phase="idle";s.until=now+6;return
 var op:Array=s.plan.front()
 s.to=int(op[1]);s.start=now
 if op[0]=="fly":
  s.fuel-=leg_fuel(s.site,s.to)
  s.phase="flight";s.until=now+maxi(12,ceili(distance_between(s.site,s.to)/float(HAULERS[id][2])))
  if id==R.SISKIN:siskin.departed(self,s)
  trade_office.flew(s.site,id)
 else:
  s.phase="queue";ports[str(s.site)].queue.append(id)

# Commercial haulers pay the receiving port for the berth and unloading.
# Keep one full tank at the local price in working capital. No charge on
# failed calls, claims, passenger service, tenders or captain deliveries.
static func handling_tariff(units:int) -> int:
 return (3+units)*Artel.SHIFT

func handling_due(cash:int,dest:int,units:int,limit:=-1) -> int:
 var spare:=maxi(0,cash-HAULER_TANK*int(ports[str(dest)].pump_price))
 var amount:=mini(spare,handling_tariff(units))
 return amount if limit<0 else mini(limit,amount)

func berth_share(cash:int,job:Dictionary) -> int:
 return handling_due(cash,job.dest,job.units,job.get("handling_limit",-1))

func pay_handling(s:Dictionary,job:Dictionary) -> int:
 var berth:Dictionary=ports[str(job.dest)]
 var handling:=berth_share(s.credits,job)
 s.credits-=handling
 berth.credits+=handling
 return handling

func finish_service(id:int,s:Dictionary) -> void:
 if s.phase!="service" or now<s.until or not jobs.has(s.job):return
 var queue:Array=ports[str(s.site)].queue
 if queue.is_empty() or queue.front()!=id:return
 if jobs[s.job].has("manifest") or jobs[s.job].has("lines") or jobs[s.job].has("facility"):
  Food.service(self,id)
  return
 _finish_service(id,s)
 # A transient refusal must not orphan a ship in the service phase.
 if s.phase!="service":queue.pop_front()

# Only the verified service path may move a labelled consignment.
func _finish_service(id:int,s:Dictionary) -> void:
 var j:Dictionary=jobs[s.job]
 if s.plan[0][0]=="collect":
  if not _collect_lot(j,id,s.site):return
 else:
  if not _settle_freight(j,id,s.site):return
  if id==R.SISKIN:siskin.received(self,j)
  s.runs+=1
  var handling:=pay_handling(s,j)
  keel.handling(self,j,handling)
  var text:="%s delivered %s to %s."%[R.CONTACTS[id].name,GOODS[j.good],R.CONTACTS[s.site].name]
  _report_with_copy(id,text,{"kind":"freight","ship":id,"site":s.site,"good":j.good,"paid":handling})
  jobs.erase(s.job);s.job=""
 s.plan.pop_front()
 next_step(id,s)

# A private presentation hint never enters news, the snapshot or the TV feed.
func _report_with_copy(id:int,message:String,facts:Dictionary) -> void:
 report(id,message)
 _bulletin_copy.remember(self,news.back(),facts)

func report(id:int,message:String) -> void:
 news.append({"at":now,"sector":R.CONTACTS[id].sector,"text":message})
 if news.size()>HISTORY:news.pop_front()

func expire_shifts() -> void:
 for site:String in duty.keys():
  if duty[site].until<=now:duty.erase(site)

func advance(dt:float,_observer:int) -> void:
 # Movement and raids sample the current second, not the time left in
 # a batched advance. Restore the fractional render offset afterwards.
 var elapsed:=fraction+maxf(dt,0)
 var seconds:=floori(elapsed)
 fraction=0.
 for _second in seconds:
  now+=1
  if not record.escapement.is_empty():record.Meridian.tick(record.escapement,now,passage)
  if now%Service.SHIFT==0:Service.release_offers(self)
  if not duty.is_empty():expire_shifts()
  Service.tick_public(self)
  Ticket.tick(self)
  company.tick(self)
  workshop.tick(self)
  transit.tick(self)
  if not record.clock_post.is_empty():record.Courier.tick(self)
  calls.expire(self)
  Connections.finish_due(self)
  if now%30==0:
   Connections.open(self)
   var archive_shift:=Vector2i.ZERO
   for site:int in PORTS:
    var goods:Array=PORTS[site]
    var port:Dictionary=ports[str(site)]
    if site==fuel_platform(site) and now%60==0:port.fuel=mini(DEPOT_CAPACITY,int(port.fuel)+Board.CANISTER)
    var recipe:=port_service(site)
    if not recipe.is_empty():
     var held:Dictionary={}
     for good:int in recipe.inputs:held[good]=reserved_exports(site,good)
     var relief:=duty.has(str(site))
     if not relief and site in Line.PORTS and port.batch_due<=now:
      var slots:=Yard.output_slots(port,MAX_STOCK,recipe)
      if (Yard.cast_ready(port,now) or (slots>0 and Yard.ready(port.stock,recipe,held))) and transit.employ(self,site):
       relief=true
       transit.stats(site).batches+=1
     var batches:int=port.batches
     var due:int=port.batch_due
     var cutter_due:bool=site==Cutter.YARD and due==now and Cutter.Refit.waiting(siskin.book)
     var spare:int=Cutter.Refit.spare(self,site) if cutter_due else 0
     var cast:bool=cutter_due and port.get("melt",{}).get("kind")=="assembling"
     var fitted:=site==Line.Channel.HOME and harbour_works.prepared(port,now,relief)
     Yard.tick(port,now,MAX_STOCK,recipe,relief or fitted,held)
     if fitted:harbour_works.started(port,now,due)
     trade_office.production(self,site,batches,due)
     if port.batches>batches:supply.finish(self,site,recipe.good,recipe["yield"])
     # Completion and the next start can happen on the same tick. Scrap
     # casting consumes provisions at the foundry, never ordinary samples.
     if port.batch_due>due and port.get("melt",{}).get("kind")!="assembling":
      var team:Dictionary=supply.workforce(self,site) if relief else {}
      for kind:int in recipe.inputs:supply.draw(site,kind,recipe.inputs[kind],now,team)
     if site==Line.Channel.HOME:keel.production(self,batches,due)
     if cutter_due and port.batches>batches:Cutter.Refit.finished(self,site,spare,cast)
     continue
    var stock:Array=port.stock
    if districts.has(site):
     if site==Connections.GARDEN or site==Connections.TOWN:
      Connections.shift(self,site)
     else:
      var prior_stock:int=stock[goods[1]]
      var prior_output:int=stock[goods[0]] if site==LindenSupply.HUB else 0
      life.shift(self,site,districts[site],stock,reserved_exports(site,goods[1]))
      if site==LindenSupply.HUB:
       archive_shift=Vector2i(prior_stock-stock[goods[1]],stock[goods[0]]-prior_output)
      strategic.after_shift(self,site,prior_stock)
     continue
    stock[goods[0]]=mini(MAX_STOCK,int(stock[goods[0]])+2)
    if int(stock[goods[1]])>reserved_exports(site,goods[1]):stock[goods[1]]-=1
   if now%300==0:life.convoy(self,cooperative)
   Connections.plan(self)
   post_jobs()
   if not linden_supply.has("shift") and now%int(districts[LindenSupply.HUB].period)==0:
    LindenSupply.observe(self,archive_shift.x,archive_shift.y)
  for id:int in carriers():
   var s:Dictionary=ships[str(id)]
   if id==R.SISKIN and siskin.advance(self,s):continue
   match s.phase:
    "idle":
     # Keep the staggered dispatch clock in every sector, including the visible one.
     if now>=s.until and (now+id)%5==0:
      # One chance on the real dispatch clock, even between production
      # turns. Food.dispatch itself calls assign_job with a fixed key.
      if R.CONTACTS[id].sector==R.CONTACTS[Relay.TOWN].sector:Connections.dispatch(self)
      if s.phase=="idle":assign_job(id,s)
    "fuel_stop":
     if now>=s.until:s.site=s.to;s.phase="idle"
    "flight":
     if id==R.HAULER and not s.raided and now>=pirate_quiet_until and jobs[s.job].phase=="aboard":
      if position(id).distance_to(R.contact_position(R.JACKAL,now))<520:
       s.raided=true;pirate_quiet_until=now+240
       _report_with_copy(id,"Ash Jackal hit the hauler's drive. Escort requested on approach.",{"kind":"strike"})
     if now<s.until:continue
     s.site=s.to;s.plan.pop_front()
     # A worn drive cuts out on approach. The freight stays aboard until serviced.
     if (s.raided or s.runs%5==2) and jobs[s.job].phase=="aboard":
      s.phase="distress";s.start=now
      _report_with_copy(id,"%s requests drive assistance near %s."%[R.CONTACTS[id].name,R.CONTACTS[s.site].name],{"kind":"distress","ship":id,"site":s.site})
     else:next_step(id,s)
  dispatch_rescue()
  Connections.crossing(self)
  # One commercial berth per site. Arrivals and releases run even outside the visible region.
  for site:int in PORTS:
   var port:Dictionary=ports[str(site)]
   if port.queue.is_empty() or Relay.serving(self,site):continue
   var id:int=port.queue.front()
   var s:Dictionary=ships[str(id)]
   if s.phase=="queue":
    s.phase="service";s.start=now
    s.until=now+DockRepair.service_time(port,jobs[s.job],SERVICE_TIME)
   elif now>=s.until:
    finish_service(id,s)
 fraction=elapsed-seconds

func dispatch_rescue() -> void:
 for region in RESPONDERS.size():
  var tender:Dictionary=tenders[str(RESPONDERS[region])]
  match tender.phase:
   "standby":
    var oldest:=now+1
    var patient:=-1
    for id:int in carriers():
     if id==R.SISKIN and not siskin.released() and not siskin.ready_for_tug(now):continue
     var s:Dictionary=ships[str(id)]
     if R.CONTACTS[id].sector==region and s.phase=="distress" and s.start<oldest:
      oldest=s.start;patient=id
    if patient>=0:
     tender.patient=patient
     dispatch_leg(tender,ships[str(patient)].site,"outbound")
     if patient==R.SISKIN and siskin.stranded():tender.until=now+10
    elif now%30==0:dispatch_fuel(region,tender)
   "supply":
    if now>=tender.until:
     var key:=str(int(tender.to))
     var order:Dictionary=jobs[key]
     if settle_freight(order,RESPONDERS[region],tender.to):
      tender.site=tender.to
      report(tender.site,"Service tender delivered %d fuel to %s."%[order.units*Board.CANISTER,R.CONTACTS[tender.site].name])
      jobs.erase(key);dispatch_leg(tender,R.GATE_CONTACT[region],"return")
   "outbound":
    if now>=tender.until:
     tender.site=tender.to;tender.phase="repair";tender.until=now+8
   "repair":
    if now>=tender.until:
     if ships[str(tender.patient)].phase=="distress" and ships[str(tender.patient)].site==tender.site:
      if tender.patient==R.SISKIN and not siskin.released():
       # Never remove the ship out from under a spacewalker.
       if not siskin.take_in_tow(self):continue
      else:rescue(tender.patient,false)
     tender.patient=-1;dispatch_leg(tender,R.GATE_CONTACT[region],"return")
     if region==0 and siskin.towing():tender.until=now+Cutter.TOW_TIME
   "return":
    if now>=tender.until:tender.site=tender.to;tender.phase="standby"

# The platform's service vessel can carry an unclaimed load. Reserve fuel for the
# return leg at departure as well, so an empty receiving pump can still be served.
func dispatch_fuel(region:int,tender:Dictionary) -> void:
 var source:int=R.GATE_CONTACT[region]
 var available:=pump_stock(source)
 var oldest:=now-SERVICE_DISPATCH_DELAY+1
 var order:Dictionary={}
 for candidate:Dictionary in jobs.values():
  if candidate.good!=Board.FUEL or candidate.phase!="open" or candidate.source!=source:continue
  if Reading.reading(self,candidate):continue
  if candidate.born<oldest and 2*leg_fuel(source,candidate.dest)<=available:
   order=candidate;oldest=candidate.born
 if order.is_empty():return
 var id:int=RESPONDERS[region]
 if not claim_freight(order,id):return
 var platform:Dictionary=ports[str(source)]
 if not Board.pick_up(order,id,source,platform,order.units):
  Board.release(order,id);return
 platform.fuel-=2*leg_fuel(source,order.dest)
 dispatch_leg(tender,order.dest,"supply")

func dispatch_leg(tender:Dictionary,site:int,phase:String) -> void:
 tender.to=site;tender.start=now;tender.phase=phase
 tender.until=now+maxi(6,ceili(distance_between(tender.site,site)/125.0))

func rescue(id:int,by_player:bool) -> bool:
 if id==R.SISKIN and not siskin.released():return false
 var s:Dictionary=ships.get(str(id),{})
 if s.get("phase")!="distress":return false
 if by_player:
  record.record("aid/"+str(id),s.start,"aid","engineer","drive/%d/%d"%[id,s.start],id,s.site,1,0,now,"Drive restarted")
 _report_with_copy(id,("%s restarted with captain's assistance." if by_player else "%s recovered by station service.")%R.CONTACTS[id].name,{"kind":"rescue","player":by_player,"ship":id})
 next_step(id,s)
 return true

func destination(id:int) -> int:
 var s:Dictionary=ships[str(id)]
 if s.phase in ["flight","fuel_stop"]:return s.to
 if jobs.has(s.job):
  var j:Dictionary=jobs[s.job]
  return j.dest if j.phase=="aboard" or s.site==j.source else j.source
 return s.site

func phase_of(id:int) -> String:
 return ships[str(id)].phase

func port_position(site:int,id:int) -> Vector3:
 # Separate holding positions above the commercial side, clear of the captain's pad.
 if holding.has(id):return R.contact_position(site,0)+holding[id]
 return R.contact_position(site,0)+Vector3(55+(id%3)*14,88+(id%4)*8,-35-(id%5)*9)

func vessel(id:int) -> Dictionary:
 return tenders[str(id)] if id in RESPONDERS else ships[str(id)]

func underway(id:int) -> bool:
 return vessel(id).phase in ["flight","fuel_stop","outbound","return","supply"]

func position(id:int,offset:float=0) -> Vector3:
 if id==R.SISKIN:return siskin.position(self,offset)
 if id==RESPONDERS[0] and siskin.met():
  var tug:=siskin.tender_position(self,id,offset)
  if tug.is_finite():return tug
 var s:Dictionary=vessel(id)
 return leg_position(id,s.site,s.to,1 if underway(id) else (2 if s.phase=="service" else 0),now+fraction+offset-s.start,s.until-s.start)

func leg_position(id:int,site:int,destination:int,phase:int,t:float,duration:float)->Vector3:
 var origin:=port_position(site,id)
 if phase==2:
  # Quick couplings shorten the hold, never the approach or withdrawal.
  var cycle:=duration if duration>=2.*APPROACH_TIME else float(SERVICE_TIME)
  var elapsed:=clampf(t,0,cycle)
  var travel:=minf(elapsed,cycle-elapsed)
  var cradle:=R.contact_position(site,0)+MOORING
  # Line up before settling vertically. Departure reverses the two strokes.
  # Both endpoints have zero speed so a queued successor can reuse the berth.
  var position:=origin.lerp(cradle,smoothstep(0.,APPROACH_TIME*.68,travel))
  position.y=lerpf(origin.y,cradle.y,smoothstep(APPROACH_TIME*.31,APPROACH_TIME,travel))
  return position
 if phase!=1:return origin
 var progress:=clampf(t/maxf(1,duration),0,1)
 var finish:=port_position(destination,id)
 return origin.lerp(finish,smoothstep(0,1,progress))+Vector3.UP*110*sin(PI*progress)

func transmission(id:int) -> String:
 if id==R.SISKIN and not siskin.released():return siskin.transmission()
 if id in RESPONDERS:
  var tender:Dictionary=vessel(id)
  if tender.phase=="supply":return "Fuel delivery · "+R.CONTACTS[tender.to].name
  if tender.patient>=0:return "Assisting "+R.CONTACTS[tender.patient].name+" · "+R.CONTACTS[tender.to].name
  return "Station rescue · "+str(tender.phase).capitalize()
 var s:Dictionary=ships[str(id)]
 var status:String={"idle":"Standing by","fuel_stop":"Flying to refuel","flight":"Under way","queue":"Waiting for berth","service":"Cargo transfer","distress":"Drive offline"}[s.phase]
 var load_text:="" if not jobs.has(s.job) else " · "+str(GOODS[jobs[s.job].good])
 if s.raided and s.phase=="flight":status="Drive damaged"
 return status+load_text+" · "+R.CONTACTS[destination(id)].name+" · Fuel %d/%d"%[s.fuel,HAULER_TANK]

func bulletin(sector:int) -> String:
 var lines:=PackedStringArray()
 for i in range(news.size()-1,-1,-1):
  if news[i].sector==sector:
   lines.append(_bulletin_copy.display(self,news[i]))
   if lines.size()==3:break
 if lines.is_empty():lines.append("No recent arrivals.")
 return "\n".join(lines)

# The existing rescue log already records the Lark party. Deriving its seats
# here keeps old campaigns valid and makes boarding/disembarkation atomic.
var seat_limit:=Deck.SEATS

func lark_phase()->String:
 return replays.get(Replay.LARK,{}).get("phase",rescue_story)

func cat_phase()->String:
 return replays.get(Replay.CAT,{}).get("phase",cat_story)

func passengers() -> int:
 var count:=Deck.LARK_CREW if lark_phase()=="aboard" else 0
 for party:Dictionary in guest_parties.values():count+=int(party.seats)
 return count

# The lounge may preview one additional party. Use the same sort order and
# residents as the cabin without putting a booking into the campaign.
func travellers(proposed:Dictionary={}) -> Array[Dictionary]:
 var roster:Array[Dictionary]=[]
 if lark_phase()=="aboard":
  roster.append({"id":"lark/0","label":"Lark engineer","model":"Casual_Female"})
  roster.append({"id":"lark/1","label":"Lark crewmate","model":"OldClassy_Male"})
 var parties:=guest_parties.keys()
 if not proposed.is_empty() and not guest_parties.has(proposed.id):parties.append(proposed.id)
 parties.sort()
 for party:String in parties:
  var group:Dictionary=guest_parties.get(party,proposed)
  for i in int(group.seats):
   if party==Cutter.PARTY:roster.append(siskin.member(i))
   else:roster.append(Ticket.passenger() if party==Ticket.PARTY else Service.member(party,group.title,i))
 return roster

func embark_party(id:String,title:String,seats:int) -> bool:
 if id.is_empty() or id.length()>64 or id=="lark" or guest_parties.has(id):return false
 if title.strip_edges().is_empty() or title.length()>80 or seats<1 or seats>seat_limit-passengers():return false
 guest_parties[id]={"title":title,"seats":seats}
 return true

func disembark_party(id:String) -> bool:
 if not guest_parties.has(id):return false
 var ticket:Dictionary=guest_parties[id].get("ticket",{})
 if ticket.has("tier") and ticket.has("fare"):return false
 if ticket.has("fare"):ports[str(int(ticket.dest))].credits+=int(ticket.fare)
 for i in int(guest_parties[id].seats):eaten.erase("%s/%d"%[id,i])
 return guest_parties.erase(id)

func snapshot() -> Dictionary:
 var meals:Dictionary={}
 for person in travellers():
  if eaten.has(person.id):meals[person.id]=true
 var result:={"schema":10,"corridor":corridor,"company":company.book,"transit":transit.snapshot(),"record":record.snapshot(),"life":life.snapshot(),"heard":calls.snapshot(),"radio_link":calls.download.snapshot() if calls.download else {},"orbital":orbital.save(),"fare_offers":fare_offers,"duty":duty,"captain_credits":captain_credits,"bank_inflow":bank_inflow,"pending_debit":pending_debit,"passage":passage,"pier_freight":pier_freight,"commuters":commuters,"expedition":expedition,"eaten":meals,"departures":departures,"deliveries":deliveries,"freight_receipts":freight_receipts,"supply_lots":supply.lots.values(),"guest_parties":guest_parties,"survey":survey.save(),"now":now,"fraction":fraction,"ports":ports,"ships":ships,"jobs":jobs,"news":news,"tenders":tenders,"quiet_until":pirate_quiet_until,"rescue_story":rescue_story,"cat_story":cat_story,"replays":replays,"beacons":beacons,"lumi":lumi,"lumi_market":lumi_market}.duplicate(true)
 if not authority.book.is_empty():result.transport_fund=authority.book.duplicate()
 var readings:=carrier_log.snapshot()
 if not readings.is_empty():result.carrier_readings=readings
 var loan_book:=finance.snapshot()
 if not loan_book.is_empty():result.finance=loan_book
 if not linden_supply.is_empty():result.linden_supply=linden_supply.duplicate(true)
 var dock:=keel.snapshot()
 if not dock.is_empty():result.keel_book=dock
 var launches:=launch_account()
 if not launches.is_empty():
  result.schema=11
  result.launch_fund=launches
 var cover:=strategic.snapshot()
 if not cover.is_empty():result.strategic=cover
 var consignment:=trade_office.snapshot()
 if not consignment.is_empty():result.trade_office=consignment
 var equipment:=harbour_works.snapshot()
 if not equipment.is_empty():result.harbour_works=equipment
 if siskin.met():result.siskin=siskin.book.duplicate(true)
 if not workshop.book.is_empty():result.workshop=workshop.book.duplicate(true)
 return result

# The captain and NPCs claim the same finite supply. A freight lot is held for the
# destination inside the local campaign, separate from the account's personal inventory.
const CAPTAIN:=-2
func cargo_contract() -> String:
 for key:String in jobs:
  if jobs[key].owner==CAPTAIN:return key
 return ""

# Both lower decks read this. An NPC flight, a packing slip or goods
# still waiting at the pier must never put a crate on the captain's ship.
func consignment_aboard() -> bool:
 return manifest()!="" or trade_office.aboard() or workshop.aboard() or company.aboard()

func manifest() -> String:
 var key:=cargo_contract()
 return key if key!="" and jobs[key].phase=="aboard" else ""

func claim_freight(job:Dictionary,carrier:int,at:=-1) -> bool:
 if carrier==CAPTAIN and (trade_office.aboard() or workshop.aboard()):return false
 if not is_same(jobs.get(str(job.dest)),job):return false
 if carrier==CAPTAIN and (not devices.online() or not Forwarding.available(self,job.source,at)):return false
 if job.has("manifest") or (job.has("lines") and carrier not in FLEET):return false
 if available_credits(job.dest,true)<purchase_total(job):return false
 if carrier!=CAPTAIN:return Board.accept(job,carrier)
 if cargo_contract()!="":return false
 var offer:=captain_quote(job,at)
 if not offer.funded or not Board.accept(job,carrier):return false
 # A single personal contract holds the supplementary amount in the
 # authority's cash balance until delivery. Cancellation simply unholds it.
 job.hire=Haul.lock(job,offer,now)
 _running_hire=job.hire
 return true

func collect_lot(job:Dictionary,carrier:int,site:int) -> bool:
 if job.has("manifest") or job.has("lines"):return false
 return _collect_lot(job,carrier,site)

func _collect_lot(job:Dictionary,carrier:int,site:int) -> bool:
 if not is_same(jobs.get(str(job.dest)),job) or job.source!=site:return false
 if available_credits(job.dest,true)<purchase_total(job):return false
 if carrier==CAPTAIN and (trade_office.aboard() or workshop.aboard() or not devices.online()):return false
 if job.good==Food.FOOD and reserved_exports(site,Food.FOOD)>ports[str(site)].stock[Food.FOOD]:return false
 if not Board.pick_up(job,carrier,site,ports[str(site)],job.units):return false
 supply.draw(site,job.good,job.units)
 if site==Line.Channel.HOME:keel.withdraw(self,job)
 return true

func settle_freight(job:Dictionary,carrier:int,site:int,hull:=Fleet.HOME) -> bool:
 if job.has("manifest") or job.has("lines"):return false
 return _settle_freight(job,carrier,site,hull)

func _settle_freight(job:Dictionary,carrier:int,site:int,hull:=Fleet.HOME) -> bool:
 if not is_same(jobs.get(str(site)),job):return false
 if job.good==Food.FOOD and not job.has("lines") and workshop_incoming(site,Food.FOOD)>0 and stock_room(site,Food.FOOD)<0:return false
 var buyer:Dictionary=ports[str(job.dest)]
 var total:=purchase_total(job)
 var support:=int(job.get("hire",{}).get("support",0))
 if job.get("hire",{}).get("v")==Haul.YARD_HIRE:
  if carrier!=CAPTAIN or not is_same(_running_hire,job.hire) or not Haul.valid(job,now,CAPTAIN):return false
 if support>0 and (carrier!=CAPTAIN or authority.freight!=support or not is_same(_running_hire,job.hire) or not authority.covers(0)):return false
 if available_credits(site,true)<total or not Board.deliver(job,carrier,site,buyer,job.units):return false
 if job.good==Board.FUEL:buyer.pump_price=ceili(float(total)/(job.units*Board.CANISTER))
 buyer.credits-=total
 ports[str(job.source)].credits+=int(job.goods_value)
 if carrier in RESPONDERS:ports[str(job.source)].credits+=int(job.fee)
 elif carrier==CAPTAIN:
  # Board.deliver has now consumed the one claim validated above.
  _running_hire={}
  authority.spend(support)
  captain_credits+=captain_fee(job)
 else:ships[str(carrier)].credits+=int(job.fee)
 Continuity.on_sale(self,job)
 Connections.received(self,job,carrier,hull if carrier==CAPTAIN else "")
 keel.freight(self,job)
 freight_receipts.append({"source":job.source,"dest":site,"good":job.good,"units":job.units,"carrier":carrier,"at":now})
 if freight_receipts.size()>RECEIPT_LIMIT:freight_receipts.pop_front()
 return true

func reserve_freight(key:String,site:int,advert:String) -> bool:
 if not jobs.has(key) or cargo_contract()!="":return false
 var job:Dictionary=jobs[key]
 if site not in [job.dest,job.source] or advert!=Board.freight_id(job):return false
 return claim_freight(job,CAPTAIN,site)

func release_freight(key:String,advert:String) -> bool:
 if not jobs.has(key) or advert!=Board.freight_id(jobs[key]):return false
 if not Board.release(jobs[key],CAPTAIN):return false
 jobs[key].erase("hire")
 _running_hire={}
 if siskin.met():Cutter.Refit.changed(self,jobs[key],{},true)
 return true

func load_freight(key:String,site:int) -> bool:
 if not jobs.has(key):return false
 var job:Dictionary=jobs[key]
 if job.source!=site or job.has("manifest") or job.has("lines"):return false
 var port:Dictionary=ports[str(site)]
 if Board.quantity(port,job.good)<job.units:return false
 var direct:bool=job.phase=="open"
 if direct and not reserve_freight(key,site,Board.freight_id(job)):return false
 if collect_lot(job,CAPTAIN,site):return true
 if direct:release_freight(key,Board.freight_id(job))
 return false

func unload_freight(key:String,site:int,hull:=Fleet.HOME,reserve_cr:=-1,excluded_cr:=0) -> bool:
 if not jobs.has(key) or not ports.has(str(site)):return false
 var job:Dictionary=jobs[key]
 if not settle_freight(job,CAPTAIN,site,hull):return false
 record_delivery(Board.freight_id(job),"freight",job.source,site,job.units,"Delivered",captain_fee(job))
 deliveries.back().goods_value=job.goods_value
 if job.has("hire"):
  deliveries.back().statement=Haul.receipt(job.hire,now,captain_credits)
  finance.withhold(self,deliveries.back(),reserve_cr,excluded_cr)
 var facts:={"kind":"unload","site":site,"good":job.good}
 var message:=supply.arrival_note(self,job,facts)
 _report_with_copy(site,message,facts)
 jobs.erase(key)
 return true

const LOG_SIZE:=24
var deliveries:Array=[]
var freight_receipts:Array=[]
const RECEIPT_LIMIT:=16
func record_delivery(id:String,family:String,source:int,dest:int,units:int,outcome:String,paid:=0) -> void:
 deliveries.append({"id":id,"family":family,"source":source,"dest":dest,"units":units,"outcome":outcome,"at":now})
 if paid>0:deliveries.back().paid=paid
 record.delivery(deliveries.back())
 if deliveries.size()>LOG_SIZE:deliveries.pop_front()

static func whole(value:Variant,low:int,high:int) -> bool:
 return (value is int or value is float) and value>=low and value<=high and value==int(value)

static func valid_site(value:Variant) -> bool:
 return whole(value,0,R.CONTACTS.size()-1) and PORTS.has(int(value))

static func upgrade_save(value:Variant) -> Dictionary:
 if not value is Dictionary:return {}
 if value.get("schema")==10 or value.get("schema")==11:return value
 if value.has("launch_fund"):return {}
 if value.get("schema")==9:return add_fares(value.duplicate(true))
 if value.get("schema")==8:return add_duty_roster(value.duplicate(true))
 if value.get("schema")==7:return add_service_shifts(value.duplicate(true))
 if value.get("schema")==6:return add_pump_prices(value.duplicate(true))
 if value.get("schema")==5:return add_fuel_to_legacy(value.duplicate(true))
 if value.get("schema")==4:
  # Honour every outstanding freight-only agreement, including cargo already aboard.
  var previous:Dictionary=value.duplicate(true)
  if not previous.get("jobs") is Dictionary:return {}
  for order in previous.jobs.values():
   if not order is Dictionary:return {}
   order.goods_value=0
  return add_fuel_to_legacy(previous)
 if value.get("schema")!=1 and value.get("schema")!=2 and value.get("schema")!=3:return {}
 # Version one ended at contact 32. Extend only those three registries. Leave every
 # existing contract, queue and in-flight leg intact; valid_save checks the result.
 var expanded:Dictionary=value.duplicate(true)
 if expanded.schema==1:
  var fresh:=new()
  for group in ["ports","ships","tenders"]:
   if not expanded.get(group) is Dictionary:return {}
   for key:String in fresh.get(group):
    if int(key)<R.SOUNDING:continue
    if expanded[group].has(key):return {}
    expanded[group][key]=fresh.get(group)[key]
  expanded.survey=fresh.survey.save()
 if not expanded.get("ports") is Dictionary or not expanded.get("jobs") is Dictionary:return {}
 if not expanded.get("ships") is Dictionary:return {}
 for site:int in PORTS:
  var port:Variant=expanded.ports.get(str(site))
  if not port is Dictionary:return {}
  port.credits=STATION_FLOAT
  if expanded.schema<3 and is_yard(site):
   port.batch_due=0;port.batches=0
 for ship in expanded.ships.values():
  if not ship is Dictionary:return {}
  ship.credits=0
 for job in expanded.jobs.values():
  if not job is Dictionary or not valid_site(job.get("source")) or not valid_site(job.get("dest")):return {}
  if expanded.schema<3:job.units=LOT
  if not whole(job.get("units"),1,LOT):return {}
  var distance:float=R.CONTACTS[int(job.source)].p.distance_to(R.CONTACTS[int(job.dest)].p)
  job.fee=freight_quote(int(job.units),distance)
  job.goods_value=0
 expanded.captain_credits=0
 return add_fuel_to_legacy(expanded)

# Existing jobs finish on their original terms. No retrospective debit for a leg in flight.
static func add_fuel_to_legacy(expanded:Dictionary) -> Dictionary:
 if not expanded.get("ports") is Dictionary or not expanded.get("ships") is Dictionary:return {}
 for depot in expanded.ports.values():
  if not depot is Dictionary:return {}
  depot.fuel=DEPOT_CAPACITY
 for carrier in expanded.ships.values():
  if not carrier is Dictionary:return {}
  carrier.fuel=HAULER_TANK
 return add_pump_prices(expanded)

static func add_pump_prices(expanded:Dictionary) -> Dictionary:
 if not expanded.get("ports") is Dictionary:return {}
 for port in expanded.ports.values():
  if not port is Dictionary:return {}
  port.pump_price=PUMP_PRICE
 return add_service_shifts(expanded)

static func add_service_shifts(expanded:Dictionary) -> Dictionary:
 if not expanded.get("ports") is Dictionary:return {}
 for site:int in PORTS:
  if is_yard(site) or port_service(site).is_empty():continue
  var port:Variant=expanded.ports.get(str(site))
  if not port is Dictionary:return {}
  port.batch_due=0;port.batches=0
 return add_duty_roster(expanded)

static func add_duty_roster(expanded:Dictionary) -> Dictionary:
 expanded.duty={}
 return add_fares(expanded)

static func add_fares(expanded:Dictionary) -> Dictionary:
 expanded.fare_offers={};expanded.schema=10
 return expanded

const PaymentV2=preload("port_pay/protocol.gd")
const DebitSplit=preload("port_pay/settlement.gd")
const PortShift=preload("port_pay/shift.gd")
const DockRepair=preload("port_pay/dock_repair.gd")

static func valid_debit(order:Variant) -> bool:
 if not order is Dictionary:return false
 if order.is_empty():return true
 if PaymentV2.tagged(order):return PaymentV2.valid_order(order)
 if order.get("purpose")==ArmoryPayment.KIND:return ArmoryPayment.valid_debit(order)
 if not valid_site(order.get("site")) or not whole(order.get("dest"),-1,R.CONTACTS.size()-1):return false
 var priced:bool=order.has("service_quote")
 var yard:bool=order.get("purpose") in YardParts.KITS or order.get("purpose") in Fleet.SELLABLE
 if DebitSplit.escrow(order)<0:return false
 if order.has("split_v") and order.model not in Fleet.MODELS:return false
 if yard:
  if priced or order.dest!=-1 or not YardParts.Rates.matches_debit_price(order):return false
 elif order.has("yard_quote") or not whole(order.get("price"),1,WorkshopBill.LIMIT if priced else 500):return false
 if not whole(order.get("amount"),1,int(order.price)):return false
 if priced:
  if order.get("purpose") not in WorkshopBill.KINDS or order.dest!=-1:return false
  if not WorkshopBill.valid(order.service_quote,order.purpose,int(order.price)):return false
  if order.service_quote.model not in Fleet.MODELS:return false
 if not whole(order.get("cursor"),0,9007199254740991):return false
 if not order.get("pilot") is String or order.pilot.is_empty():return false
 if not order.get("operation_id") is String or order.operation_id.length()!=32 or not order.operation_id.is_valid_hex_number():return false
 return order.get("purpose") in ["ticket","service","fuel","repair","rearm"] or order.get("purpose") in YardParts.KITS or order.get("purpose") in Fleet.SELLABLE

static func valid_save(v:Variant) -> bool:
 return _verify(v,{})

# Never decode optional books on a live world or in the source snapshot.
# Keep the verified dictionaries for restore, including their integer IDs.
static func _verify(v:Variant,verified:Dictionary) -> bool:
 if not v is Dictionary or (v.get("schema")!=10 and v.get("schema")!=11) or not whole(v.get("now"),0,2147483647):return false
 if not Strategic.valid(v,districts):return false
 if (v.schema==11)!=v.has("launch_fund"):return false
 if not preload("beacon_lore.gd").valid(v.get("beacons",{})):return false
 if v.has("life") and not Life.valid(v.life,PORTS,int(v.now)):return false
 if not whole(v.get("bank_inflow",0),0,2147483647):return false
 if not valid_debit(v.get("pending_debit",{})):return false
 var council:=Haul.Fund.balance(v.get("transport_fund",{}))
 var lender:=Finance.balance(v.get("finance",{}))
 if council<0 or lender<0:return false
 var supply:=PORTS.size()*STATION_FLOAT+int(v.get("bank_inflow",0))+Haul.Fund.CAPITAL+Finance.CAPITAL
 var launches:=0
 if v.schema==11:
  launches=LaunchCash.money(v.launch_fund,v.now)
  if launches<0:return false
  supply+=LaunchCash.CAPITAL
 if not whole(v.get("captain_credits"),0,supply):return false
 if not Line.valid(v.get("passage",{}),int(v.now)):return false
 var plan:Variant=v.get("corridor","")
 if not plan is String or (plan!="" and plan not in Line.PLANS):return false
 if v.get("passage",{}).get("plan",plan)!=plan:return false
 if not Exchange.valid(v.get("transit",{}),int(v.now),plan,PORTS,districts):return false
 var shop:Variant=v.get("company",{})
 if not Artel.valid(shop,int(v.now),PORTS,districts,GOODS_BASE_PRICE):return false
 var order:Dictionary=shop.get("order",{})
 for bill:Dictionary in [order,shop.get("receipt",{})]:
  if not bill.is_empty() and bill.pay!=company_fee(int(shop.home),int(bill.dest),int(bill.units)):return false
 var balances:=council+lender+int(v.captain_credits)+Line.escrow(v.get("passage",{}))+int(shop.get("cash",0))+int(order.get("pay",0))
 var held_debit:=DebitSplit.escrow(v.get("pending_debit",{}))
 if held_debit<0:return false
 balances+=held_debit
 var fare_ticket:Dictionary=v.get("passage",{})
 if fare_ticket.has("payment"):
  var original:Variant=fare_ticket.payment
  if not original is Dictionary or original.is_empty() or not valid_debit(original):return false
  if PaymentV2.tagged(original):
   if not PaymentV2.valid_ticket(fare_ticket,int(v.now)):return false
   balances-=PaymentV2.external_hold(fare_ticket)
  else:
   if original.get("purpose")!="ticket" or original.get("refund",false) or not original.has("split_v"):return false
   if original.site!=fare_ticket.home or int(original.dest) not in [-1,int(fare_ticket.get("dest",-1))]:return false
   if fare_ticket.phase=="booked" and Line.escrow(fare_ticket)!=original.price:return false
   if original.amount>v.get("bank_inflow",0) or original.operation_id==v.get("pending_debit",{}).get("operation_id"):return false
 var outside:Variant=v.get("workshop",{})
 if not Artel.valid(outside,int(v.now),PORTS,districts,GOODS_BASE_PRICE,true):return false
 if not Workshop.valid_clients(outside,int(v.now),PORTS,districts):return false
 balances+=Artel.income_escrow(shop)+Artel.income_escrow(outside)
 if not outside.is_empty():
  for bill:Dictionary in [outside.order,outside.get("receipt",{})]:
   if bill.is_empty():continue
   var start:=int(outside.home)
   var end:=int(bill.dest)
   if bill.pay!=company_fee(start,end,int(bill.units)):return false
   if bill.get("delegated",true)==false and bill.expenses.delivery!=freight_quote(int(bill.units),R.CONTACTS[start].p.distance_to(R.CONTACTS[end].p)):return false
  if outside.order.get("stage")=="aboard" and order.get("stage")=="aboard":return false
  balances+=int(outside.cash)+int(outside.order.get("pay",0))
 var pier:=preload("frontier_freight.gd").escrow(v.get("pier_freight",{}),int(v.now))
 if pier<0:return false
 balances+=pier+launches
 var survey_hold:=Survey.new().escrow(v.get("survey"))
 if survey_hold<0:return false
 balances+=survey_hold
 # JSON from existing homes may round the remainder up to one second.
 # advance() carries that second into the simulation on its next tick.
 if typeof(v.get("fraction")) not in [TYPE_INT,TYPE_FLOAT] or not (v.fraction>=0 and v.fraction<=1):return false
 if typeof(v.get("lumi",false))!=TYPE_BOOL:return false
 if not preload("res://scripts/lumi_exchange.gd").valid(v.get("lumi_market",{}),int(v.now)):return false
 if v.get("rescue_story") not in Rescue.STATES or v.get("cat_story") not in Cat.STATES:return false
 var parties:Variant=v.get("guest_parties",{})
 if not parties is Dictionary or parties.size()>Deck.SEATS:return false
 if v.has("record") and not Record.valid(v.record,int(v.now)):return false
 var reserved:=Replay.escrow(v)
 if reserved<0:return false
 balances+=reserved
 if not Ticket.valid(v,parties):return false
 var roster:=HAULERS if v.has("siskin") else FLEET
 if v.has("siskin") and not v.siskin is Dictionary:return false
 if not Calls.valid(v.get("heard",{}),int(v.now)):return false
 if not Calls.valid_link(v.get("radio_link",{}),int(v.now),FLEET,v.get("heard",{}),v.get("siskin",{})):return false
 var escrow:=Orders.escrow(v.get("orbital",{}),int(v.now),parties)
 if escrow<0:return false
 balances+=escrow
 var field:Variant=v.get("expedition",{})
 if not Trip.valid(field,int(v.now),parties,v.get("passage",{})):return false
 if field.get("prior",{}).get("plan",plan)!=plan:return false
 balances+=Trip.grant(field)+Line.escrow(field.get("prior",{}))
 var receipts:Variant=v.get("freight_receipts",[])
 if not receipts is Array or receipts.size()>RECEIPT_LIMIT:return false
 for r in receipts:
  if not r is Dictionary or r.size()!=6 or not valid_site(r.get("source")) or not valid_site(r.get("dest")) or r.source==r.dest:return false
  if not whole(r.get("at"),0,v.now) or not whole(r.get("good"),0,Board.FUEL) or not whole(r.get("units"),1,LOT):return false
  if not whole(r.get("carrier"),CAPTAIN,R.CONTACTS.size()-1):return false
  if int(r.carrier)!=CAPTAIN and int(r.carrier) not in roster and int(r.carrier) not in RESPONDERS:return false
 var log_rows:Variant=v.get("deliveries",[])
 if not log_rows is Array or log_rows.size()>LOG_SIZE:return false
 var ids:Dictionary={}
 for entry in log_rows:
  if not entry is Dictionary or not entry.get("id") is String or entry.id.length()>64 or entry.id.is_empty() or ids.has(entry.id):return false
  if not valid_site(entry.get("source")) or not valid_site(entry.get("dest")) or entry.source==entry.dest:return false
  if not whole(entry.get("at"),0,v.now) or not whole(entry.get("units"),1,maxi(Deck.SEATS,LOT)):return false
  if entry.get("family")=="freight":
   if entry.get("outcome")!="Delivered" or not Haul.valid_receipt(entry,supply):return false
   if entry.has("goods_value") and (not entry.has("paid") or not whole(entry.goods_value,0,supply)):return false
  elif entry.get("family")!="passengers" or entry.get("outcome") not in ["on time","late"]:return false
  if entry.has("paid") and not whole(entry.paid,1,supply):return false
  ids[entry.id]=true
 if not Finance.valid_region(v):return false
 var departures_log:Variant=v.get("departures",{})
 if not departures_log is Dictionary or departures_log.size()>R.BERTH_CONTACT.size():return false
 var current_slot:=floori(float(v.now)/Service.SHIFT)
 for origin in departures_log:
  if not origin is String or str(int(origin))!=origin or not Service.station(int(origin)):return false
  if not whole(departures_log[origin],0,current_slot):return false
 var assigned:Variant=v.get("duty")
 if not assigned is Dictionary or assigned.size()>PORTS.size():return false
 var shifts:Dictionary={}
 for site in assigned:
  var team:Variant=assigned[site]
  if not site is String or not team is Dictionary or not valid_site(team.get("origin")):return false
  if not whole(team.get("slot"),0,current_slot) or not whole(team.get("until"),int(v.now)+1,int(v.now)+Service.SHIFT):return false
  var run:=Service.departure(int(team.origin),int(team.slot)*Service.SHIFT)
  if run.is_empty() or site!=str(int(run.dest)) or port_service(run.dest).is_empty() or run.seats!=team.get("seats"):return false
  if departures_log.get(str(int(team.origin)),-1)<team.slot:return false
  shifts[site]=true
 var crew:Variant=v.get("commuters",{})
 if not crew is Dictionary:return false
 if not crew.is_empty():
  if not whole(crew.get("leg"),0,int(v.now)/Line.LEG) or not whole(crew.get("slot"),0,current_slot):return false
  var ferry:=Line.service(int(crew.leg)*Line.LEG)
  var run:=Service.departure(ferry.origin,int(crew.slot)*Service.SHIFT)
  if run.is_empty() or run.dest!=ferry.dest or ferry.origin!=crew.get("origin") or ferry.dest!=crew.get("dest") or run.seats!=crew.get("seats"):return false
  if int(ferry.leave/Service.SHIFT)!=crew.slot or int(v.now)<ferry.leave or int(v.now)>=ferry.arrive or run.seats>Line.CAPACITY-1-ferry.riders:return false
  if port_service(ferry.dest).is_empty() or shifts.has(str(int(ferry.dest))) or departures_log.get(str(int(ferry.origin)),-1)!=crew.slot:return false
  shifts[str(int(ferry.dest))]=true
 var held:=Service.valid_offers(v,shifts)
 if held<0:return false
 balances+=held
 var rescued:bool=v.get("replays",{}).get(Replay.LARK,{}).get("phase",v.rescue_story)=="aboard"
 var occupied:=Deck.LARK_CREW if rescued else 0
 for id in parties:
  var party:Variant=parties[id]
  if not id is String or id.is_empty() or id.length()>64 or id=="lark" or not party is Dictionary:return false
  if not party.get("title") is String or party.title.strip_edges().is_empty() or party.title.length()>80:return false
  if not whole(party.get("seats"),1,Deck.SEATS):return false
  if party.has("ticket"):
   var ticket:Variant=party.ticket
   if not ticket is Dictionary:return false
   for key in ["origin","dest"]:
    if not whole(ticket.get(key),0,R.CONTACTS.size()-1) or not Service.station(int(ticket[key])):return false
   if ticket.origin==ticket.dest or not whole(ticket.get("slot"),0,current_slot):return false
   if departures_log.get(str(int(ticket.origin)),-1)<ticket.slot or id!="line-%d-%d"%[ticket.origin,ticket.slot]:return false
   if ticket.has("fare"):
    var booked:=Service.departure(int(ticket.origin),int(ticket.slot)*Service.SHIFT)
    if booked.is_empty() or booked.dest!=ticket.dest or booked.seats!=party.seats:return false
    if not Service.valid_ticket(ticket,booked,int(v.now)):return false
    balances+=int(ticket.fare)
   elif ticket.has("tier"):return false
   if not ticket.get("shift",false) is bool:return false
   if ticket.get("shift",false):
    var site:=str(int(ticket.dest))
    if shifts.has(site) or port_service(int(ticket.dest)).is_empty():return false
    var run:=Service.departure(int(ticket.origin),int(ticket.slot)*Service.SHIFT)
    if run.is_empty() or run.dest!=ticket.dest or run.seats!=party.seats:return false
    shifts[site]=true
   if not whole(ticket.get("due"),int(ticket.slot)*Service.SHIFT,2147483647):return false
  occupied+=int(party.seats)
 if occupied>Deck.SEATS:return false
 var meals:Variant=v.get("eaten",{})
 if not meals is Dictionary or meals.size()>occupied:return false
 for id in meals:
  if not id is String or not meals[id] is bool or not meals[id] or "/" not in id:return false
  var group:String=id.left(id.rfind("/"))
  var places:int=Deck.LARK_CREW if group=="lark" and rescued else int(parties.get(group,{}).get("seats",0))
  var suffix:String=id.get_file()
  if not suffix.is_valid_int() or int(suffix)<0 or int(suffix)>=places or str(int(suffix))!=suffix:return false
 for key in ["ships","jobs","ports","tenders"]:
  if not v.get(key) is Dictionary:return false
 if v.ships.size()!=roster.size() or v.ports.size()!=PORTS.size() or v.jobs.size()>PORTS.size():return false
 if not v.get("news") is Array or v.news.size()>HISTORY:return false
 for n in v.news:
  if not n is Dictionary or not whole(n.get("at"),0,v.now) or not whole(n.get("sector"),0,R.NAMES.size()-1) or not n.get("text") is String or n.text.length()>160:return false
 var queued:Dictionary={}
 var extra:=false
 var yard_order:=-1
 for site:int in PORTS:
  var port:Variant=v.ports.get(str(site))
  if not port is Dictionary or not port.get("stock") is Array or port.stock.size()!=Board.FUEL or not port.get("queue") is Array:return false
  if not PortShift.valid(port,site,int(v.now)) or not DockRepair.valid(port,site,int(v.now)):return false
  for ledger_key:String in Connections.PORT_FIELDS:
   if port.has(ledger_key):extra=true
  if not whole(port.get("fuel"),0,DEPOT_CAPACITY):return false
  if not whole(port.get("pump_price"),1,supply):return false
  if not whole(port.get("credits"),0,supply):return false
  if port.has("freight_wait"):
   var wait:Variant=port.freight_wait
   if not wait is Dictionary or wait.size()!=3 or v.jobs.has(str(site)):return false
   if not whole(wait.get("since"),0,int(v.now)-Service.SHIFT) or wait.get("reason") not in FreightReview.REASONS:return false
   if not whole(wait.get("good"),0,Board.FUEL-1) or not port_service(site).get("inputs",{PORTS[site][1]:1}).has(int(wait.good)):return false
  balances+=int(port.credits)
  for units in port.stock:
   if not whole(units,0,MAX_STOCK+LOT):return false
  var recipe:=port_service(site)
  if port.has("deferred_margin"):
   var marker:Variant=port.deferred_margin
   if not marker is Dictionary or marker.size()!=2:return false
   if not whole(marker.get("since"),0,int(v.now)-Service.SHIFT):return false
   if not whole(marker.get("good"),0,Board.FUEL-1) or recipe.is_empty() or recipe.inputs.size()<2:return false
   if not recipe.inputs.has(int(marker.good)):return false
  if port.has("melt"):
   var cast:Variant=port.melt
   if not is_yard(site) or not cast is Dictionary or cast.size()!=2:return false
   if cast.get("kind") not in ["spare","parts","assembling"] or not whole(cast.get("due"),Yard.MELT_TIME,int(v.now)+Yard.MELT_TIME):return false
   if cast.kind=="assembling" and (cast.due>v.now or not port.get("batch_due")):return false
   if cast.kind=="parts":
    var slots:=1+int(port.get("batch_due",0)!=0)
    if int(port.stock[recipe.good])+slots*int(recipe["yield"])>MAX_STOCK:return false
  if not recipe.is_empty():
   var due:Variant=port.get("batch_due")
   if not whole(due,0,int(v.now)+int(recipe.cycle)) or not whole(port.get("batches"),0,v.now):return false
   if due!=0 and (due<=v.now or int(due)%30!=0 or not Yard.has_space(port.stock,MAX_STOCK,recipe)):return false
  for id in port.queue:
   if not whole(id,0,99) or not roster.has(int(id)) or queued.has(int(id)):return false
   queued[int(id)]=site
 if v.tenders.size()!=RESPONDERS.size() or not whole(v.get("quiet_until"),0,int(v.now)+300):return false
 for region in RESPONDERS.size():
  var t:Variant=v.tenders.get(str(RESPONDERS[region]))
  if not t is Dictionary or not valid_site(t.get("site")) or not valid_site(t.get("to")):return false
  if R.CONTACTS[int(t.site)].sector!=region or R.CONTACTS[int(t.to)].sector!=region:return false
  if t.get("phase") not in ["standby","outbound","repair","return","supply"] or not whole(t.get("start"),0,v.now) or not whole(t.get("until"),0,int(v.now)+1200):return false
  if not whole(t.get("patient"),-1,99):return false
  if t.phase in ["outbound","repair"]:
   if not roster.has(int(t.patient)) or R.CONTACTS[int(t.patient)].sector!=region:return false
  elif t.patient!=-1:return false
 var owners:Dictionary={}
 var reserved_units:Dictionary={}
 for key in v.jobs:
  var j:Variant=v.jobs[key]
  if not j is Dictionary or not valid_site(j.get("dest")) or key!=str(int(j.dest)) or not valid_site(j.get("source")):return false
  if not whole(j.get("good"),0,GOODS.size()-1) or not whole(j.get("born"),0,v.now) or not whole(j.get("owner"),CAPTAIN,99):return false
  if not whole(j.get("units"),1,LOT) or not whole(j.get("fee"),1,int(v.ports[key].credits)):return false
  if v.ports[key].has("deferred_margin") and v.ports[key].deferred_margin.since>int(j.born)-Service.SHIFT:return false
  if j.has("handling_limit"):
   if j.get("phase") not in ["claimed","aboard"] or not roster.has(int(j.owner)):return false
   if not whole(j.handling_limit,0,int(j.fee)-1):return false
  if j.has("hire") and (not Haul.valid(j,int(v.now),CAPTAIN) or j.hire.support>council \
    or j.hire.support+int(v.get("transport_fund",{}).get("spent",0))>Haul.Fund.LIMIT):return false
  if j.has("waiting_since"):
   if j.good==Board.FUEL or not whole(j.waiting_since,0,int(j.born)-Service.SHIFT):return false
   var distance:float=R.CONTACTS[int(j.source)].p.distance_to(R.CONTACTS[int(j.dest)].p)
   var limit:=freight_quote(LOT,distance)
   if j.has("relief"):
    # The spot quote captures its pump and origin. Today’s pump may
    # have been restocked at a different price since then.
    var terms:Variant=j.relief
    if not terms is Dictionary or terms.size()!=2 or not valid_site(terms.get("via")) or not whole(terms.get("price"),1,WorkshopBill.FUEL_PRICE):return false
    if int(j.born)-int(j.waiting_since)<2*Service.SHIFT or j.fee<=limit:return false
    if R.CONTACTS[int(terms.via)].sector!=R.CONTACTS[j.source].sector:return false
    var hop:=leg_fuel(terms.via,j.source)
    var burn:=hop+leg_fuel(j.source,j.dest)
    if hop==0 or burn>HAULER_TANK or j.fee!=burn*terms.price+1:return false
    limit+=hop*int(terms.price)
   if j.fee<freight_quote(int(j.units),distance) or j.fee>limit:return false
  elif j.has("relief"):return false
  if j.source==j.dest or not whole(j.get("goods_value"),0,int(v.ports[key].credits)-int(j.fee)):return false
  if j.has("hire") and j.hire.v==Haul.YARD_HIRE:
   if j.units!=LOT or purchase_total(j)>int(v.ports[key].credits):return false
   yard_order=int(j.dest)
   extra=true
  # Packed rows can have distinct landed costs. PortLedger must verify
  # the complete named invoice on the detached candidate below.
  var packed:bool=j.has("lines")
  if packed or j.has("facility") or j.has("manifest"):extra=true
  if packed:
   if not j.has("manifest") or not j.has("facility") or j.good!=Food.FOOD or int(j.dest)!=Relay.TOWN or int(j.source)!=Relay.HUB:return false
  elif int(j.goods_value)%int(j.units)!=0:return false
  if R.CONTACTS[int(j.dest)].sector!=R.CONTACTS[int(j.source)].sector:return false
  var surplus:Variant=j.get("surplus",false)
  if not surplus is bool or surplus!=(j.good!=Board.FUEL and PORTS[int(j.source)][0]!=j.good):return false
  if j.good==Board.FUEL:
   if int(j.source)!=fuel_platform(int(j.dest)) or v.ports[key].fuel+j.units*Board.CANISTER>DEPOT_CAPACITY:return false
  elif not port_service(int(j.dest)).is_empty():
   if not port_service(int(j.dest)).inputs.has(int(j.good)):return false
  elif not packed and PORTS[int(j.dest)][1]!=j.good:return false
  if ids.has(Board.freight_id(j)):return false
  if j.get("phase")!="aboard":
   var source:=str(int(j.source))
   var product:="%s/%d"%[source,j.good]
   reserved_units[product]=int(reserved_units.get(product,0))+int(j.units)
   if reserved_units[product]>Board.quantity(v.ports[source],int(j.good)):return false
  if j.get("phase")=="open":
   if j.owner!=-1:return false
  else:
   if j.get("phase") not in ["claimed","aboard"] or owners.has(int(j.owner)):return false
   if int(j.owner) in RESPONDERS:
    var tender:Dictionary=v.tenders[str(int(j.owner))]
    if tender.phase!="supply" or j.phase!="aboard" or j.good!=Board.FUEL or tender.site!=j.source or tender.to!=j.dest:return false
   elif j.owner!=CAPTAIN and (not roster.has(int(j.owner)) or R.CONTACTS[int(j.owner)].sector!=R.CONTACTS[int(j.dest)].sector):return false
   owners[int(j.owner)]=key
 for id:int in RESPONDERS:
  if (v.tenders[str(id)].phase=="supply")!=owners.has(id):return false
 for id:int in roster:
  var s:Variant=v.ships.get(str(id))
  if not s is Dictionary or not s.get("raided") is bool or not valid_site(s.get("site")) or not valid_site(s.get("to")):return false
  if R.CONTACTS[int(s.site)].sector!=R.CONTACTS[id].sector or R.CONTACTS[int(s.to)].sector!=R.CONTACTS[id].sector:return false
  if not whole(s.get("fuel"),0,HAULER_TANK):return false
  if not whole(s.get("credits"),0,supply):return false
  balances+=int(s.credits)
  if not whole(s.get("runs"),0,v.now) or not whole(s.get("start"),0,v.now) or not whole(s.get("until"),0,int(v.now)+1200):return false
  if not s.get("plan") is Array or s.plan.size()>4:return false
  if id==R.SISKIN and not v.siskin.has("returned") and v.siskin.get("units")==0:
   if owners.has(id) or queued.has(id) or not s.plan.is_empty() or s.get("job")!="":return false
   continue
  if s.get("phase") not in ["idle","flight","queue","service","distress","fuel_stop"]:return false
  var key:String=owners.get(id,"")
  if s.get("job")!=key or (key=="")!=(s.phase in ["idle","fuel_stop"]):return false
  if queued.has(id)!=(s.phase in ["queue","service"]) or queued.get(id,s.site)!=s.site:return false
  if s.phase=="service" and v.ports[str(int(s.site))].queue.front()!=id:return false
  if key=="":
   if s.phase=="fuel_stop" and (fuel_platform(int(s.to))!=fuel_platform(int(s.site)) or s.site==s.to or s.until<=v.now):return false
   if not s.plan.is_empty():return false
   continue
  var j:Dictionary=v.jobs[key]
  var expected:=Planner.itinerary(int(s.site),int(j.source),int(j.dest),j.phase=="aboard",func(_a,_b):return 1.0)
  if expected.size()!=s.plan.size() or expected.is_empty():return false
  var remaining_burn:=0
  var origin:=int(s.site)
  for i in expected.size():
   var op:Variant=s.plan[i]
   if not op is Array or op.size()!=2 or op[0]!=expected[i][0] or op[1]!=expected[i][1]:return false
   if op[0]=="fly":
    if i!=0 or s.phase!="flight":remaining_burn+=leg_fuel(origin,int(op[1]))
    origin=int(op[1])
  if s.fuel<remaining_burn:return false
  if s.phase=="flight":
   if expected[0][0]!="fly" or s.to!=expected[0][1]:return false
  elif expected[0][0]=="fly" or s.site!=s.to:return false
 if not SupplyTrace.valid(v,PORTS,districts,roster,CAPTAIN,LOT,MAX_STOCK+LOT):return false
 if not LindenSupply.valid(v,PORTS,districts[LindenSupply.HUB],roster,CAPTAIN,LOT):return false
 if not CutterProof.valid(v,{"price":goods_unit_price,"lot":LOT,"capacity":MAX_STOCK,"captain":CAPTAIN}):return false
 if v.has("keel_book"):
  var funds:=KeelBook.balance(v.keel_book,int(v.now))
  if funds<0 or not KeelBook.fits(v.keel_book,v):return false
  balances+=funds
 if not PaymentV2.valid_world(v):return false
 var debit:Dictionary=v.get("pending_debit",{})
 if debit.get("purpose")==ArmoryPayment.KIND:
  if not v.has("keel_book") or v.keel_book.pilot.id!=debit.pilot:return false
 if not debit.is_empty() and not debit.get("refund",false):
  if int(v.get("bank_inflow",0))+int(debit.amount)>DebitSplit.MAX_INFLOW:return false
 if not HarbourWorks.valid(v):return false
 if not TradeOffice.valid(v,PORTS):return false
 var mine:bool=v.get("orbital",{}).get("active",{}).get("family")=="mining"
 if mine or extra or not v.get("trade_office",{}).get("order",{}).is_empty() or not outside.get("order",{}).is_empty():
  var candidate:=new(false)
  candidate._restore_base(v)
  var accounts:=Connections.restore(candidate)
  if accounts<0:return false
  if not candidate.trade_office.fits(candidate):return false
  if mine and candidate.stock_room(candidate.orbital.job.port,Orders.SAMPLES)<0:return false
  if yard_order>=0 and candidate.available_credits(yard_order)<0:return false
  if not candidate.workshop.book.get("order",{}).is_empty():
   var wage:Dictionary=candidate.workshop.book.order
   if candidate.stock_room(wage.dest,candidate.workshop.good(candidate))<0:return false
   if candidate.workshop.aboard() and not Workshop.empty_locker(candidate):return false
  balances+=accounts
  if balances!=supply:return false
  verified.ports=candidate.ports
  verified.jobs=candidate.jobs
 return balances==supply

func restore(v:Dictionary) -> void:
 var verified:={}
 if not _verify(v,verified):return
 # An attached colony ledger is owned by the log. Never accept a
 # different account into a region that will still sample the old one.
 if has_meta(LaunchCash.BINDING):
  var current:=launch_account()
  var incoming:Dictionary=v.get("launch_fund",{})
  if current.size()!=incoming.size():return
  for key:String in current:
   if current[key]!=incoming.get(key):return
 _restore_base(v,verified)

func _restore_base(v:Dictionary,verified:Dictionary={}) -> void:
 authority.restore(v.get("transport_fund",{}))
 finance.restore(v.get("finance",{}))
 carrier_log.restore(v.get("carrier_readings",{}))
 _running_hire={}
 _launch_cash=v.get("launch_fund",{}).duplicate(true)
 pier_freight=v.get("pier_freight",{}).duplicate(true)
 life.restore(v.get("life",{}));cooperative=[]
 strategic.restore(v,districts)
 trade_office.restore(v)
 harbour_works.restore(v)
 transit.restore(v.get("transit",{}))
 company.restore(v.get("company",{}))
 workshop.restore(v.get("workshop",{}))
 fare_offers=v.fare_offers.duplicate(true)
 for hold:Dictionary in fare_offers.values():
  hold.dest=int(hold.dest);hold.fare=int(hold.fare)
 orbital.restore(v.get("orbital",{}))
 calls.restore(v.get("heard",{}))
 siskin.restore(v.get("siskin",{}))
 calls.restore_link(v.get("radio_link",{}),FLEET)
 expedition=v.get("expedition",{}).duplicate(true)
 for key in ["slot","need","samples","anchor"]:
  if expedition.has(key):expedition[key]=int(expedition[key])
 if expedition.has("archive"):
  for i in expedition.archive.size():expedition.archive[i]=int(expedition.archive[i])
 if expedition.has("prior"):
  for key in ["home","leg","dest","step"]:
   if expedition.prior.has(key):expedition.prior[key]=int(expedition.prior[key])
 commuters=v.get("commuters",{}).duplicate()
 for key in commuters:commuters[key]=int(commuters[key])
 passage=v.get("passage",{}).duplicate()
 for key in ["home","leg","dest","step"]:
  if passage.has(key):passage[key]=int(passage[key])
 captain_credits=int(v.captain_credits)
 bank_inflow=int(v.get("bank_inflow",0))
 pending_debit=v.get("pending_debit",{}).duplicate(true)
 for order:Dictionary in [pending_debit,passage.get("payment",{})]:
  PaymentV2.normalize(order)
  for key:String in ["local","split_v","dest","site","cursor","amount","price"]:
   if order.has(key):order[key]=int(order[key])
  if order.has("yard_quote"):Haul.normalize(order.yard_quote)
 if pending_debit.has("service_quote"):
  pending_debit.service_quote=WorkshopBill.normalize(pending_debit.service_quote)
 supply.restore(v.get("supply_lots",[]))
 linden_supply=LindenSupply.restore(v.get("linden_supply",{}))
 keel=KeelBook.new()
 if v.has("keel_book"):keel.restore(v.keel_book)
 freight_receipts=v.get("freight_receipts",[]).duplicate(true)
 for receipt:Dictionary in freight_receipts:
  for key:String in receipt:receipt[key]=int(receipt[key])
 deliveries=v.get("deliveries",[]).duplicate(true)
 duty=v.duty.duplicate(true)
 for team:Dictionary in duty.values():
  for key in ["origin","slot","seats","until"]:team[key]=int(team[key])
 departures=v.get("departures",{}).duplicate()
 eaten=v.get("eaten",{}).duplicate()
 guest_parties=v.get("guest_parties",{}).duplicate(true)
 Service.restore_numbers(self)
 survey.restore(v.survey)
 lumi=v.get("lumi",false)
 lumi_market=v.get("lumi_market",{}).duplicate()
 for key in lumi_market:lumi_market[key]=int(lumi_market[key])
 beacons=v.get("beacons",{}).duplicate()
 for key in beacons:beacons[key]=int(beacons[key])
 cat_story=v.cat_story;rescue_story=v.rescue_story;replays=Replay.restore(v)
 now=int(v.now);fraction=v.fraction
 ships=v.ships.duplicate(true);ports=verified.ports if verified.has("ports") else v.ports.duplicate(true)
 jobs=verified.jobs if verified.has("jobs") else v.jobs.duplicate(true)
 news=v.news.duplicate(true)
 _bulletin_copy.live.clear()
 tenders=v.tenders.duplicate(true);pirate_quiet_until=int(v.quiet_until)
 for row:Dictionary in deliveries:
  if row.has("statement"):Haul.normalize(row.statement)
  if row.has("paid"):row.paid=int(row.paid)
  if row.has("goods_value"):row.goods_value=int(row.goods_value)
  for key in ["source","dest","units","at"]:row[key]=int(row[key])
 for t:Dictionary in tenders.values():
  for key in ["site","to","start","until","patient"]:t[key]=int(t[key])
 for s:Dictionary in ships.values():
  for key in ["site","to","start","until","runs","credits","fuel"]:s[key]=int(s[key])
  for op:Array in s.plan:op[1]=int(op[1])
 for site:int in PORTS:
  var p:Dictionary=ports[str(site)]
  p.credits=int(p.credits);p.fuel=int(p.fuel);p.pump_price=int(p.pump_price)
  if p.has(PortShift.KEY):Haul.normalize(p[PortShift.KEY])
  if p.has("freight_wait"):
   p.freight_wait.since=int(p.freight_wait.since);p.freight_wait.good=int(p.freight_wait.good)
  if p.has("deferred_margin"):
   p.deferred_margin.since=int(p.deferred_margin.since);p.deferred_margin.good=int(p.deferred_margin.good)
  if not port_service(site).is_empty():
   p.batch_due=int(p.batch_due);p.batches=int(p.batches)
   if p.has("melt"):p.melt.due=int(p.melt.due)
  for list:Array in [p.stock,p.queue]:
   for i in list.size():list[i]=int(list[i])
 for j:Dictionary in jobs.values():
  if j.has("hire"):_running_hire=Haul.normalize(j.hire)
  if j.has("handling_limit"):j.handling_limit=int(j.handling_limit)
  if j.has("waiting_since"):j.waiting_since=int(j.waiting_since)
  if j.has("relief"):
   j.relief.via=int(j.relief.via);j.relief.price=int(j.relief.price)
  j.units=int(j.units);j.fee=int(j.fee);j.goods_value=int(j.goods_value)
  for key in ["source","dest","good","owner","born"]:j[key]=int(j[key])
 for n:Dictionary in news:n.at=int(n.at);n.sector=int(n.sector)
 corridor=v.get("corridor","")
 courier_notice=false
 record.restore(self,v)
