# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local, owner-operated workroom. The buyer finances its ingredients.
## No access to the online wallet, a crew member's hold or a clan warehouse.
const R=preload("egregore_regions.gd")
const Fleet=preload("fleet.gd")
const Yard=preload("yard_production.gd")
const Duty=preload("res://scripts/registry/duty.gd")
const Receipt=preload("workrooms/receipt.gd")
const Income=preload("workrooms/income.gd")
const TRIPS:=3
const MARKS:=["Blue Heron","Amber Kite","Silver Fern"]
const LIMITS:=Receipt.LIMITS
const SHIFT:=Receipt.SHIFT
const PILOT:=Receipt.PILOT
const HISTORY:=8
const ROLES:=["hand","pilot"]
const NAMES:=["Anri","Lio","Mira","Nell","Kiri","Yu","Pia","Kian","Remy","Juno"]
const PORTRAITS:=["Casual_Female","OldClassy_Male","Kimono_Female"]
var book:Dictionary={}

func restore(value:Dictionary) -> void:
 book=value.duplicate(true)
 if book.is_empty():return
 Receipt.normalize(book)
 Income.normalize(book)
 for row:Dictionary in [book,book.order,book.flight,book.get("agreement",{})]:
  for k in row:
   if row[k] is float:row[k]=int(row[k])

static func income_escrow(b:Dictionary) -> int:
 return Income.escrow(b)

func owner_return(order:Dictionary,hull:="") -> int:
 return Income.owner(order,hull)

func office(w,site:int) -> bool:
 if not w.districts.has(site) or site==R.BAZAAR_CONTACT:return false
 for dest:int in w.PORTS:
  if buyer(w.PORTS,site,dest):return true
 return false

func good(w) -> int:
 return w.PORTS[book.home][0]

func product(w) -> String:
 return w.product_name(book.home,good(w))

func storage(w) -> String:
 return ["Cold store","Parts store","Sample vault"][good(w)]

# Both packing choices accept a new buyer-funded order. A separate dispatch
# commissions a pilot for an existing lot. Flying it yourself stays available.
static func mandates(action:String,hull:="") -> Array:
 match action:
  "open","self":return ["business"]
  "hand","pilot":return ["hire"]
  "staff":return ["business","hire"]
  "supply","dispatch":
   var needs:=["business"] if action=="supply" else []
   if hull==Fleet.INDUSTRIAL:needs.append("heavy_fleet")
   needs.append("hire")
   return needs
 return []

# Only at the public order boundary. A signed agreement already authorized
# its remaining shifts and flights, including after a reload.
func _allowed(w,action:String,hull:="") -> bool:
 if not w is Object or not is_instance_valid(w) or w.get("company")!=self:return false
 var needed:=mandates(action,hull)
 if needed.is_empty():return false
 for privilege:String in needed:
  if not Duty.allows(w,privilege):return false
 return true

func register_at(w,site:int,mark:int) -> bool:
 if not _allowed(w,"open"):return false
 if not book.is_empty() or not office(w,site) or mark<0 or mark>=MARKS.size():return false
 book={"home":site,"mark":mark,"cash":0,"limit":24,"hand":false,"pilot":false,"shifts":0,"runs":0,"sold":0,
  "order":{},"flight":{},"journal":[]}
 note(w,"Opened at "+R.CONTACTS[site].name)
 return true

func business_name() -> String:
 return MARKS[book.mark]

func note(w,line:String) -> void:
 book.journal.push_front("%02d:%02d  %s"%[w.now/60,w.now%60,line])
 if book.journal.size()>HISTORY:book.journal.pop_back()

func person(job:String) -> Dictionary:
 var n:int=book.home+int(job=="pilot")
 return {"name":NAMES[n%NAMES.size()],"portrait":PORTRAITS[n%3],"experience":book.runs if job=="pilot" else book.shifts}

func hire(w,site:int,job:String) -> bool:
 if book.is_empty() or site!=book.home or job not in ROLES or book[job]:return false
 if not _allowed(w,job):return false
 book[job]=true
 note(w,person(job).name+" joined · "+("pilot" if job=="pilot" else "packing"))
 return true

