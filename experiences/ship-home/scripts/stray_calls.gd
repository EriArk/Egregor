# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local incident per window. No station offers are rebroadcast.
const Filters=preload("radio_filters.gd")
const Siskin=preload("siskin/radio.gd")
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
var packets:Dictionary={}
# A single tuned link, separate from the public band and the decoded inbox.
var download:Filters

static func density(plan:Dictionary)->int:
 # Receiver timing also identifies an interrupted transfer in a save.
 return Signals.Radio.density(plan)

static func envelope(packet:Dictionary)->Dictionary:
 return {"key":packet.plan.id,"kind":"request","tone":packet.plan.family,
  "cycle":packet.cycle,"density":density(packet.plan)}

static func broadcast(region:int,cycle:int,fleet:Dictionary) -> Dictionary:
 var channel:=Signals.origin(region,cycle)
 if channel.is_empty():return {}
 var seed_key:="signal/v1/%d/%d"%[region,cycle]
 var family:String=channel.family
 var plan:=Orders.plan(channel.port,Signals.slot(cycle),family)
 if plan.is_empty():return {}
 var source:int=plan.target
 if family=="power":
  var relays:=fleet.keys().filter(func(id):return R.CONTACTS[id].sector==region)
  if not relays.is_empty():source=relays[Orders.pick(seed_key+"/relay",relays.size())]
 return {"cycle":cycle,"region":region,"until":cycle*PERIOD+WINDOW,"source":source,"plan":plan}

static func available(w,packet:Dictionary) -> bool:
 if packet.is_empty() or w.now>=packet.until or w.now<packet.cycle*PERIOD:return false
 return w.orbital.job.get("id")!=packet.plan.id and not w.orbital.paid(packet.plan) and not w.orbital.covered(packet.plan)

# A carrier can be heard from the incident, its sender or a hailed relay.
# Only a manual lock adds it to the existing save. Never book a job here.
func carrier(a) -> Dictionary:
 var w=a.world
 if not a.enabled[2] or a.transit>0 or w.now%PERIOD>=WINDOW:return {}
 var region:int=a.sector
 var cycle:=int(w.now/PERIOD)
 if heard.has(identity(region,cycle)) or answered.get(str(region))==cycle:return {}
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
 var row:=envelope(candidate)
 row.merge({"distance":distance,"reach":RANGE_M})
 return row

# The live carrier is discoverable before its content. Only a completed
# transfer for this exact incident can create a journal entry.
func link(a,filters:Filters)->bool:
 if download or filters.sector!=a.sector or filters.efficiency()<=0.:return false
 var row:=Siskin.carrier(a,RANGE_M) if filters.carrier==Siskin.KEY else carrier(a)
 if row.get("key")!=filters.carrier or filters.density!=row.density or filters.cycle!=row.cycle:return false
 download=filters
 return true

func connected(a)->bool:
 if not download or not a.enabled[2] or a.transit>0 or a.sector!=download.sector:return false
 # Range and beacon availability matter only up to the first received byte.
 return download.carrier!=Siskin.KEY or a.world.devices.online("radio-scanner")

func decode(a,filters:Filters) -> bool:
 if download!=filters or not connected(a) or not filters.complete():return false
 if filters.carrier==Siskin.KEY:
  var w=a.world
  if filters.sector!=Siskin.SECTOR or filters.density!=0 or filters.cycle<0:return false
  if Siskin.flight_cycle(w.siskin.book,w.now)!=filters.cycle:return false
  if not w.siskin.decode(w):return false
  download=null
  return true
 var packet:=broadcast(filters.sector,filters.cycle,a.world.FLEET)
 if packet.is_empty() or packet.plan.id!=filters.carrier or density(packet.plan)!=filters.density:return false
 var id:=identity(filters.sector,filters.cycle)
 if heard.has(id) or a.world.orbital.paid(packet.plan) or a.world.orbital.job.get("id")==filters.carrier:return false
 heard[id]=packet.cycle
 packets[id]=packet
 download=null
 return true

# The durable write owns both the link and its destination. A failed save
# leaves a complete buffer for the receiver's explicit retry action.
func commit(a,filters:Filters,save:Callable)->bool:
 var story:=filters.carrier==Siskin.KEY
 var previous:Dictionary=a.world.siskin.book.duplicate(true) if story else snapshot()
 if not decode(a,filters):return false
 filters.release()
 if save.call():return true
 if story:a.world.siskin.book.assign(previous)
 else:restore(previous)
 download=filters
 filters.retry=true
 return false

