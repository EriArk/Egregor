# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Sealed freight belongs to the district, not to the pilot or to an online
## inventory. The district fixes the receiver and cargo. Dispatch sets aside
## the agreed fee, payable once on physical handover in the personal campaign.
const Plan=preload("atlas_region_plan.gd")
const Lang=preload("game_language.gd")
const Hold=preload("drift_hold.gd")
const Fares=preload("fares/frontier_fares.gd")
const Receipt=preload("fares/receipt.gd")
const PERIOD:=480
const KEEP:=24
const ACTIVE:="frontier/waybill"
const DONE:="delivery/outer/"
var bill:={}
var loaded:=false
var receipts:Array[Dictionary]=[]
var follow:=false
var _saving:=false

static func t(s:String)->String:return Lang.t(s,"frontier-freight")
static func rate_text(s:String)->String:return Lang.t(s,"frontier-rates")
static func tag(source:int)->String:return "pier-freight/"+str(source)
static func ledger(source:int,at:int)->String:return DONE+str(source)+"/"+str(at)

func empty()->bool:return bill.is_empty() and receipts.is_empty()
func goal()->int:return -1 if bill.is_empty() else (bill.receiver if loaded else bill.source)

# The old scalar and receipt pairs remain readable verbatim. An agreement
# occupies the shipment slot itself, never an optional price on a legacy bill.
func payload()->Dictionary:
 var result:={}
 if not bill.is_empty():
  var code:int=bill.source*2+int(loaded)
  result.shipment=[code,bill.serial,bill.accepted,bill.slip.duplicate()] if bill.has("slip") else code
 if not receipts.is_empty():
  result.receipts=[]
  for row in receipts:
   var entry:=[row.source,row.at]
   if row.has("slip"):entry.append_array([row.serial,row.accepted,row.slip.duplicate(),row.balance])
   result.receipts.append(entry)
 return result

# Existing towns use their own station. For the first settlement in a wild
# region, pick the nearest staffed outlying station in the same Atlas version.
static func office(chart:Plan.Atlas,region:int)->int:
 if chart.zones[region]>=0:return region
 var best:=-1
 var distance:=INF
 for i in chart.positions.size():
  if chart.zones[i]<0 or chart.ports.has(i):continue
  var d:=chart.positions[i].distance_squared_to(chart.positions[region])
  if d<distance:
   best=i;distance=d
 return best

# Static Atlas identity and the original 10/24 tariff for pre-rate records.
static func proposal(book,chart,plan:Plan,slot:int)->Dictionary:
 if plan==null or slot<0 or slot>=plan.echoes.size():return {}
 var e:=plan.echoes[slot]
 if e.kind!="island":return {}
 var region:int=office(chart,plan.id)
 if region<0:return {}
 var freight:String=book.TRADE[e.habitat.biome][1]
 var fee:=10 if plan.settled else 24
 return {"source":book.site(plan.id,slot),"receiver":book.site(region,0),"good":freight,"fee":fee}

static func resolve(book,sites:Dictionary,value:Variant)->Dictionary:
 if not book.number(value) or value<24 or value>=book.LIMIT:return {}
 var id:=int(value)
 var chart=book.catalogue()
 var region:=floori(id/6.)
 if chart.zones[region]<0 and sites.get(id,0)!=8:return {}
 return proposal(book,chart,Plan.new(chart,region),id%6)