# The current paid lot will fund the next one. Until its handover the
# remaining launch price cannot be taken out under a new signed series.
func withdrawable() -> int:
 if book.is_empty():return 0
 var a:Dictionary=book.get("agreement",{})
 if not a.has("income"):return book.cash
 return maxi(0,book.cash-(a.ceiling-int(book.order.get("spent",0))))

func transfer(w,amount:int) -> bool:
 if book.is_empty() or amount==0 or amount>w.captain_credits or -amount>withdrawable() or not w.pending_debit.is_empty():return false
 book.cash+=amount
 w.captain_credits-=amount
 note(w,("Deposit +" if amount>0 else "Withdrawal ")+str(amount)+" cr")
 return true

func limit_next(w) -> void:
 set_limit(w,LIMITS[(LIMITS.find(book.limit)+1)%LIMITS.size()])

func set_limit(w,value:int) -> bool:
 if book.is_empty() or value not in LIMITS or value==book.limit:return false
 book.limit=value
 note(w,"Spending cap %d cr"%book.limit)
 return true

func incoming(site:int,kind:int,ports:Dictionary) -> int:
 if book.is_empty() or book.order.get("dest",-1)!=site or ports[book.home][0]!=kind:return 0
 return book.order.units

func aboard() -> bool:
 return not book.is_empty() and book.order.get("stage","")=="aboard"

func assigned() -> String:
 return "" if book.is_empty() else book.flight.get("hull","")

# A signed contract keeps its hull at the yard between trips. Only an
# actual flight belongs on the radar or has a position to interpolate.
func reserved() -> String:
 return book.get("agreement",{}).get("hull",assigned())

static func buyer(ports:Dictionary,home:int,site:int) -> bool:
 if home==site or not ports.has(site) or R.CONTACTS[site].sector!=R.CONTACTS[home].sector:return false
 var inputs:Dictionary=Yard.recipe_at(R.CONTACTS[site]).get("inputs",{ports[site][1]:1})
 return inputs.has(ports[home][0])

# One product locker, kept separate from commercial pallets. Unclaimed freight
# and the local pantry are protected before offering a new order.
func quote(w,dest:int) -> Dictionary:
 if book.is_empty() or not book.order.is_empty() or not book.flight.is_empty() or not buyer(w.PORTS,book.home,dest):return {}
 var home:int=book.home
 var kind:=good(w)
 var free:int=w.exportable(home,kind)
 var gap:=mini(w.supply_gap(dest,kind),w.stock_room(dest,kind))
 var count:=mini(2,mini(gap,free-2))
 # A signed series keeps its agreed conditions. A new buyer must
 # still be able to pay the galley and the next worker after booking.
 var budget:int=w.available_credits(dest) if book.has("agreement") else w.new_work_budget(dest)
 while count>0:
  var supplies:int=count*w.goods_unit_price(kind,free)
  var reward:int=w.company_fee(home,dest,count)
  if budget>=supplies+reward:
   var sale:={"dest":dest,"units":count,"raw":supplies,"pay":reward,"sold":book.sold}
   if book.has("agreement"):
    # The previous edition of a signed series never acquires a new rate.
    if book.agreement.has("income"):sale.income=book.agreement.income.duplicate()
   else:sale.income=Income.rates(home,dest,count,reward,book.has("clients"))
   return sale
  count-=1
 return {}

func book_shift(w,site:int,offer:Dictionary,delegate:bool) -> bool:
 if not _allowed(w,"staff" if delegate else "self"):return false
 if book.has("agreement") or offer.is_empty() or offer!=quote(w,offer.get("dest",-1)):return false
 return _pack(w,site,offer,delegate)

