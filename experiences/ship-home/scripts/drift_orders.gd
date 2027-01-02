# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A watch advertises work on actual drift contacts. Persist only the contract
## identity and proofs. The station's escrow is part of the regional money supply.
const Pay=preload("drift_pay/commission.gd")
const R=preload("egregore_regions.gd")
const G=preload("drift_generator.gd")
const Signals=preload("signal_quests.gd")
const RadioClaims=preload("drift_pay/radio_claims.gd")
const Ore=preload("drift_pay/ore.gd")
const SHIFT:=Ore.SHIFT
const CREW:="drift-rescue"
const TYPES:={
 "rescue":["Missing crew","user","We’ve located the escape pod. Get the crew out and bring them back here.",32],
 "recorder":["Flight recorder","scan","Our archive is missing one flight. Download the last log from the recorder.",23],
 "power":["Restore power","work","The exit lights are out. Hold the repair tool on each of the two faults.",34],
 "assay":["Rare minerals","ore","We need fresh samples for the assay. Extract a crystal from each marked rock.",28],
 "mining":["Ore for the yard","ore","Mine fresh ore for the yard.",0]}
const SAMPLES:=2 # Regional commodity index used in the hull alloy recipe.
const MINERALS:=["Iridium","Osmium","Palladium"]
var job:Dictionary={}
var done:=0
var receipts:Dictionary={}
var _terms:Dictionary={}
var _shown:Dictionary={}
var _reserved_id:=""

static func station(port:int) -> bool:
 return port in R.PORT_CONTACT and R.CONTACTS[port].kind=="station"

static func yard(port:int) -> bool:
 return R.services_hulls(port) and R.CONTACTS[port].kind=="island"

static func office(port:int,family:String) -> bool:
 if family=="mining":return Ore.is_yard(port)
 return station(port) or (family=="assay" and yard(port))

static func pick(key:String,count:int) -> int:
 return mini(count-1,int(G.Seed.sample(key)*count))

static func _local(order:Dictionary)->int:
 if order.family=="mining":return Ore.station(order)
 if order.slot<0:return Signals.Radio.local(order)
 return TYPES[order.family][3]+ceili(order.distance/2000.)+order.seats*4+order.steps.size()*3

static func plan(port:int,watch:int,family:String,revision:=Pay.Rate.REVISION,units:=0) -> Dictionary:
 if not TYPES.has(family) or not office(port,family):return {}
 if family=="mining":return Ore.plan(port,watch,units) if revision in [Pay.Rate.V2,Pay.Rate.REVISION] else {}
 if yard(port) and (watch<0 or revision not in [Pay.Rate.V2,Pay.Rate.REVISION]):return {}
 if watch<0:return Signals.plan(port,watch,family,revision)
 if revision not in [1,Pay.Rate.V2,Pay.Rate.REVISION]:return {}
 var origin:Dictionary=R.CONTACTS[port]
 var key:="orbital/v1/%d/%d/%s"%[port,watch,family]
 var belt:=family=="assay"
 var pool:=[]
 for id:int in R.DRIFT_CONTACT:
  var row:Dictionary=R.CONTACTS[id]
  if row.sector==origin.sector and (row.kind=="belt")==belt:pool.append(id)
 if pool.is_empty():return {}
 # Keep every old station seed intact. Island labs follow the stations,
 # even where the yard happens to be listed first on the chart.
 var offset:=0
 var annex:=yard(port)
 var earlier:=true
 for peer in R.PORT_CONTACT:
  if peer==port:earlier=false
  if R.CONTACTS[peer].sector!=origin.sector:continue
  if station(peer) and (earlier or annex):offset+=1
  elif earlier and annex and yard(peer):offset+=1
 var rotation:=pick("orbital/v1/%d/%d/%s"%[R.GATE_CONTACT[origin.sector],watch,family],pool.size())
 var target:int=pool[(rotation+offset)%pool.size()]
 var contact:Dictionary=R.CONTACTS[target]
 var layout:Dictionary=contact.plan
 var seats:=1+pick(key+"/crew",2) if family=="rescue" else 0
 var steps:=[]
 if belt:
  var mineral:String=MINERALS[pick(key+"/ore",MINERALS.size())]
  # Separate mineral seams on otherwise barren rocks. Never replace a public deposit.
  var available:Array=layout.rocks.filter(func(rock):return not layout.nodes.has(rock))
  for i in 2+pick(key+"/sites",2):
   if available.is_empty():return {}
   var rock:Dictionary=available.pop_at(pick(key+str(i),available.size()))
   steps.append({"point":rock.at,"radius":rock.radius,"label":mineral,"rock":rock.key})
 else:
  var rooms:=[]
  for cell:Vector3i in layout.rooms:
   if cell.x!=0:rooms.append(cell)
  for i in (2 if family=="power" else 1):
   if rooms.is_empty():return {}
   var preferred:=rooms.filter(func(cell):return layout.rooms[cell] in (["Coolant","Exchange"] if i==0 else ["Relay","Stores"]))
   var candidates:=preferred if family=="power" and not preferred.is_empty() else rooms
   var cell:Vector3i=candidates[pick(key+"/bay"+str(i),candidates.size())]
   rooms.erase(cell)
   var label:String={"rescue":"Escape pod","recorder":"Flight recorder","power":"Bus coupler" if i==0 else "Auxiliary relay"}[family]
   steps.append({"cell":cell,"point":G.ENTRY+Vector3(cell)*G.STEP+Vector3(0,0,-4.25),
    "radius":.65,"label":label,"room":"D%02d  /  %s"%[cell.y+1,layout.rooms[cell]]})
 var distance:float=origin.p.distance_to(contact.p)
 var order:={"id":key,"family":family,"slot":watch,"port":port,"target":target,"steps":steps,
  "seats":seats,"title":TYPES[family][0],"symbol":TYPES[family][1],"distance":distance}
 order.fee=_local(order) if revision==1 else Pay.Rate.price(order,revision)
 return order