func restore(book,sites:Dictionary,data:Variant)->bool:
 if not data is Dictionary:return false
 for key in data:
  if key not in ["shipment","receipts"]:return false
 var active:={}
 var picked:=false
 var next_serial:=Fares.LIMIT+1
 var next_start:=Fares.LIMIT
 if data.has("shipment"):
  var packet:Variant=data.shipment
  if packet is Array and packet.size()!=4:return false
  var n:Variant=packet[0] if packet is Array else packet
  if not book.number(n) or n<48 or n>=book.LIMIT*2:return false
  picked=bool(int(n)&1)
  if packet is Array:
   active=_read_rate(book,sites,int(n)>>1,packet[1],packet[2],packet[3])
   if active.is_empty() or (not picked and not active.rate.route.collect):return false
   next_serial=active.serial
   next_start=active.accepted
  else:
   active=resolve(book,sites,int(n)>>1)
   if active.is_empty() or (not picked and floori(active.source/6.)!=floori(active.receiver/6.)):return false
 var archive:Array[Dictionary]=[]
 var last:=Fares.LIMIT
 var legacy:=not active.is_empty() and not active.has("slip")
 if not data.get("receipts",[]) is Array or data.get("receipts",[]).size()>KEEP:return false
 for row in data.get("receipts",[]):
  if not row is Array or row.size() not in [2,6] or not Fares._amount(row[1],last):return false
  var quote:Dictionary
  if row.size()==2:
   legacy=true
   quote=resolve(book,sites,row[0])
  else:
   if legacy or not Fares._amount(row[0],book.LIMIT-1) or not Fares._amount(row[5]):return false
   quote=_read_rate(book,sites,int(row[0]),row[2],row[3],row[4])
   if quote.is_empty() or quote.serial>=next_serial or quote.accepted>row[1] or row[1]>next_start:return false
   if row[1]>Fares.LIMIT-PERIOD or row[5]<quote.fee:return false
   quote.balance=int(row[5])
   next_serial=quote.serial
   next_start=quote.accepted
  if quote.is_empty():return false
  last=int(row[1]);quote.at=last
  if active.has("slip") and active.source==quote.source and active.accepted-last<PERIOD:return false
  for older in archive:
   if older.source==quote.source and older.get("accepted",older.at)-last<PERIOD:return false
  archive.append(quote)
 bill=active;loaded=picked;receipts=archive;follow=false
 return true

# Never ask today's proposal to price an existing contract. The v1 pier
# sells no goods and accepts neither a risk premium nor an appraisal.
static func _read_rate(book,sites:Dictionary,id:int,serial:Variant,accepted:Variant,slip:Variant)->Dictionary:
 if not Fares._amount(serial) or serial<1 or not Fares._amount(accepted,Fares.LIMIT-PERIOD):return {}
 if not book.Yards.valid_site(book,sites,id):return {}
 var q:=Fares.read(book,id,"freight",slip)
 if q.is_empty() or q.goods_value!=null or q.pay<=0:return {}
 return {"source":id,"receiver":q.route.receiver,"good":q.route.sku,"fee":q.pay,
  "serial":int(serial),"accepted":int(accepted),"rate":q,"slip":q.inputs+[q.total]}

# RegionDirector counts only this money outside the port. The second check
# below binds the independent dispatch record to the owner's actual log,
# including the phase, serial and paid archive. A valid fare alone is not a hold.
static func escrow(state:Variant,now:int)->int:
 if not state is Dictionary or not Fares._amount(now):return -1
 if state.is_empty():return 0
 if state.size()!=4 or not Fares._amount(state.get("serial")) or state.serial<1:return -1
 if not Fares._amount(state.get("at"),now) or not Fares._amount(state.get("held")):return -1
 if not state.get("seal") is String or state.seal.length()!=64 or not state.seal.is_valid_hex_number():return -1
 return int(state.held)

func _record(owner:String,serial:int,at:int)->Dictionary:
 var held:int=bill.fee if bill.has("slip") else 0
 var seal:=JSON.stringify([owner,serial,at,held,payload()]).sha256_text()
 return {"serial":serial,"at":at,"held":held,"seal":seal}

func valid_region(region:Dictionary,deadlines:Dictionary,owner:String)->bool:
 var state:Variant=region.get("pier_freight",{})
 if not Fares._amount(region.get("now",0)):return false
 var now:int=region.get("now",0)
 if escrow(state,now)<0:return false
 if state.is_empty():return not bill.has("slip") and (receipts.is_empty() or not receipts[0].has("slip"))
 if owner.is_empty() or not region.has("now"):return false
 if not bill.is_empty():
  if not bill.has("slip") or bill.serial!=state.serial or bill.accepted>state.at:return false
  if deadlines.get(tag(bill.source),0)>now:return false
 for row in receipts:
  if not row.has("slip"):break
  if row.at>state.at or row.serial>state.serial:return false
  if row.at+PERIOD>now and deadlines.get(tag(row.source))!=row.at+PERIOD:return false
 var expected:=_record(owner,int(state.serial),int(state.at))
 return state.held==expected.held and state.seal==expected.seal