func _pack(w,site:int,offer:Dictionary,delegate:bool) -> bool:
 if delegate:
  if not book.hand or mini(book.limit,book.cash)<SHIFT:return false
 elif site!=book.home:return false
 # A repeat already owns all its tranches. The visiting worker was
 # funded before opening the other till. No stock moves on refusal.
 if w.company==self and not book.has("agreement"):
  if not w.authority.spend(Income.reserve(offer.income,not delegate)):return false
 var source:Dictionary=w.ports[str(book.home)]
 source.stock[good(w)]-=offer.units
 w.supply.draw(book.home,good(w),offer.units)
 source.credits+=offer.raw
 w.ports[str(offer.dest)].credits-=offer.raw+offer.pay
 book.order=offer.duplicate(true)
 book.order.erase("sold")
 book.order.merge({"stage":"packing" if delegate else "ready","due":0,"spent":0})
 if delegate:
  book.cash-=SHIFT;source.credits+=SHIFT
  book.order.due=w.now+maxi(15,35-int(book.shifts))
  book.order.spent=SHIFT
  note(w,"%s · packing −%d cr"%[person("hand").name,SHIFT])
 else:note(w,"Packed × %d · %s"%[offer.units,R.CONTACTS[offer.dest].name])
 Receipt.begin(w,self,book.order.spent)
 if w.company==self:w.keel.packed(w)
 return true

func loading_block(w) -> String:
 const Words=preload("game_language.gd")
 if not w.devices.online():return Words.t(w.devices.HINT,"school-map")
 if w.get("trade_office") and w.trade_office.aboard():return w.trade_office.hint()
 if w.get("workshop") and w.workshop!=self and w.workshop.aboard():return Words.t("Cargo locker in use","workrooms")
 return ""

func carry(w,site:int) -> bool:
 if book.is_empty() or book.has("agreement") or site!=book.home or not book.flight.is_empty():return false
 if book.order.get("stage","")=="ready":
  if not loading_block(w).is_empty():return false
  book.order.stage="aboard";note(w,"Loaded into your ship")
 elif aboard():
  book.order.stage="ready";note(w,"Returned to "+storage(w))
 else:return false
 return true

func deliver(w,site:int) -> bool:
 if not aboard() or site!=book.order.dest:return false
 settle(w,false)
 return true

func settle(w,delegated:bool) -> void:
 var order:Dictionary=book.order
 # Packing already paid for the goods and booked these places via incoming().
 w.ports[str(order.dest)].stock[good(w)]+=order.units
 var reward:int=order.pay+Income.finish(w,book,delegated,w.company!=self)
 book.cash+=reward
 book.sold+=order.units
 Receipt.sign(w,self,delegated)
 if delegated:
  book.runs+=1
  if w.company==self:w.record.Post.occasion(w.record.post,"company","company/"+str(book.runs),order.dest,w.now,person("pilot").name)
 note(w,"%s · %s +%d cr"%[person("pilot").name if delegated else "You",R.CONTACTS[order.dest].name,reward])
 w.report(order.dest,"%s delivered %s × %d to %s."%[business_name(),product(w),order.units,R.CONTACTS[order.dest].name])
 book.order={}
 if book.has("agreement"):
  book.agreement.left-=1
  if book.agreement.left==0:
   book.erase("agreement")
   note(w,"Supply contract complete · %d deliveries"%TRIPS)

func _spare(w,store) -> Dictionary:
 for hull:String in store.parked:
  if hull==store.model or hull not in Fleet.MODELS:continue
  var index:int=store.BERTH_KEYS.find(store.parked[hull].berth)
  if index<0:continue
  var yard:int=R.BERTH_CONTACT[index]
  if w.is_yard(yard) and R.CONTACTS[yard].sector==R.CONTACTS[book.home].sector:
   return {"hull":hull,"yard":yard}
 return {}

func _plan(w,ship:Dictionary,dest:int,spent:int,upfront:=0) -> Dictionary:
 if ship.is_empty():return {}
 var yard:int=ship.yard
 var fuel:int=w.leg_fuel(yard,book.home)+w.leg_fuel(book.home,dest)+w.leg_fuel(dest,yard)
 var price:int=PILOT+fuel*w.ports[str(yard)].pump_price
 var reason:=""
 if not book.pilot:reason="Hire a pilot at your home port."
 elif price+spent+upfront>book.limit:reason="Raise the spending cap to cover %d cr."%(price+spent+upfront)
 elif price+upfront>book.cash:reason="Deposit %d cr to cover the trip."%(price+upfront-book.cash)
 elif w.pump_stock(yard)<fuel:reason="Wait for fuel at "+R.CONTACTS[yard].name
 return {"hull":ship.hull,"yard":yard,"fuel":fuel,"cost":price,"reason":reason}

