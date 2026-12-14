# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same orbital assignment can reach a captain over the air or at its issuer.
## Only the interception is local. Price, evidence, passengers and escrow all
## remain in DriftOrders, so a relay cannot pay twice for the same incident.
const R=preload("egregore_regions.gd")
const Orders=preload("drift_orders.gd")
const PERIOD:=300
const WINDOW:=240
const RANGE_M:=2600.
const CALLS:={
 "rescue":["Distress beacon","A rescue tender recovered the crew."],
 "power":["Engineering request","A maintenance team took over the repair."],
 "recorder":["Unidentified signal","The transmission faded into static."],
 "assay":["Mineral burst","The short-lived mineral trace dispersed."]}
var heard:Dictionary={}
var candidate:Dictionary={}
var last_tick:=-1

static func broadcast(region:int,cycle:int,fleet:Dictionary) -> Dictionary:
 var ports:=R.PORT_CONTACT.filter(func(id):return Orders.station(id) and R.CONTACTS[id].sector==region)
 if ports.is_empty():return {}
 var watch:=int(cycle*PERIOD/Orders.SHIFT)
 var seed_key:="relay/v1/%d/%d"%[region,watch]
 var offset:=Orders.pick(seed_key,4)
 var index:=cycle%int(Orders.SHIFT/PERIOD)
 var family:String=CALLS.keys()[(index+offset)%4]
 var port:int=ports[(Orders.pick(seed_key+"/port",ports.size())+int(index/4))%ports.size()]
 var plan:=Orders.plan(port,watch,family)
 if plan.is_empty():return {}
 var source:int=plan.target
 if family in ["power","assay"]:
  var relays:=fleet.keys().filter(func(id):return R.CONTACTS[id].sector==region)
  source=port if relays.is_empty() else relays[Orders.pick(seed_key+"/ship/"+str(index),relays.size())]
 return {"cycle":cycle,"region":region,"until":cycle*PERIOD+WINDOW,"source":source,"plan":plan}

static func available(w,packet:Dictionary) -> bool:
 if packet.is_empty() or w.now>=packet.until or w.now<packet.cycle*PERIOD:return false
 var job:Dictionary=packet.plan
 return w.orbital.job.get("id")!=job.id and w.orbital.receipts.get(str(job.port)+"/"+job.family,{}).get("slot",-1)<job.slot

func receive(a,relay:=-1) -> String:
 var w=a.world
 if relay<0 and last_tick==w.now:return ""
 last_tick=w.now
 if not a.enabled[2] or a.transit>0 or a.f.mode!=a.f.Mode.FLYING or w.now%PERIOD>=WINDOW:return ""
 var cycle:=int(w.now/PERIOD)
 var region:int=a.sector
 if heard.has(str(region)):return ""
 if candidate.get("cycle")!=cycle or candidate.get("region")!=region:candidate=broadcast(region,cycle,w.FLEET)
 if not available(w,candidate):return ""
 if relay<0:
  if w.now<12 or minf(a.range_to(candidate.source),a.range_to(candidate.plan.target))>RANGE_M:return ""
 elif not w.FLEET.has(relay) or R.CONTACTS[relay].sector!=region or a.range_to(relay)>a.HAIL_RANGE:return ""
 heard[str(region)]=cycle
 return CALLS[candidate.plan.family][0]+"   ·   Computer / Signals"

func expire(w) -> void:
 if w.now%PERIOD!=WINDOW:return
 for key in heard:
  var packet:=broadcast(int(key),heard[key],w.FLEET)
  if packet.is_empty():continue
  var job:Dictionary=packet.plan
  if job.id==w.orbital.job.get("id") or w.orbital.receipts.get(str(job.port)+"/"+job.family,{}).get("slot",-1)>=job.slot:continue
  w.report(packet.source,R.CONTACTS[packet.source].name+" · "+CALLS[job.family][1])
 heard.clear()

func inbox(w) -> Array:
 var result:=[]
 for key in heard:
  var packet:=broadcast(int(key),heard[key],w.FLEET)
  if available(w,packet):result.append(packet)
 return result

func accept(w,id:String) -> bool:
 for packet in inbox(w):
  if packet.plan.id==id and w.orbital.accept(w,packet.plan.port,id):
   heard.erase(str(packet.region))
   return true
 return false

static func valid(data:Variant,now:int) -> bool:
 if not data is Dictionary or data.size()>R.NAMES.size():return false
 for key in data:
  if not key is String or str(key.to_int())!=key or key.to_int()<0 or key.to_int()>=R.NAMES.size():return false
  if not Orders.integer(data[key],int(now/PERIOD)) or int(data[key])!=int(now/PERIOD) or now%PERIOD>=WINDOW:return false
 return true

func restore(data:Dictionary) -> void:
 heard.clear();candidate={};last_tick=-1
 for key in data:heard[key]=int(data[key])
