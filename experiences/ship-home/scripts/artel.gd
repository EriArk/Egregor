# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local, owner-operated workroom. The buyer finances its ingredients.
## No access to the online wallet, a crew member's hold or a clan warehouse.
const R=preload("egregore_regions.gd")
const Fleet=preload("fleet.gd")
const MARKS:=["Blue Heron","Amber Kite","Silver Fern"]
const LIMITS:=[0,12,24,48,96]
const SHIFT:=4
const PILOT:=5
const HISTORY:=8
const ROLES:=["hand","pilot"]
const NAMES:=["Anri","Lio","Mira","Nell","Kiri","Yu","Pia","Kian","Remy","Juno"]
const PORTRAITS:=["Casual_Female","OldClassy_Male","Kimono_Female"]
var book:Dictionary={}

func restore(value:Dictionary) -> void:
 book=value.duplicate(true)
 if book.is_empty():return
 for row:Dictionary in [book,book.order,book.flight]:
  for k in row:
   if row[k] is float:row[k]=int(row[k])

func office(w,site:int) -> bool:
 return w.districts.get(site,{}).get("output",-1)==0

func register_at(w,site:int,mark:int) -> bool:
 if not book.is_empty() or not office(w,site) or mark<0 or mark>=MARKS.size():return false
 book={"home":site,"mark":mark,"cash":0,"limit":24,"hand":false,"pilot":false,"shifts":0,"runs":0,"sold":0,
  "order":{},"flight":{},"journal":[]}
 note(w,"Opened at "+R.CONTACTS[site].name)
 return true

func note(w,line:String) -> void:
 book.journal.push_front("%02d:%02d  %s"%[w.now/60,w.now%60,line])
 if book.journal.size()>HISTORY:book.journal.pop_back()

func person(job:String) -> Dictionary:
 var n:int=book.home+int(job=="pilot")
 return {"name":NAMES[n%NAMES.size()],"portrait":PORTRAITS[n%3],"experience":book.runs if job=="pilot" else book.shifts}

func hire(w,site:int,job:String) -> bool:
 if book.is_empty() or site!=book.home or job not in ROLES or book[job]:return false
 book[job]=true
 note(w,person(job).name+" joined · "+("pilot" if job=="pilot" else "packing"))
 return true

func transfer(w,amount:int) -> bool:
 if book.is_empty() or amount==0 or amount>w.captain_credits or -amount>book.cash or not w.pending_debit.is_empty():return false
 book.cash+=amount
 w.captain_credits-=amount
 note(w,("Deposit +" if amount>0 else "Withdrawal ")+str(amount)+" cr")
 return true

func limit_next(w) -> void:
 book.limit=LIMITS[(LIMITS.find(book.limit)+1)%LIMITS.size()]
 note(w,"Spending cap %d cr"%book.limit)

func incoming(site:int) -> int:
 if book.is_empty() or book.order.get("dest",-1)!=site:return 0
 return book.order.units

func aboard() -> bool:
 return not book.is_empty() and book.order.get("stage","")=="aboard"

func assigned() -> String:
 return "" if book.is_empty() else book.flight.get("hull","")

static func buyer(ports:Dictionary,home:int,site:int) -> bool:
 return ports.has(site) and ports[site][1]==0 and R.CONTACTS[site].sector==R.CONTACTS[home].sector

# One cold locker, kept separate from commercial pallets. Unclaimed freight
# and the local pantry are protected before offering a new order.
func quote(w,dest:int) -> Dictionary:
 if book.is_empty() or not book.order.is_empty() or not book.flight.is_empty() or not buyer(w.PORTS,book.home,dest):return {}
 var home:int=book.home
 var count:=mini(2,mini(w.supply_gap(dest,0),w.exportable(home,0)-2))
 var customer:Dictionary=w.ports[str(dest)]
 var pending:Dictionary=w.jobs.get(str(dest),{})
 var budget:int=customer.credits-(0 if pending.is_empty() else w.purchase_total(pending))
 while count>0:
  var supplies:int=count*w.goods_unit_price(0,w.exportable(home,0))
  var reward:int=w.company_fee(home,dest,count)
  if budget>=supplies+reward:return {"dest":dest,"units":count,"raw":supplies,"pay":reward}
  count-=1
 return {}

func book_shift(w,site:int,offer:Dictionary,delegate:bool) -> bool:
 if offer.is_empty() or offer!=quote(w,offer.get("dest",-1)):return false
 if delegate:
  if not book.hand or mini(book.limit,book.cash)<SHIFT:return false
 elif site!=book.home:return false
 var source:Dictionary=w.ports[str(book.home)]
 source.stock[0]-=offer.units
 source.credits+=offer.raw
 w.ports[str(offer.dest)].credits-=offer.raw+offer.pay
 book.order=offer.duplicate()
 book.order.merge({"stage":"packing" if delegate else "ready","due":0,"spent":0})
 if delegate:
  book.cash-=SHIFT;source.credits+=SHIFT
  book.order.due=w.now+maxi(15,35-int(book.shifts))
  book.order.spent=SHIFT
  note(w,"%s · packing −%d cr"%[person("hand").name,SHIFT])
 else:note(w,"Packed × %d · %s"%[offer.units,R.CONTACTS[offer.dest].name])
 return true

func carry(w,site:int) -> bool:
 if book.is_empty() or site!=book.home or not book.flight.is_empty():return false
 if book.order.get("stage","")=="ready":
  book.order.stage="aboard";note(w,"Loaded into your cold locker")
 elif aboard():
  book.order.stage="ready";note(w,"Returned to cold store")
 else:return false
 return true