func estimate(w,store) -> Dictionary:
 if book.has("agreement") or book.get("order",{}).get("stage","")!="ready" or not book.flight.is_empty():return {}
 var plan:=_plan(w,_spare(w,store),book.order.dest,book.order.spent)
 if not plan.is_empty():
  plan.merge({"dest":book.order.dest,"sold":book.sold,"reward":owner_return(book.order,plan.hull)})
 return plan

# Sign a fixed number of profitable full lots. The ceiling belongs to this
# quote, so raising the general spending cap never reprices a signed run.
func terms(w,store,dest:int) -> Dictionary:
 if book.has("agreement") or not book.get("hand",false) or not book.pilot:return {}
 var offer:=quote(w,dest)
 if offer.get("units",0)!=2:return {}
 var plan:=_plan(w,_spare(w,store),dest,0,SHIFT)
 if plan.is_empty():return {}
 var reward:int=offer.pay+Income.extra(offer.income,SHIFT,plan.hull)
 if plan.cost+SHIFT>=reward:return {}
 plan.merge({"dest":dest,"ceiling":plan.cost+SHIFT,"pay":offer.pay,"raw":offer.raw,
  "reward":reward,"income":offer.income,"sold":book.sold})
 if not w.authority.covers(TRIPS*Income.reserve(offer.income,false)):plan.reason="fund"
 return plan

func sign(w,store,proposal:Dictionary) -> bool:
 if proposal.is_empty() or proposal!=terms(w,store,proposal.get("dest",-1)) or proposal.reason!="":return false
 if not _allowed(w,"supply",proposal.hull):return false
 if not w.authority.spend(TRIPS*Income.reserve(proposal.income,false)):return false
 book.agreement={"dest":proposal.dest,"hull":proposal.hull,"yard":proposal.yard,"ceiling":proposal.ceiling,"left":TRIPS,
  "income":proposal.income.duplicate()}
 note(w,"Supply × %d · %s"%[TRIPS,R.CONTACTS[proposal.dest].name])
 _repeat(w)
 return true

func stop(w) -> bool:
 if not book.has("agreement"):return false
 var held:=income_escrow(book)
 book.erase("agreement")
 Income.refund(w,book.home,held-income_escrow(book))
 note(w,"Supply stopped · existing order retained")
 return true

func next_trip(w) -> Dictionary:
 var a:Dictionary=book.agreement
 var due:=SHIFT if book.order.is_empty() else 0
 var plan:=_plan(w,a,a.dest,SHIFT-due,due)
 # Neither a larger deposit nor a higher general cap can change a signed price.
 if plan.cost+SHIFT>a.ceiling:plan.reason="Waiting for the agreed fuel rate."
 if plan.reason!="":return plan
 if due>0:
  plan.offer=quote(w,a.dest)
  if plan.offer.get("units",0)!=2:
   if w.exportable(book.home,good(w))<4:plan.reason="Waiting for stock at the workroom."
   elif w.supply_gap(a.dest,good(w))<2:plan.reason="Waiting for the buyer to need a full lot."
   else:plan.reason="Waiting for the buyer to fund a full lot."
 return plan

func _repeat(w) -> void:
 var plan:=next_trip(w)
 if plan.reason!="":return
 if book.order.is_empty():_pack(w,book.home,plan.offer,true)
 else:_launch(w,plan)

func dispatch(w,store,plan:Dictionary) -> bool:
 if plan.is_empty() or plan!=estimate(w,store) or plan.reason!="":return false
 if not _allowed(w,"dispatch",plan.hull):return false
 _launch(w,plan)
 return true