func collected() -> int:
 if job.is_empty():return 0
 var n:=0
 for i in job.steps.size():
  if not pending(i):n+=1
 return n

func ready() -> bool:
 return not job.is_empty() and done==(1<<job.steps.size())-1

func destination() -> int:
 if job.is_empty():return -1
 return job.port if ready() else job.target

func pending(i:int) -> bool:
 return not job.is_empty() and i>=0 and i<job.steps.size() and (done & (1<<i))==0

func actionable(i:int) -> bool:
 return pending(i) and (job.slot>=0 or done==(1<<i)-1)

static func receipt_key(offer:Dictionary) -> String:
 # Decoded jobs may be accepted out of order. Keep station high-water marks
 # but give each radio incident a receipt of its own.
 var key:=str(offer.port)+"/"+str(offer.family)
 return "signal/"+key+"/"+str(Signals.cycle(offer.slot)) if offer.slot<0 else key

static func serial(offer:Dictionary) -> int:
 return Signals.cycle(offer.slot) if offer.slot<0 else int(offer.slot)

func paid(offer:Dictionary) -> bool:
 var row:Dictionary=receipts.get(receipt_key(offer),{})
 return not row.is_empty() and serial(row)>=serial(offer)

func covered(offer:Dictionary)->bool:
 return RadioClaims.covered(offer,receipts,SHIFT,plan)

# A qualified captain can still take the original assignment when a
# sponsor cannot pay for a study. Never replace an already chosen offer.
static func signal_quote(w,base:Dictionary)->Dictionary:
 if not Signals.Radio.qualified(w,base):return base
 var study:=Signals.Radio.study(base,Signals.Radio.STUDY_V1)
 return base if Pay.terms(w,study,_local(study)).is_empty() else study

# A foundry reserves shelf space when the pilot signs. A later shipment
# can change an unsigned card, never an accepted job or its price.
func incoming(port:int,good:int) -> int:
 if good!=SAMPLES or job.get("family")!="mining" or job.port!=port:return 0
 return job.units

func _needed(w,offer:Dictionary) -> bool:
 return offer.family!="mining" or offer.units<=Ore.requested(w,offer.port)

func funded(w,offer:Dictionary) -> bool:
 if not _needed(w,offer):return false
 if offer.slot<0 and offer.family=="recorder":
  if signal_quote(w,plan(offer.port,offer.slot,offer.family))!=offer:return false
 return not covered(offer) and not Pay.terms(w,offer,_local(offer)).is_empty()