static func good(book,row:Dictionary)->String:
 return book.t(Hold.GOODS[row.good][0])

func tip(book,row:Dictionary,aboard:bool)->String:
 var target:int=row.receiver if aboard else row.source
 return t("Deliver to the exchange at %s")%book.address(target) if aboard else t("Collect at the village office on %s")%book.address(target)

func card(book,row:Dictionary,done:bool)->Dictionary:
 var origin:String=book.address(row.source)
 var finish:String=book.address(row.receiver)
 var product:=good(book,row)
 var steps:=[[t("Collect at %s")%origin,done or loaded],[t("Deliver to %s")%finish,done]]
 var note:=""
 var terms:=PackedStringArray()
 if row.has("rate"):
  var q:Dictionary=row.rate
  terms.append(Receipt.name_of(q.route,row.serial))
  terms.append(Receipt.duration(q.route))
  terms.append(Receipt.bonuses(q.parts))
  note=rate_text("Est. loading %d + fuel %d  ·  Net %d cr")%[q.parts.loading,q.parts.fuel,q.net]
  note+="\n"+(rate_text("Paid  ·  Balance then %d cr")%row.balance if done else rate_text("Fee reserved  ·  No time limit"))
 return {"key":ledger(row.source,row.at) if done else ACTIVE,"waybill":true,
  "title":t("Pier freight")+"   ·   "+product,"art":"yard","goal":-1,"pay":row.fee,
  "tip":t("Received at %s")%finish if done else tip(book,row,loaded),
  "steps":steps,"waybill_terms":terms,"drop":"","locked":note,"origin":origin,"endpoint":finish}

func append_pages(book,out:Array,history:bool)->void:
 if history:
  for row in receipts:out.append(card(book,row,true))
 elif not bill.is_empty():out.append(card(book,bill,false))

func mark(ship)->bool:
 var book=ship.store.frontier
 if self!=book.freight or not book.available(ship) or bill.is_empty():return false
 follow=true;book.focus=goal();book.yards.follow=-1;book.passengers.follow=-1;book.water.follow=-1
 return true

func wait_for(ship,source:int)->int:
 var due:int=ship.store.drift.deadlines.get(tag(source),0)
 for row in receipts:
  if row.source==source:
   due=maxi(due,row.at+PERIOD)
   break
 return maxi(0,due-ship.flight.avionics.world.now)

func _listing(v)->Dictionary:
 if not bill.is_empty():return {}
 var trip=v.ship.flight.expedition
 var book=v.ship.store.frontier
 if v.entry.kind=="station":
  # Rotate the selected source after each local freight window.
  var stations:Array[int]=[]
  for i in trip.plan.echoes.size():
   if trip.plan.echoes[i].kind=="island" and book.serviced(trip.plan,i) and not wait_for(v.ship,book.site(trip.region,i)):
    stations.append(i)
  if stations.is_empty():return {}
  var j:=floori(v.ship.flight.avionics.world.now/float(PERIOD))%stations.size()
  return proposal(book,trip.chart,trip.plan,stations[j])
 if v.entry.kind=="island" and v.level()==2 and not wait_for(v.ship,v.id):
  return proposal(book,trip.chart,trip.plan,trip.selected)
 return {}

func offer(v)->Dictionary:
 var row:=_listing(v)
 if row.is_empty():return {}
 var store=v.ship.store
 var book=store.frontier
 var a=v.ship.flight.avionics
 var world=a.world
 # Only the Director with a persisted, balanced pier account can issue v1.
 if world==null or "pier_freight" not in world:return {}
 if escrow(world.pier_freight,world.now)<0:return {}
 var serial:=int(world.pier_freight.get("serial",0))+1
 if serial>Fares.LIMIT or world.now>Fares.LIMIT-PERIOD:return {}
 var q:=Fares.quote(book,a,row.source,"freight",{"collect":v.entry.kind=="station"})
 if q.is_empty() or q.route.receiver!=row.receiver or q.route.sku!=row.good:return {}
 row.fee=q.pay
 row.rate=q
 row.serial=serial
 row.owner=store.owner
 row.funded=Fares.dispatch_funds(book,world)>=q.pay
 return row