func _launch(w,plan:Dictionary) -> void:
 var yard:Dictionary=w.ports[str(plan.yard)]
 yard.fuel-=plan.fuel;yard.credits+=plan.cost
 book.cash-=plan.cost
 book.order.spent+=plan.cost
 Receipt.launch(self,plan)
 book.flight={"hull":plan.hull,"yard":plan.yard}
 leg(w,"pickup",plan.yard,book.home)
 note(w,"%s · pilot & fuel −%d cr"%[Fleet.MODELS[plan.hull].title,plan.cost])

func leg(w,phase:String,origin:int,target:int) -> void:
 var f:Dictionary=book.flight
 f.phase=phase;f.origin=origin;f.target=target;f.start=w.now
 f.duration=maxi(6,ceili(w.distance_between(origin,target)/R.CRUISE_SPEED))
 f.offset=0

func recall(w) -> bool:
 var f:Dictionary=book.get("flight",{})
 if f.get("phase","") not in ["pickup","outbound"]:return false
 stop(w)
 Receipt.recall(book.order)
 var elapsed:int=w.now-f.start
 var previous:int=f.origin
 f.origin=f.target;f.target=previous
 f.start=w.now;f.offset=f.duration-elapsed
 f.phase="unload" if f.phase=="outbound" else "cancel"
 note(w,"Recalled · no refund on pilot or fuel")
 if elapsed==0:tick(w)
 return true

func tick(w) -> void:
 if book.is_empty():return
 var o:Dictionary=book.order
 if o.get("stage","")=="packing" and w.now>=o.due:
  o.stage="ready";o.due=0;book.shifts+=1
  note(w,"%s ready · %s × %d"%[storage(w),product(w),o.units])
 var f:Dictionary=book.flight
 if f.is_empty():
  if book.has("agreement") and o.get("stage","")!="packing" and (not o.is_empty() or w.now%10==0):_repeat(w)
  return
 if w.now-f.start+f.offset<f.duration:return
 match f.phase:
  "pickup":
   o.stage="transit";leg(w,"outbound",book.home,o.dest)
  "outbound":
   settle(w,true);leg(w,"return",f.target,f.yard)
  "unload":
   o.stage="ready";leg(w,"cancel",book.home,f.yard)
  _:
   note(w,Fleet.MODELS[f.hull].title+" back in port")
   book.flight={}

func holding_slot() -> int:
 return 41

func track(w,sector:int) -> Dictionary:
 if assigned()=="" or R.CONTACTS[book.home].sector!=sector:return {}
 var f:Dictionary=book.flight
 var slot:=holding_slot()
 var a:Vector3=w.port_position(f.origin,slot)
 var b:Vector3=w.port_position(f.target,slot)
 var t:float=clampf((w.now+w.fraction-f.start+f.offset)/f.duration,0,1)
 return {"from":a.lerp(b,t),"end":b,"duration":f.duration*(1.-t),"rotation":null,"kind":"captain",
  "name":MARKS[book.mark]+" · "+person("pilot").name,"role":Fleet.MODELS[f.hull].title,
  "assigned":true,"industrial":f.hull==Fleet.INDUSTRIAL,"status":"To "+R.CONTACTS[f.target].name,"port":f.target}

# An unstaffed campaign has no company entry. A malformed one must neither
# release a hull to its owner nor mint another delivery on the next tick.
static func number(v:Variant,lo:int,hi:int) -> bool:
 return (v is int or v is float) and v>=lo and v<=hi and v==int(v)

