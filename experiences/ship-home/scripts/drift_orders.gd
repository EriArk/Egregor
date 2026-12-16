# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A watch advertises work on actual drift contacts. Persist only the contract
## identity and proofs. The station's escrow is part of the regional money supply.
const R=preload("egregore_regions.gd")
const G=preload("drift_generator.gd")
const SHIFT:=1800
const CREW:="drift-rescue"
const TYPES:={
 "rescue":["Missing crew","user","Recover the crew from the marked escape pod.",32],
 "recorder":["Flight recorder","scan","Download the last flight log from the recorder.",23],
 "power":["Restore power","work","Hold the repair tool on both damaged systems.",34],
 "assay":["Rare minerals","ore","Gather fresh crystals from the marked rocks.",28]}
const MINERALS:=["Iridium","Osmium","Palladium"]
var job:Dictionary={}
var done:=0
var receipts:Dictionary={}

static func station(port:int) -> bool:
 return port in R.PORT_CONTACT and R.CONTACTS[port].kind=="station"

static func pick(key:String,count:int) -> int:
 return mini(count-1,int(G.Seed.sample(key)*count))

static func plan(port:int,watch:int,family:String) -> Dictionary:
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

func offers(w,port:int) -> Array:
 if not job.is_empty() or not station(port) or not w.ports.has(str(port)):return []
 var list:=[]
 var watch:=int(w.now/SHIFT)
 var freight:Dictionary=w.jobs.get(str(port),{})
 var remaining:int=w.ports[str(port)].credits-(0 if freight.is_empty() else w.purchase_total(freight))
 for family in TYPES:
  if receipts.get(str(port)+"/"+family,{}).get("slot",-1)>=watch:continue
  var order:=plan(port,watch,family)
  if not order.is_empty() and remaining>=order.fee:list.append(order)
 return list

func accept(w,port:int,id:String) -> bool:
 for offer in offers(w,port):
  if offer.id!=id:continue
  if offer.seats>w.seat_limit-w.passengers():return false
  w.ports[str(port)].credits-=offer.fee
  job=offer;done=0
  return true
 return false

func release(w,id:String) -> bool:
 if job.is_empty() or job.id!=id or done!=0:return false
 w.ports[str(job.port)].credits+=job.fee
 job={}
 return true

func prove(w,id:String,target:int,i:int) -> bool:
 if not pending(i) or job.id!=id or job.target!=target:return false
 if job.seats>0 and not w.embark_party(CREW,R.CONTACTS[target].name+" crew",job.seats):return false
 done|=1<<i
 return true

func land(w,port:int) -> String:
 if not ready() or port!=job.port:return ""
 if job.seats>0 and not w.disembark_party(CREW):return ""
 w.record.orbit(job,w.now)
 w.captain_credits+=job.fee
 receipts[str(port)+"/"+job.family]={"port":port,"slot":job.slot,"family":job.family,"paid":job.fee,"at":w.now}
 var message:="%s  ·  +%d credits"%[job.title,job.fee]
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
 if not integer(v.get("slot"),int(now/SHIFT)) or not v.get("family") is String or not TYPES.has(v.family):return {}
 return plan(int(v.port),int(v.slot),v.family)

# Negative means invalid. Otherwise return the exact amount held for this captain.
static func escrow(v:Variant,now:int,parties:Dictionary) -> int:
 if not v is Dictionary:return -1
 var rows:Variant=v.get("receipts",{})
 if not rows is Dictionary or rows.size()>R.PORT_CONTACT.size()*TYPES.size():return -1
 for key in rows:
  var r:Variant=rows[key]
  var past:=recover(r,now)
  if past.is_empty() or key!=str(past.port)+"/"+past.family or r.get("paid")!=past.fee:return -1
  if not integer(r.get("at"),now) or r.at<past.slot*SHIFT:return -1
 var current:Variant=v.get("active",{})
 if not current is Dictionary:return -1
 if current.is_empty():return -1 if parties.has(CREW) else 0
 var offer:=recover(current,now)
 if offer.is_empty() or current.get("id")!=offer.id or not integer(current.get("done"),(1<<offer.steps.size())-1):return -1
 if rows.get(str(offer.port)+"/"+offer.family,{}).get("slot",-1)>=offer.slot:return -1
 if offer.seats>0 and current.done!=0:
  var party:Variant=parties.get(CREW)
  if not party is Dictionary or party.get("seats")!=offer.seats or party.has("ticket") or party.get("title")!=R.CONTACTS[offer.target].name+" crew":return -1
 elif parties.has(CREW):return -1
 return offer.fee

func restore(v:Dictionary) -> void:
 var active:Dictionary=v.get("active",{})
 job={} if active.is_empty() else recover(active,2147483647)
 done=int(active.get("done",0))
 receipts=v.get("receipts",{}).duplicate(true)
 for row in receipts.values():
  for k in ["port","at","paid","slot"]:row[k]=int(row[k])
