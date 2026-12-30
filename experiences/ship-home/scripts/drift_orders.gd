# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A watch advertises work on actual drift contacts. Persist only the contract
## identity and proofs. The station's escrow is part of the regional money supply.
const R=preload("egregore_regions.gd")
const G=preload("drift_generator.gd")
const Signals=preload("signal_quests.gd")
const SHIFT:=1800
const CREW:="drift-rescue"
const TYPES:={
 "rescue":["Missing crew","user","We’ve located the escape pod. Get the crew out and bring them back here.",32],
 "recorder":["Flight recorder","scan","Our archive is missing one flight. Download the last log from the recorder.",23],
 "power":["Restore power","work","The exit lights are out. Hold the repair tool on each of the two faults.",34],
 "assay":["Rare minerals","ore","We need fresh samples for the assay. Extract a crystal from each marked rock.",28]}
const MINERALS:=["Iridium","Osmium","Palladium"]
var job:Dictionary={}
var done:=0
var receipts:Dictionary={}

static func station(port:int) -> bool:
 return port in R.PORT_CONTACT and R.CONTACTS[port].kind=="station"

static func pick(key:String,count:int) -> int:
 return mini(count-1,int(G.Seed.sample(key)*count))

static func plan(port:int,watch:int,family:String) -> Dictionary:
 if watch<0:return Signals.plan(port,watch,family)
 var origin:Dictionary=R.CONTACTS[port]
 var key:="orbital/v1/%d/%d/%s"%[port,watch,family]
 var belt:=family=="assay"
 var pool:=[]
 for id in range(R.settled.size(),R.RAID_START):
  var row:Dictionary=R.CONTACTS[id]
  if row.sector==origin.sector and (row.kind=="belt")==belt:pool.append(id)
 if pool.is_empty():return {}
 # Each port within a region gets a different distress site for this watch.
 # The coordinating gate rotates the assignment between the local stations.
 var office:=0
 for peer in R.PORT_CONTACT:
  if peer==port:break
  if station(peer) and R.CONTACTS[peer].sector==origin.sector:office+=1
 var rotation:=pick("orbital/v1/%d/%d/%s"%[R.GATE_CONTACT[origin.sector],watch,family],pool.size())
 var target:int=pool[(rotation+office)%pool.size()]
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
 var fee:int=TYPES[family][3]+ceili(distance/2000.)+seats*4+steps.size()*3
 return {"id":key,"family":family,"slot":watch,"port":port,"target":target,"steps":steps,
  "fee":fee,"seats":seats,"title":TYPES[family][0],"symbol":TYPES[family][1],"distance":distance}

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

func funded(w,offer:Dictionary) -> bool:
 var key:=str(offer.port)
 if not w.ports.has(key):return false
 var freight:Dictionary=w.jobs.get(key,{})
 var reserve:int=0 if freight.is_empty() else w.purchase_total(freight)
 return w.ports[key].credits-reserve>=offer.fee

func offers(w,port:int) -> Array:
 if not job.is_empty() or not station(port) or not w.ports.has(str(port)):return []
 var list:=[]
 var watch:=int(w.now/SHIFT)
 for family in TYPES:
  if receipts.get(str(port)+"/"+family,{}).get("slot",-1)>=watch:continue
  var order:=plan(port,watch,family)
  if not order.is_empty() and funded(w,order):list.append(order)
 return list

func accept(w,port:int,id:String) -> bool:
 for offer in offers(w,port):
  if offer.id==id:return _reserve(w,offer)
 return false

func accept_signal(w,id:String) -> bool:
 for packet in w.calls.inbox(w):
  if packet.plan.id==id and packet.plan.slot<0:return _reserve(w,packet.plan)
 return false

func _reserve(w,offer:Dictionary) -> bool:
 if not job.is_empty() or paid(offer) or not funded(w,offer):return false
 if offer.seats>w.seat_limit-w.passengers():return false
 w.ports[str(offer.port)].credits-=offer.fee
 job=offer;done=0
 return true

func release(w,id:String) -> bool:
 if job.is_empty() or job.id!=id or done!=0:return false
 w.ports[str(job.port)].credits+=job.fee
 if job.slot<0:w.calls.defer_call(job)
 job={}
 return true

func prove(w,id:String,target:int,i:int) -> bool:
 if not actionable(i) or job.id!=id or job.target!=target:return false
 if job.seats>0 and i==job.steps.size()-1 and not w.embark_party(CREW,R.CONTACTS[target].name+" crew",job.seats):return false
 done|=1<<i
 return true

func land(w,port:int) -> String:
 if not ready() or port!=job.port:return ""
 if job.seats>0 and not w.disembark_party(CREW):return ""
 w.record.orbit(job,w.now)
 w.captain_credits+=job.fee
 receipts[receipt_key(job)]={"port":port,"slot":job.slot,"family":job.family,"paid":job.fee,"at":w.now}
 var message:=preload("game_language.gd").t("%s  ·  Paid +%d cr","station")%[preload("signal_tales/words.gd").t(job.outcome) if job.has("outcome") else preload("game_language.gd").t(job.title,"payday"),job.fee]
 job={};done=0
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
 return {"active":active,"receipts":receipts.duplicate(true)}

static func integer(value:Variant,limit:int) -> bool:
 return (value is int or value is float) and value>=0 and value<=limit and int(value)==value

static func recover(v:Variant,now:int) -> Dictionary:
 if not v is Dictionary or not integer(v.get("port"),R.CONTACTS.size()-1) or not station(int(v.port)):return {}
 if not v.get("family") is String or not TYPES.has(v.family):return {}
 var stamp:Variant=v.get("slot")
 if not integer(stamp,int(now/SHIFT)):
  if not (stamp is int or stamp is float) or stamp>=0 or not integer(-1-stamp,int(now/Signals.PERIOD)):return {}
 return plan(int(v.port),int(v.slot),v.family)

# Negative means invalid. Otherwise return the exact amount held for this captain.
static func escrow(v:Variant,now:int,parties:Dictionary) -> int:
 if not v is Dictionary:return -1
 var rows:Variant=v.get("receipts",{})
 if not rows is Dictionary or rows.size()>R.PORT_CONTACT.size()*TYPES.size()+R.NAMES.size()*(1+int(now/Signals.PERIOD)):return -1
 var normalized:={}
 for key in rows:
  var r:Variant=rows[key]
  var past:=recover(r,now)
  if past.is_empty() or r.get("paid")!=past.fee:return -1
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
 if offer.slot<0 and (mask & (mask+1))!=0:return -1
 if offer.seats>0 and mask==(1<<offer.steps.size())-1:
  var party:Variant=parties.get(CREW)
  if not party is Dictionary or party.get("seats")!=offer.seats or party.has("ticket") or party.get("title")!=R.CONTACTS[offer.target].name+" crew":return -1
 elif parties.has(CREW):return -1
 return offer.fee

func restore(v:Dictionary) -> void:
 var active:Dictionary=v.get("active",{})
 job={} if active.is_empty() else recover(active,2147483647)
 done=int(active.get("done",0))
 receipts={}
 for row in v.get("receipts",{}).duplicate(true).values():
  for k in ["port","at","paid","slot"]:row[k]=int(row[k])
  receipts[receipt_key(row)]=row