static func valid(b:Variant,now:int,ports:Dictionary,districts:Dictionary,prices:Array,local_pier:=false) -> bool:
 if not b is Dictionary:return false
 if b.is_empty():return true
 if not number(b.get("home"),0,R.CONTACTS.size()-1) or int(b.home)==R.BAZAAR_CONTACT or not districts.has(int(b.home)):return false
 var base:int=prices[ports[int(b.home)][0]]
 if not number(b.get("mark"),0,MARKS.size()-1) or not number(b.get("limit"),0,96) or int(b.limit) not in LIMITS:return false
 for k in ROLES:
  if not b.get(k) is bool:return false
 for k in ["sold","shifts","runs","cash"]:
  if not number(b.get(k),0,2147483647):return false
 if not b.get("journal") is Array or b.journal.size()>HISTORY:return false
 for line in b.journal:
  if not line is String or line.length()>160:return false
 var o:Variant=b.get("order")
 var f:Variant=b.get("flight")
 if not o is Dictionary or not f is Dictionary:return false
 var stage:Variant=o.get("stage","")
 if not o.is_empty():
  if not number(o.get("dest"),0,R.CONTACTS.size()-1) or not buyer(ports,int(b.home),int(o.dest)):return false
  if not number(o.get("units"),1,2) or not number(o.get("raw"),base*int(o.units),2*base*int(o.units)):return false
  if not number(o.get("pay"),1,1000) or not number(o.get("spent"),0,LIMITS.back()):return false
  if stage not in ["packing","ready","aboard","transit"]:return false
  if stage=="packing":
   if not b.hand or o.spent!=SHIFT or not number(o.get("due"),now+1,now+35):return false
  elif not number(o.get("due"),0,0):return false
 if not Receipt.valid(b,now,ports,prices):return false
 if b.has("receipt"):
  if not buyer(ports,int(b.home),int(b.receipt.dest)):return false
  if b.receipt.expenses.has("delivery")!=(local_pier and not b.receipt.delegated):return false
 if b.has("agreement"):
  var a:Variant=b.agreement
  if not a is Dictionary or not b.hand or not b.pilot or not number(a.get("left"),1,TRIPS):return false
  if not a.get("hull") is String or not Fleet.MODELS.has(a.hull):return false
  if not number(a.get("dest"),0,R.CONTACTS.size()-1) or not buyer(ports,int(b.home),int(a.dest)):return false
  if not number(a.get("yard"),0,R.CONTACTS.size()-1) or int(a.yard) not in ports:return false
  if not R.CONTACTS[int(a.yard)].get("shipyard",false) or R.CONTACTS[int(a.yard)].sector!=R.CONTACTS[int(b.home)].sector:return false
  if not number(a.get("ceiling"),SHIFT+PILOT,LIMITS.back()):return false
  if not o.is_empty() and (o.dest!=a.dest or o.units!=2 or stage=="aboard" or o.spent>a.ceiling):return false
  if f.is_empty():
   if not o.is_empty() and o.spent!=SHIFT:return false
  elif a.hull!=f.get("hull") or a.yard!=f.get("yard") or f.get("phase") not in ["pickup","outbound","return"]:return false
  elif f.phase=="return" and f.get("origin")!=a.dest:return false
 if not Income.valid(b,local_pier):return false
 if b.get("agreement",{}).has("income") and b.cash+int(o.get("spent",0))<b.agreement.ceiling:return false
 if f.is_empty():return stage!="transit"
 if not o.is_empty() and o.spent<PILOT:return false
 if not b.pilot or not f.get("hull") is String or not Fleet.MODELS.has(f.hull):return false
 for k in ["yard","origin","target"]:
  if not number(f.get(k),0,R.CONTACTS.size()-1) or int(f[k]) not in ports or R.CONTACTS[int(f[k])].sector!=R.CONTACTS[int(b.home)].sector:return false
 if local_pier:
  if f.yard!=b.home:return false
 elif not R.CONTACTS[int(f.yard)].get("shipyard",false):return false
 if not number(f.get("start"),0,now) or not number(f.get("duration"),1,3600) or not number(f.get("offset"),0,int(f.duration)-1):return false
 var distance:float=R.CONTACTS[int(f.origin)].p.distance_to(R.CONTACTS[int(f.target)].p)
 if f.duration!=maxi(6,ceili(distance/R.CRUISE_SPEED)):return false
 if f.start+f.duration-f.offset<=now or (f.offset>0 and f.get("phase") not in ["cancel","unload"]):return false
 match f.get("phase"):
  "pickup":return stage=="ready" and f.origin==f.yard and f.target==b.home
  "outbound":return stage=="transit" and f.origin==b.home and f.target==o.dest
  "unload":return stage=="transit" and f.origin==o.dest and f.target==b.home
  "cancel":return stage=="ready" and f.origin==b.home and f.target==f.yard
  "return":return o.is_empty() and buyer(ports,int(b.home),int(f.origin)) and f.target==f.yard
 return false