func blocked(w,offer:Dictionary)->String:
 if not job.is_empty():return Pay.t("Finish the current assignment first.")
 if paid(offer):return Pay.t("Already paid.")
 if offer.family=="mining" and not w.devices.online():return Pay.OreWords.module_hint()
 if covered(offer):return RadioClaims.reason()
 if not _needed(w,offer):return preload("game_language.gd").t("Dispatch changed   ·   Check current offers","station")
 if Pay.terms(w,offer,_local(offer)).is_empty():return Pay.t("No funds for this assignment yet.")
 if offer.seats>w.seat_limit-w.passengers():return Pay.t("Free %d seats first.")%offer.seats
 return ""

func offers(w,port:int,include_blocked:=false) -> Array:
 if not job.is_empty() or not R.services_hulls(port) or not w.ports.has(str(port)):return []
 var list:=[]
 var watch:=int(w.now/SHIFT)
 for family in TYPES:
  if receipts.get(str(port)+"/"+family,{}).get("slot",-1)>=watch:continue
  var units:=Ore.requested(w,port) if family=="mining" else 0
  var order:=plan(port,watch,family,Pay.Rate.REVISION,units)
  if not order.is_empty() and (include_blocked or funded(w,order)):list.append(order)
 return list

# Only the open station board may honour a card across a change of watch.
# A map query, a raw expired ID or an old save cannot pin an offer.
func board_offers(w,port:int)->Array:
 _shown.clear()
 var rows:=offers(w,port,true)
 for row:Dictionary in rows:_shown[row.id]=row
 return rows

func accept_shown(w,port:int,row:Dictionary)->bool:
 if not is_same(_shown.get(row.get("id")),row) or row.get("port")!=port:return false
 if not TYPES.has(row.get("family")) or not integer(row.get("slot"),int(w.now/SHIFT)):return false
 if not integer(row.get("units",0),Ore.MAX_UNITS):return false
 var order:=plan(port,row.slot,row.family,Pay.Rate.REVISION,int(row.get("units",0)))
 return order==row and _reserve(w,order)

func accept(w,port:int,id:String) -> bool:
 for offer in offers(w,port):
  if offer.id==id:return _reserve(w,offer)
 return false

func accept_signal(w,id:String,shown:Dictionary={}) -> bool:
 for packet in w.calls.inbox(w):
  if packet.plan.get("id")!=id:continue
  if not integer(packet.get("cycle"),int(w.now/Signals.PERIOD)) or not integer(packet.get("region"),R.NAMES.size()-1):return false
  var key:="%d/%d"%[packet.region,packet.cycle]
  if w.calls.heard.get(key)!=packet.cycle:return false
  var source:=Signals.origin(packet.region,packet.cycle)
  if source.is_empty():return false
  var fresh:=plan(source.port,Signals.slot(packet.cycle),source.family)
  fresh=signal_quote(w,fresh)
  if not shown.is_empty() and fresh!=shown:return false
  return not fresh.is_empty() and fresh==packet.plan and _reserve(w,fresh)
 return false

func _reserve(w,offer:Dictionary) -> bool:
 if w.orbital!=self or not job.is_empty() or paid(offer) or offer.seats>w.seat_limit-w.passengers():return false
 if covered(offer) or not _needed(w,offer):return false
 if offer.family=="mining" and not w.devices.online():return false
 var signed:=Pay.terms(w,offer,_local(offer))
 if signed.is_empty() or not Pay.take(w,offer.port,signed):return false
 _terms=signed
 job=offer.duplicate(true);done=0
 _reserved_id=job.id
 _shown.clear()
 return true

func _intact(w)->bool:
 if w.orbital!=self or job.is_empty() or job.id!=_reserved_id or paid(job):return false
 var revision:=int(_terms.get("v",1))
 var original:=plan(job.port,job.slot,job.family,revision,job.get("units",0))
 if job.family=="mining" and not Pay.valid(_terms,job,_local(job)):return false
 if job.has("study_v"):
  if _terms.is_empty():return false
  original=Signals.Radio.study(original,job.study_v,revision)
 return job==original and (_terms.is_empty() or _terms.fee==job.fee)