# A menu shows the exact destination and reward. Rebuild the offer at the
# moment of confirmation too. A changed listing cannot silently replace it.
func rows(v,out:Array,desk:String)->void:
 if desk!="town" and not v.trade_counter(desk):return
 var book=v.ship.store.frontier
 if not bill.is_empty():
  var shown:=bill.duplicate(true)
  if v.id==bill.source:
   out.append(["return_case",t("Return the sealed crate"),shown] if loaded else ["collect",t("Collect the crate")+"   ·   "+good(book,bill),shown])
  elif v.id==bill.receiver:
   out.append(["unload",t("Hand over the crate")+"   ·   +"+book.t("%d cr")%bill.fee,shown] if loaded else ["decline",t("Withdraw from the run"),shown])
  return
 var quote:=offer(v)
 if quote.is_empty():return
 var label:=rate_text("Freight +%d  ·  Net ~%d")%[quote.fee,quote.rate.net]
 if not quote.funded:label=rate_text("Freight · Port needs %d cr")%quote.fee
 out.append(["consign",label,quote])

static func sound(action:String,aboard:bool)->String:
 match action:
  "consign":return "pier_lock" if aboard else "pier_waybill"
  "collect":return "pier_lock"
  "unload":return "pier_rollers"
  "decline","return_case":return "pier_retract"
 return ""

func counter_hint(v,quote:Dictionary)->String:
 var book=v.ship.store.frontier
 if not quote.get("funded",true):return rate_text("Port short of funds · Retry later (%d cr)")%quote.fee
 if not v.ship.flight.avionics.world.devices.online():return t("Install the compression module on the lower deck first.")
 if quote.has("slip"):return tip(book,quote,loaded)
 return rate_text("The port provides the cargo")

func details(v,item:Array)->String:
 var book=v.ship.store.frontier
 var quote:Dictionary=item[2]
 var path:String=book.address(quote.source)+" → "+book.address(quote.receiver)
 if item[0]=="consign" and quote.has("rate") and quote.rate.route.collect:
  path=book.address(quote.receiver)+" → "+book.address(quote.source)+" → "+book.SLOTS[quote.receiver%6]
 var line:String=good(book,quote)+"  "+path
 if quote.has("rate"):
  var q:Dictionary=quote.rate
  line+=" · "+rate_text("%d s")%q.route.seconds
  if q.parts.shortage:line+=" · "+rate_text("Maps +%d")%q.parts.shortage
 return line

func _matches(book)->bool:
 if bill.is_empty():return not loaded
 if not bill.has("slip"):return bill==resolve(book,book.sites,bill.get("source"))
 if not Fares._amount(bill.get("source"),book.LIMIT-1):return false
 var issued:=_read_rate(book,book.sites,int(bill.source),bill.get("serial"),bill.get("accepted"),bill.slip)
 return issued==bill and (loaded or issued.rate.route.collect)