static func valid_link(data:Variant,now:int,fleet:Dictionary,heard_rows:Dictionary,book:Variant={})->bool:
 if not data is Dictionary:return false
 if data.is_empty():return true
 if not Orders.integer(data.get("sector"),R.NAMES.size()-1) or not Orders.integer(data.get("cycle"),int(now/PERIOD)):return false
 var region:=int(data.sector)
 var tick:=int(data.cycle)
 if data.has("key"):
  if not data.key is String or data.key!=Siskin.KEY or region!=Siskin.SECTOR:return false
  return Siskin.flight_cycle(book,now)==tick and Filters.valid(data,0)
 if heard_rows.has(identity(region,tick)) or (tick==int(now/PERIOD) and heard_rows.has(str(region))):return false
 var packet:=broadcast(region,tick,fleet)
 return not packet.is_empty() and Filters.valid(data,density(packet.plan))

func restore_link(data:Dictionary,fleet:Dictionary):
 download=null
 if data.is_empty():return
 if not Orders.integer(data.get("sector"),R.NAMES.size()-1) or not Orders.integer(data.get("cycle"),0x7fffffff):return
 var row:Dictionary
 if data.has("key"):
  if not data.key is String or data.key!=Siskin.KEY or data.sector!=Siskin.SECTOR:return
  row=Siskin.envelope(int(data.cycle))
 else:
  var packet:=broadcast(int(data.sector),int(data.cycle),fleet)
  if packet.is_empty():return
  row=envelope(packet)
 if not Filters.valid(data,row.density):return
 download=Filters.new()
 download.restore(row,data)

static func identity(region:int,cycle:int)->String:
 return "%d/%d"%[region,cycle]

func expire(w) -> void:
 # Only finding and linking the source must happen within the broadcast window.
 if w.now%PERIOD==WINDOW:answered.clear()

func inbox(w) -> Array:
 var result:=[]
 for key in heard:
  if not packets.has(key):packets[key]=broadcast(int(key.get_slice("/",0)),heard[key],w.FLEET)
  var packet:Dictionary=packets[key]
  if packet.is_empty() or packet.plan.id==w.orbital.job.get("id") or w.orbital.paid(packet.plan):continue
  if w.orbital.covered(packet.plan):continue
  # Keep the original signal. A specialist gets a separate card so an
  # open view never changes price when rank or funding changes.
  var offer:=Orders.signal_quote(w,packet.plan)
  if not is_same(offer,packet.plan):
   packet=packet.duplicate()
   packet.plan=offer
  result.append(packet)
 result.sort_custom(func(a,b):return a.cycle>b.cycle if a.cycle!=b.cycle else a.region<b.region)
 return result

func accept(w,id:String,shown:Dictionary={}) -> bool:
 if not w.orbital.accept_signal(w,id,shown):return false
 var job:Dictionary=w.orbital.job
 var region:int=R.CONTACTS[job.port].sector
 var cycle:=Signals.cycle(job.slot)
 var key:=identity(region,cycle)
 heard.erase(key);packets.erase(key)
 if cycle==int(w.now/PERIOD) and w.now%PERIOD<WINDOW:answered[str(region)]=cycle
 return true

# Decoding belongs to the pilot. Returning an untouched contract restores
# the same packet even if the transmitter has since stopped broadcasting.
func defer_call(job:Dictionary):
 var region:int=R.CONTACTS[job.port].sector
 var cycle:=Signals.cycle(job.slot)
 if answered.get(str(region))==cycle:answered.erase(str(region))
 heard[identity(region,cycle)]=cycle

func snapshot() -> Dictionary:
 var result:={}
 for key in heard:result[key]={"cycle":heard[key],"status":"decoded"}
 for key in answered:result[key]={"cycle":answered[key],"status":"answered"}
 return result

static func valid(data:Variant,now:int) -> bool:
 var current:=int(now/PERIOD)
 if not data is Dictionary or data.size()>R.NAMES.size()*(current+1):return false
 var seen:={}
 for key in data:
  if not key is String:return false
  var region:int=key.get_slice("/",0).to_int()
  if region<0 or region>=R.NAMES.size():return false
  var row:Variant=data[key]
  var tick:Variant=row.get("cycle") if row is Dictionary else row
  if not Orders.integer(tick,current):return false
  var id:=identity(region,int(tick))
  if seen.has(id):return false
  seen[id]=true
  # Region-only entries are the previous format. Numeric adverts convey no quest.
  if key==str(region):
   if int(tick)!=current or now%PERIOD>=WINDOW:return false
   if row is Dictionary and row.get("status") not in ["decoded","answered"]:return false
  elif key!=id or not row is Dictionary or row.get("status")!="decoded":return false
 return true

func restore(data:Dictionary) -> void:
 heard.clear();answered.clear();candidate={};packets.clear()
 for key in data:
  if not data[key] is Dictionary:continue
  var tick:=int(data[key].cycle)
  if data[key].status=="decoded":heard[identity(int(key.get_slice("/",0)),tick)]=tick
  else:answered[key]=tick
