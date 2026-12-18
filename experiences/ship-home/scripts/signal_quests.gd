# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A received signal has its own identity, sender and physical sequence.
## The family selects an existing field tool and journal vocabulary only.
const R=preload("egregore_regions.gd")
const G=preload("drift_generator.gd")
const PERIOD:=300
const CALLS:={
 "rescue":["Distress beacon","A rescue tender found the survivors."],
 "power":["Private call","The sender found another pilot."],
 "recorder":["Unknown echo","The repeated message fell silent."],
 "assay":["Spectral anomaly","The luminous trail dispersed."]}
const SCRIPTS:={
 "rescue":[
  ["Trapped below","The hatch sealed when the hull split. Open the override, then get us out of the pod!",
   ["Hatch override","Escape pod"],["Hatch released. We can hear you!","Survivors aboard"],"The survivors reached medical care."],
  ["One breath left","We put the last oxygen in the nursery. Open the air valve before you unseal the pod!",
   ["Oxygen valve","Nursery pod"],["Oxygen flowing. Pod unlocked.","Nursery pod aboard"],"The nursery pod is safe."]],
 "power":[
  ["Leave a light on","My sister is flying home blind. Please fix the battery first, then light our old beacon.",
   ["Beacon battery","Home beacon"],["Battery charged. Find the beacon.","I see her running lights!"],"Two sisters reunited at the dock."],
  ["The last garden","Dad’s seeds are thawing. Please mend the coolant loop, then restart his seed vault.",
   ["Coolant loop","Seed vault"],["Coolant circulating","The vault is cold again!"],"The family seed stock survived."]],
 "recorder":[
  ["Tomorrow’s echo","Your own call sign repeats with tomorrow’s date. Copy the three replies in order.",
   ["First echo","Second echo","Final echo"],["… can you hear me?","… you already answered.","… see you yesterday."],"The echo contains your reply, sent a day early."],
  ["An extra heartbeat","A dead ship is counting down. Copy each pulse as it wakes the next recorder.",
   ["Third pulse","Second pulse","Last pulse"],["Three …","Two …","One … a heartbeat."],"The recording ends with a second heartbeat."]],
 "assay":[
  ["The singing seam","A chord is moving through the rocks. Collect the low, middle and high notes in sequence.",
   ["Bass shard","Alto shard","Treble shard"],["Low note held","A second voice joins","The chord resolves"],"The three shards sing in harmony."],
  ["Light that swims","A trail of light doubles back against the current. Follow it and gather three glowing scales.",
   ["Violet scale","Blue scale","Green scale"],["A blue glint answers","The trail turns green","The light slips away"],"The scales still change colour in the dark."]]}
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

static func plan(port:int,stamp:int,family:String)->Dictionary:
 var tick:=cycle(stamp)
 var key:="signal/v1/%d/%d/%s"%[port,tick,family]
 var origin:Dictionary=R.CONTACTS[port]
 var belt:=family=="assay"
 var sites:=[]
 for id in range(R.settled.size(),R.RAID_START):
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
 return {"id":key,"family":family,"slot":stamp,"port":port,"target":target,"steps":steps,
  "fee":27+ceili(distance/2000.)+seats*5+steps.size()*5,"seats":seats,"title":story[0],
  "symbol":TOOLS[family],"distance":distance,"sender":sender,"message":story[1],"outcome":story[4]}
