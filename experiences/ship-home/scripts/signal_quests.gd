# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A received signal has its own identity, sender and physical sequence.
## The family selects an existing field tool and journal vocabulary only.
const R=preload("egregore_regions.gd")
const G=preload("drift_generator.gd")
const Radio=preload("drift_pay/radio.gd")
const PERIOD:=300
const CALLS:={
 "rescue":["Distress beacon","A rescue tender found the survivors."],
 "power":["Private call","The sender found another pilot."],
 "recorder":["Unknown echo","The repeated message fell silent."],
 "assay":["Spectral anomaly","The luminous trail dispersed."]}
const SCRIPTS:={
 "rescue":[
  ["Trapped below","The hull split and the hatch slammed shut. Can you hear the banging? Try the override first. Then open the pod!",
   ["Hatch override","Escape pod"],["It clicked! Right here, inside the pod!","Rescue complete · All aboard"],"The survivors reached medical care."],
  ["One breath left","The last of the oxygen went to the nursery. Please, leave the pod sealed until you’ve opened the oxygen valve.",
   ["Oxygen valve","Nursery pod"],["I can hear the air. You can open the pod now.","Nursery pod aboard"],"The nursery pod is safe."]],
 "power":[
  ["Leave a light on","My sister’s flying home blind. She’d know our old beacon anywhere. Can you fix the battery and get it flashing again?",
   ["Beacon battery","Home beacon"],["The battery’s holding. Try the beacon!","There! Those are her running lights!"],"Two sisters reunited at the dock."],
  ["The last garden","Dad marked the year on every packet of seeds. They’re thawing. Fix the coolant loop first, then restart the vault. Please.",
   ["Coolant loop","Seed vault"],["Coolant’s flowing. Now the vault.","Below freezing! It’s still dropping."],"The family seed stock survived."]],
 "recorder":[
  ["Tomorrow’s echo","It’s your call sign playing on a loop, but the date is tomorrow’s. Copy the three replies in the order they came in.",
   ["First echo","Second echo","Final echo"],["…can you hear me?","…you already answered.","…see you yesterday."],"The echo contains your reply, sent a day early."],
  ["An extra heartbeat","A dead ship has started counting down. Each pulse wakes another recorder. Copy the pulses one by one.",
   ["Third pulse","Second pulse","Last pulse"],["Three …","Two …","One … a heartbeat."],"The recording ends with a second heartbeat."]],
 "assay":[
  ["The singing seam","Three rocks hum in harmony. Take a shard from each, from the lowest note to the middle one, then the highest.",
   ["Bass shard","Alto shard","Treble shard"],["The shard holds the low note.","A second voice joins in.","The high note completes the chord."],"The three shards sing in harmony."],
  ["Light that swims","A streak of light doubles back against the current. It’s shedding scales. Follow the trail and collect three glowing scales.",
   ["Violet scale","Blue scale","Green scale"],["A flash of blue up ahead.","The trail turns green.","The light slips away."],"The scales still change colour in the dark."]]}
const NAMES:=["Ari","Nima","Tavi","Ori","Meri","Lio","Rin","Mika"]
const TOOLS:={"rescue":"user","power":"work","recorder":"scan","assay":"ore"}

static func pick(key:String,count:int)->int:
 return mini(count-1,int(G.Seed.sample(key)*count))

# Station watches occupy all nonnegative slots in existing saves. Encode the
# radio cycle in the negative half so old receipts can still be read as-is.
static func slot(cycle:int)->int:
 return -1-cycle

static func cycle(stamp:int)->int:
 return -1-stamp

# One actual transmitter per region and cycle. Choosing a different family
# or a richer station in a packet cannot change who commissioned the work.
static func origin(region:int,tick:int)->Dictionary:
 var ports:=R.PORT_CONTACT.filter(func(id):return R.CONTACTS[id].kind=="station" and R.CONTACTS[id].sector==region)
 if ports.is_empty():return {}
 var key:="signal/v1/%d/%d"%[region,tick]
 var family:String=CALLS.keys()[(tick+pick("band/"+str(region),CALLS.size()))%CALLS.size()]
 return {"port":ports[pick(key+"/port",ports.size())],"family":family}

static func issued(order:Dictionary)->bool:
 var from:=origin(R.CONTACTS[order.port].sector,cycle(order.slot))
 return from.get("port")==order.port and from.get("family")==order.family

# Unversioned callers and saved promises use the original price. DriftOrders
# selects the commission revision explicitly when publishing a fresh call.
static func plan(port:int,stamp:int,family:String,revision:=1)->Dictionary:
 if stamp>=0 or family not in CALLS or revision not in [1,Radio.Rate.V2,Radio.Rate.REVISION]:return {}
 if port not in R.PORT_CONTACT or R.CONTACTS[port].kind!="station":return {}
 var tick:=cycle(stamp)
 var key:="signal/v1/%d/%d/%s"%[port,tick,family]
 var origin:Dictionary=R.CONTACTS[port]
 var belt:=family=="assay"
 var sites:=[]
 for id:int in R.DRIFT_CONTACT:
  var site:Dictionary=R.CONTACTS[id]
  if site.sector==origin.sector and site.kind==("belt" if belt else "wreck"):sites.append(id)
 if sites.is_empty():return {}
 var target:int=sites[pick(key+"/site",sites.size())]
 var contact:Dictionary=R.CONTACTS[target]
 var layout:Dictionary=contact.plan
 var story:Array=SCRIPTS[family][pick(key+"/voice",SCRIPTS[family].size())]
 var steps:=[]
 var choices:Array
 if belt:choices=layout.rocks.filter(func(r):return not layout.nodes.has(r))
 else:choices=layout.rooms.keys().filter(func(c):return c.x!=0)
 for i in story[2].size():
  if choices.is_empty():return {}
  var marker={"label":story[2][i],"reply":story[3][i]}
  var spot=choices.pop_at(pick(key+"/trace/"+str(i),choices.size()))
  if belt:
   marker.merge({"point":spot.at,"radius":spot.radius,"rock":spot.key})
  else:
   var cell:Vector3i=spot
   marker.merge({"cell":cell,"point":G.ENTRY+Vector3(cell)*G.STEP+Vector3(0,0,-4.25),
    "radius":.65,"room":"D%02d  /  %s"%[cell.y+1,layout.rooms[cell]]})
  steps.append(marker)
 var distance:float=origin.p.distance_to(contact.p)
 var seats:=1+pick(key+"/seats",2) if family=="rescue" else 0
 var sender:String=NAMES[pick(key+"/name",NAMES.size())] if family in ["rescue","power"] else "Unknown"
 var order:={"id":key,"family":family,"slot":stamp,"port":port,"target":target,"steps":steps,
  "seats":seats,"title":story[0],
  "symbol":TOOLS[family],"distance":distance,"sender":sender,"message":story[1],"outcome":story[4]}
 order.fee=Radio.local(order) if revision==1 else Radio.quote(order,revision).fee
 return order