func change(ship,action:String,quote:Dictionary)->String:
 var v=ship.frontier
 var store=ship.store
 var book=store.frontier
 var a=ship.flight.avionics
 var world=a.world
 var error:String=book.t("Check the current assignment")
 if _saving or self!=book.freight or ship.profile=="" or store.owner!=ship.profile or ship.paused:return error
 if not book.available(ship) or not v.active or not v.visiting or quote.is_empty():return error
 var trip=ship.flight.expedition
 if v.ship!=ship or not trip.plan or trip.region!=trip.plan.id or v.id!=book.site(trip.region,trip.selected):return error
 if trip.selected<0 or trip.selected>=trip.plan.echoes.size() or v.entry.key!=trip.plan.echoes[trip.selected].key:return error
 var desk:String=v.nearby()
 var town:bool=desk=="town" and v.entry.kind=="island" and v.level()==2
 var office_here:bool=v.trade_counter(desk)
 if not town and not office_here:return error
 if action!="consign" and (bill.is_empty() or bill!=quote):return error
 if world==null or "pier_freight" not in world:return error
 var account:Dictionary=world.pier_freight
 if not _matches(book) or not valid_region({"pier_freight":account,"now":world.now},store.drift.deadlines,store.owner):return error
 if action in ["consign","collect","unload"] and not world.devices.online():return t("Install the compression module on the lower deck first.")
 var port:Dictionary=world.ports.get(str(book.TARIFF),{})
 if port.is_empty():return error
 var cash:int=port.credits
 var balance:int=world.captain_credits
 var deed = preload("pilot_deeds/deeds.gd").watch(ship,"pier")
 var old:=[bill,loaded,receipts.duplicate(),follow,book.focus,store.tracked_job,store.region_state,store.systems,store.drift.deadlines.duplicate()]
 var serial:=int(account.get("serial",0))
 var held:=int(account.get("held",0))
 match action:
  "consign":
   var current:=offer(v)
   if current.is_empty():return error
   if not current.funded:return rate_text("Port short of funds · Retry later (%d cr)")%current.fee
   if quote!=current:return rate_text("Terms changed. Check the new offer.")
   if (town and current.source!=v.id) or (office_here and current.receiver!=v.id):return error
   var slip:=Fares.agree(book,a,current.source,"freight",current.rate,Fares.dispatch_funds(book,world),{"collect":office_here})
   if slip.is_empty():return error
   serial=current.serial
   var agreed:=_read_rate(book,book.sites,current.source,serial,world.now,slip)
   if agreed.is_empty() or agreed.rate!=current.rate:return error
   port.credits-=agreed.fee
   bill=agreed
   loaded=town
  "collect":
   if not town or v.id!=bill.source or loaded:return error
   loaded=true
  "return_case":
   if not town or v.id!=bill.source or not loaded:return error
   port.credits+=held
   bill={};loaded=false
  "decline":
   if not office_here or v.id!=bill.receiver or loaded:return error
   port.credits+=held
   bill={}
  "unload":
   if not office_here or v.id!=bill.receiver or not loaded or wait_for(ship,bill.source)>0:return error
   if world.now>Fares.LIMIT-PERIOD or (store.drift.deadlines.size()>=4096 and not store.drift.deadlines.has(tag(bill.source))):return book.t("Hold full")
   if not Fares._amount(balance,Fares.LIMIT-bill.fee):return error
   # Return only this hold for the duration of pay_local. It independently
   # protects the full destination job, even when that job is still open.
   port.credits+=held
   var paid:int=world.pay_local(book.TARIFF,bill.fee)
   if paid!=bill.fee or port.credits!=cash+held-bill.fee or world.captain_credits!=balance+bill.fee:
    port.credits=cash;world.captain_credits=balance
    return t("The exchange has no funds. Your crate stays aboard.")
   store.drift.deadlines[tag(bill.source)]=world.now+PERIOD
   var receipt:=bill.duplicate(true)
   if receipt.has("slip"):receipt.balance=world.captain_credits
   receipt.at=world.now;receipts.push_front(receipt)
   if receipts.size()>KEEP:receipts.pop_back()
   bill={};loaded=false
  _:return error
 # Retire an imported legacy waybill on its first close too. Its compact
 # history stays unchanged, but restoring just the old active log now fails.
 if serial==0 and bill.is_empty():serial=1
 if serial>0:world.pier_freight=_record(store.owner,serial,world.now)
 if bill.is_empty() and store.tracked_job==ACTIVE:store.tracked_job=""
 _saving=true
 var saved:bool=deed.save()
 _saving=false
 if saved:
  follow=not bill.is_empty()
  if follow:book.focus=goal();book.yards.follow=-1;book.passengers.follow=-1;book.water.follow=-1
  elif book.focus in [quote.receiver,quote.source]:book.focus=-1
  return ""
 # Restore the exact pre-action amounts: undoing a payout alone would put
 # its backing in the free till as well as in the still active reservation.
 port.credits=cash;world.captain_credits=balance
 if serial>0:world.pier_freight=account
 bill=old[0];loaded=old[1];receipts=old[2];follow=old[3]
 book.focus=old[4];store.tracked_job=old[5];store.region_state=old[6];store.systems=old[7]
 store.drift.deadlines=old[8]
 return book.t("Save failed. Nothing changed.")
