# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local incident per window. No station offers are rebroadcast.
const R=preload("egregore_regions.gd")
const Orders=preload("drift_orders.gd")
const Signals=Orders.Signals
const PERIOD:=Signals.PERIOD
const WINDOW:=240
const RANGE_M:=2600.
const CALLS:=Signals.CALLS
var heard:Dictionary={}
var answered:Dictionary={}
var candidate:Dictionary={}

static func broadcast(region:int,cycle:int,fleet:Dictionary) -> Dictionary:
 var ports:=R.PORT_CONTACT.filter(func(id):return Orders.station(id) and R.CONTACTS[id].sector==region)
 if ports.is_empty():return {}
 var seed_key:="signal/v1/%d/%d"%[region,cycle]
 var family:String=CALLS.keys()[(cycle+Orders.pick("band/"+str(region),CALLS.size()))%CALLS.size()]
 var port:int=ports[Orders.pick(seed_key+"/port",ports.size())]
 var plan:=Signals.plan(port,Signals.slot(cycle),family)
 if plan.is_empty():return {}
 var source:int=plan.target
 if family=="power":
  var relays:=fleet.keys().filter(func(id):return R.CONTACTS[id].sector==region)
  if not relays.is_empty():source=relays[Orders.pick(seed_key+"/relay",relays.size())]
 return {"cycle":cycle,"region":region,"until":cycle*PERIOD+WINDOW,"source":source,"plan":plan}

static func available(w,packet:Dictionary) -> bool:
 if packet.is_empty() or w.now>=packet.until or w.now<packet.cycle*PERIOD:return false
 return w.orbital.job.get("id")!=packet.plan.id and not w.orbital.paid(packet.plan)

# A carrier can be heard from the incident, its sender or a hailed relay.
# Only a manual lock adds it to the existing save. Never book a job here.
func carrier(a) -> Dictionary:
 var w=a.world
 if not a.enabled[2] or a.transit>0 or w.now%PERIOD>=WINDOW:return {}
 var region:int=a.sector
 if heard.has(str(region)) or answered.has(str(region)):return {}
 var cycle:=int(w.now/PERIOD)
 if candidate.get("cycle")!=cycle or candidate.get("region")!=region:candidate=broadcast(region,cycle,w.FLEET)
 if not available(w,candidate):return {}
 var distance:float=a.range_to(candidate.plan.target)
 if a.contact_present(candidate.source):distance=minf(distance,a.range_to(candidate.source))
 # The local rescue net repeats the carrier, never its contents.
 distance=minf(distance,a.range_to(candidate.plan.port))
 var relay:int=a.received_from
 if w.FLEET.has(relay) and R.CONTACTS[relay].sector==region and a.contact_present(relay) and a.range_to(relay)<=a.HAIL_RANGE:
  distance=minf(distance,a.range_to(relay))
 if distance>RANGE_M:return {}
 return {"key":candidate.plan.id,"kind":"request","tone":candidate.plan.family,"distance":distance,"reach":RANGE_M}

func decode(a,key:String) -> bool:
 if carrier(a).get("key")!=key:return false
 heard[str(a.sector)]=candidate.cycle
 return true

func expire(w) -> void:
 if w.now%PERIOD!=WINDOW:return
 for key in heard:
  var packet:=broadcast(int(key),heard[key],w.FLEET)
  if packet.is_empty():continue
  var job:Dictionary=packet.plan
  if job.id==w.orbital.job.get("id") or w.orbital.paid(job):continue
  w.report(packet.source,R.CONTACTS[packet.source].name+" · "+CALLS[job.family][1])
 heard.clear();answered.clear()

func inbox(w) -> Array:
 var result:=[]
 for key in heard:
  var packet:=broadcast(int(key),heard[key],w.FLEET)
  if available(w,packet):result.append(packet)
 return result

func answer(w,id:String,take:bool) -> bool:
 for packet in inbox(w):
  if packet.plan.id!=id:continue
  if take and not w.orbital.accept_signal(w,id):return false
  var key:=str(packet.region)
  answered[key]=packet.cycle
  heard.erase(key)
  return true
 return false

func accept(w,id:String) -> bool:
 return answer(w,id,true)

func snapshot() -> Dictionary:
 var result:={}
 for key in heard:result[key]={"cycle":heard[key],"status":"decoded"}
 for key in answered:result[key]={"cycle":answered[key],"status":"answered"}
 return result

static func valid(data:Variant,now:int) -> bool:
 if not data is Dictionary or data.size()>R.NAMES.size():return false
 for key in data:
  if not key is String or str(key.to_int())!=key or key.to_int()<0 or key.to_int()>=R.NAMES.size():return false
  var tick:Variant=data[key]
  if tick is Dictionary:
   if tick.get("status") not in ["decoded","answered"]:return false
   tick=tick.get("cycle")
  if not Orders.integer(tick,int(now/PERIOD)) or int(tick)!=int(now/PERIOD) or now%PERIOD>=WINDOW:return false
 return true

func restore(data:Dictionary) -> void:
 heard.clear();answered.clear();candidate={}
 for key in data:
  # Older numbers were station adverts. They cannot unlock a new incident.
  if not data[key] is Dictionary:continue
  if data[key].status=="decoded":heard[key]=int(data[key].cycle)
  else:answered[key]=int(data[key].cycle)