func release(w,id:String) -> bool:
 if job.is_empty() or job.id!=id or done!=0 or not _intact(w):return false
 if _terms.is_empty():w.ports[str(job.port)].credits+=job.fee
 else:Pay.refund(w,job.port,_terms)
 if job.slot<0:w.calls.defer_call(job)
 elif w.get("finance"):w.finance.cancel_flight()
 job={};_terms={};_reserved_id=""
 return true

func prove(w,id:String,target:int,i:int) -> bool:
 # Commodity lots are packed only by a successful EVA extraction.
 if job.get("family")=="mining":return false
 if not actionable(i) or job.id!=id or job.target!=target or not _intact(w):return false
 if job.seats>0 and i==job.steps.size()-1 and not w.embark_party(CREW,R.CONTACTS[target].name+" crew",job.seats):return false
 done|=1<<i
 return true

static func deposit(row:Dictionary) -> int:
 # Only saved evidence can change the amount printed on a receipt.
 return preload("yard_finance/additional.gd").orbit_fact(row).get("deposit",row.paid)

static func paid_notice(order:Dictionary,credit:int) -> String:
 var caption:=Pay.OreWords.title(order) if order.family=="mining" else (preload("signal_tales/words.gd").t(order.outcome) if order.has("outcome") else Pay.Language.t(order.title,"payday"))
 return Pay.Language.t("%s  ·  Paid +%d cr","station")%[caption,credit]

func arrival_notice(order:Dictionary,now:int,original:String) -> String:
 if original.is_empty() or order.is_empty():return original
 var row:Dictionary=receipts.get(receipt_key(order),{})
 if row.get("at")!=now or row.get("slot")!=order.slot or row.get("port")!=order.port \
   or row.get("family")!=order.family or row.get("paid")!=order.fee:return original
 return paid_notice(order,deposit(row))

func land(w,port:int) -> String:
 if not ready() or port!=job.port or not _intact(w):return ""
 if job.seats>0 and (not _crew_matches(job,w.guest_parties.get(CREW)) or not w.disembark_party(CREW)):return ""
 if job.family=="mining":
  if w.stock_room(port,SAMPLES)<0:return ""
  w.ports[str(port)].stock[SAMPLES]+=job.units
 # An assay pays for sampling distinct seams, even if another captain
 # has filled the stores in the meantime. Only retain usable material.
 if job.family=="assay" and yard(port):
  var keep:=mini(job.steps.size(),mini(w.supply_gap(port,SAMPLES),w.stock_room(port,SAMPLES)))
  if keep>0:w.ports[str(port)].stock[SAMPLES]+=keep
 w.record.orbit(job,w.now)
 w.captain_credits+=job.fee
 var receipt:={"port":port,"slot":job.slot,"family":job.family,"paid":job.fee,"at":w.now}
 if not _terms.is_empty():receipt.pay=_terms.duplicate()
 if job.has("study_v"):receipt.study_v=job.study_v
 if job.family=="mining":receipt.units=job.units
 RadioClaims.remember(receipt,receipts.get(receipt_key(job),{}))
 receipts[receipt_key(job)]=receipt
 var message:=paid_notice(job,job.fee)
 job={};done=0;_terms={};_reserved_id=""
 return message

# Restored emergency lighting has half an hour of backup charge after handover.
func powered(target:int,now:int) -> bool:
 if ready() and job.family=="power" and job.target==target:return true
 for row in receipts.values():
  if row.family=="power" and now-row.at<SHIFT and plan(row.port,row.slot,"power").target==target:return true
 return false

func save() -> Dictionary:
 if job.is_empty() and receipts.is_empty():return {}
 var active:={}
 if not job.is_empty():active={"port":job.port,"slot":job.slot,"family":job.family,"done":done,"id":job.id}
 if not _terms.is_empty():active.pay=_terms.duplicate()
 if job.has("study_v"):active.study_v=job.study_v
 if job.get("family")=="mining":active.units=job.units
 return {"active":active,"receipts":receipts.duplicate(true)}

static func integer(value:Variant,limit:int) -> bool:
 return (value is int or value is float) and value>=0 and value<=limit and int(value)==value