func deliver(w,site:int) -> bool:
 if not aboard() or site!=book.order.dest:return false
 settle(w,false)
 return true

func settle(w,delegated:bool) -> void:
 var order:Dictionary=book.order
 w.ports[str(order.dest)].stock[0]+=order.units
 book.cash+=order.pay
 book.sold+=order.units
 if delegated:book.runs+=1
 note(w,"%s · %s +%d cr"%[person("pilot").name if delegated else "You",R.CONTACTS[order.dest].name,order.pay])
 w.report(order.dest,"%s delivered %s × %d to %s."%[MARKS[book.mark],w.product_name(book.home,0),order.units,R.CONTACTS[order.dest].name])
 book.order={}

func estimate(w,store) -> Dictionary:
 if book.is_empty() or book.order.get("stage","")!="ready" or not book.flight.is_empty():return {}
 for hull:String in store.parked:
  if hull==store.model or hull not in Fleet.MODELS:continue
  var index:int=store.BERTH_KEYS.find(store.parked[hull].berth)
  if index<0:continue
  var yard:int=R.BERTH_CONTACT[index]
  if not w.is_yard(yard) or R.CONTACTS[yard].sector!=R.CONTACTS[book.home].sector:continue
  var out:int=w.leg_fuel(yard,book.home)+w.leg_fuel(book.home,book.order.dest)
  var fuel:int=out+w.leg_fuel(book.order.dest,yard)
  var price:int=PILOT+fuel*w.ports[str(yard)].pump_price
  var reason:=""
  if not book.pilot:reason="Hire a pilot at your home port."
  elif price+book.order.spent>book.limit:reason="Raise the spending cap for this order."
  elif price>book.cash:reason="Deposit %d cr to cover the trip."%(price-book.cash)
  elif w.pump_stock(yard)<fuel:reason="Wait for fuel at "+R.CONTACTS[yard].name
  return {"hull":hull,"yard":yard,"fuel":fuel,"cost":price,"reason":reason}
 return {}

func dispatch(w,store,plan:Dictionary) -> bool:
 if plan.is_empty() or plan!=estimate(w,store) or plan.reason!="":return false
 var yard:Dictionary=w.ports[str(plan.yard)]
 yard.fuel-=plan.fuel;yard.credits+=plan.cost
 book.cash-=plan.cost
 book.order.spent+=plan.cost
 book.flight={"hull":plan.hull,"yard":plan.yard}
 leg(w,"pickup",plan.yard,book.home)
 note(w,"%s · pilot & fuel −%d cr"%[Fleet.MODELS[plan.hull].title,plan.cost])
 return true

func leg(w,phase:String,origin:int,target:int) -> void:
 var f:Dictionary=book.flight
 f.phase=phase;f.origin=origin;f.target=target;f.start=w.now
 f.duration=maxi(6,ceili(w.distance_between(origin,target)/R.CRUISE_SPEED))
 f.offset=0

func recall(w) -> bool:
 var f:Dictionary=book.get("flight",{})
 if f.get("phase","") not in ["pickup","outbound"]:return false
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
  note(w,"Cold store ready · %s × %d"%[w.product_name(book.home,0),o.units])
 var f:Dictionary=book.flight
 if f.is_empty() or w.now-f.start+f.offset<f.duration:return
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

func track(w,sector:int) -> Dictionary:
 if assigned()=="" or R.CONTACTS[book.home].sector!=sector:return {}
 var f:Dictionary=book.flight
 var a:Vector3=w.port_position(f.origin,41)
 var b:Vector3=w.port_position(f.target,41)
 var t:float=clampf((w.now+w.fraction-f.start+f.offset)/f.duration,0,1)
 return {"from":a.lerp(b,t),"end":b,"duration":f.duration*(1.-t),"rotation":null,"kind":"captain",
  "name":MARKS[book.mark]+" · "+person("pilot").name,"role":Fleet.MODELS[f.hull].title,
  "assigned":true,"industrial":f.hull==Fleet.INDUSTRIAL,"status":"To "+R.CONTACTS[f.target].name,"port":f.target}

# An unstaffed campaign has no company entry. A malformed one must neither
# release a hull to its owner nor mint another delivery on the next tick.
static func number(v:Variant,lo:int,hi:int) -> bool:
 return (v is int or v is float) and v>=lo and v<=hi and v==int(v)

static func valid(b:Variant,now:int,ports:Dictionary,districts:Dictionary) -> bool:
 if not b is Dictionary:return false
 if b.is_empty():return true
 if not number(b.get("home"),0,R.CONTACTS.size()-1) or districts.get(int(b.home),{}).get("output",-1)!=0:return false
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
  if not number(o.get("units"),1,2) or not number(o.get("raw"),3*int(o.units),6*int(o.units)):return false
  if not number(o.get("pay"),1,1000) or not number(o.get("spent"),0,LIMITS.back()):return false
  if stage not in ["packing","ready","aboard","transit"]:return false
  if stage=="packing":
   if not b.hand or o.spent!=SHIFT or not number(o.get("due"),now+1,now+35):return false
  elif not number(o.get("due"),0,0):return false
 if f.is_empty():return stage!="transit"
 if not o.is_empty() and o.spent<PILOT:return false
 if not b.pilot or not f.get("hull") is String or not Fleet.MODELS.has(f.hull):return false
 for k in ["yard","origin","target"]:
  if not number(f.get(k),0,R.CONTACTS.size()-1) or int(f[k]) not in ports or R.CONTACTS[int(f[k])].sector!=R.CONTACTS[int(b.home)].sector:return false
 if not R.CONTACTS[int(f.yard)].get("shipyard",false):return false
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