static func recover(v:Variant,now:int) -> Dictionary:
 if not v is Dictionary or not integer(v.get("port"),R.CONTACTS.size()-1) or not R.services_hulls(int(v.port)):return {}
 if not v.get("family") is String or not TYPES.has(v.family):return {}
 var stamp:Variant=v.get("slot")
 if not integer(stamp,int(now/SHIFT)):
  if not (stamp is int or stamp is float) or stamp>=0 or not integer(-1-stamp,int(now/Signals.PERIOD)):return {}
 if (v.family=="mining")!=v.has("units") or not integer(v.get("units",0),Ore.MAX_UNITS):return {}
 # Unstamped jobs retain the original station or radio promise.
 if not v.has("pay"):
  if v.has("study_v"):return {}
  return plan(int(v.port),int(v.slot),v.family,1)
 if not v.pay is Dictionary or not Pay.Rate.has_escrow(v.pay.get("v")):return {}
 var revision:=int(v.pay.v)
 var offer:=plan(int(v.port),int(v.slot),v.family,revision,int(v.get("units",0)))
 if stamp<0 and (offer.is_empty() or not Signals.issued(offer)):return {}
 if v.has("study_v"):offer=Signals.Radio.study(offer,v.study_v,revision)
 if offer.is_empty() or not Pay.valid(v.pay,offer,_local(offer)):return {}
 return offer

static func _crew_matches(offer:Dictionary,party:Variant)->bool:
 return party is Dictionary and party.get("seats")==offer.seats and not party.has("ticket") and party.get("title")==R.CONTACTS[offer.target].name+" crew"

# Negative means invalid. Otherwise return the exact amount held for this captain.
static func escrow(v:Variant,now:int,parties:Dictionary) -> int:
 if not v is Dictionary:return -1
 var rows:Variant=v.get("receipts",{})
 if not rows is Dictionary or rows.size()>R.PORT_CONTACT.size()*TYPES.size()+R.NAMES.size()*(1+int(now/Signals.PERIOD)):return -1
 var normalized:={}
 for key in rows:
  var r:Variant=rows[key]
  var past:=recover(r,now)
  if past.is_empty() or r.get("paid")!=past.fee or not RadioClaims.valid(r):return -1
  var canonical:=receipt_key(past)
  if key!=canonical and (past.slot>=0 or key!="signal/%d/%s"%[past.port,past.family]):return -1
  if normalized.has(canonical):return -1
  normalized[canonical]=past
  if not integer(r.get("at"),now) or r.at<serial(past)*(Signals.PERIOD if past.slot<0 else SHIFT):return -1
 var current:Variant=v.get("active",{})
 if not current is Dictionary:return -1
 if current.is_empty():return -1 if parties.has(CREW) else 0
 var offer:=recover(current,now)
 if offer.is_empty() or current.get("id")!=offer.id or not integer(current.get("done"),(1<<offer.steps.size())-1):return -1
 var previous:Dictionary=normalized.get(receipt_key(offer),{})
 if not previous.is_empty() and serial(previous)>=serial(offer):return -1
 var mask:=int(current.done)
 if (offer.slot<0 or offer.family=="mining") and (mask & (mask+1))!=0:return -1
 if offer.seats>0 and mask==(1<<offer.steps.size())-1:
  if not _crew_matches(offer,parties.get(CREW)):return -1
 elif parties.has(CREW):return -1
 return offer.fee

func restore(v:Dictionary) -> void:
 var active:Dictionary=v.get("active",{})
 _shown.clear()
 job={} if active.is_empty() else recover(active,2147483647)
 _reserved_id=job.get("id","")
 _terms=Pay.normalize(active.pay) if not job.is_empty() and active.has("pay") else {}
 done=int(active.get("done",0))
 receipts={}
 for row in v.get("receipts",{}).duplicate(true).values():
  for k in ["port","at","paid","slot"]:row[k]=int(row[k])
  if row.has("pay"):row.pay=Pay.normalize(row.pay)
  if row.has("units"):row.units=int(row.units)
  if row.has("prior"):
   for i in row.prior.size():row.prior[i]=int(row.prior[i])
  receipts[receipt_key(row)]=row
