# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Belongs to the owner of this home save, across hulls. No network authority.
## Each stream settles in order: one current lot per destination, one group per
## origin/shift, one orbital job per office/family/watch, one field case per shift.
const R=preload("egregore_regions.gd")
const Line=preload("public_line.gd")
const Orbit=preload("drift_orders.gd")
const Field=preload("field_expedition.gd")
const Rescue=preload("derelict_rescue.gd")
const Office=preload("transit_office.gd")
const Case=preload("search_party/case.gd")
const Lifeline=preload("lifeline/routes.gd")
const HISTORY:=12
const TRACKS:={
 "freight":["Freight","cargo","units delivered"],
 "passengers":["Passenger runs","user","people carried"],
 "rescue":["Rescue","user","people brought home"],
 "assay":["Prospecting","ore","samples filed"],
 "recorder":["Recovery","scan","recorders recovered"],
 "aid":["Flight assistance","work","ships assisted"],
 "power":["Repairs","work","systems restored"],
 "field":["Field expeditions","scan","cases filed"],
 "works":["Public works","work","jobs confirmed"],
 "referral":["Connections","chat","rides arranged"]}
var totals:Dictionary={}
var marks:Dictionary={}
var calls:Dictionary={}
var recent:Array=[]
# Important encounters survive the rolling log. The story owns their vocabulary.
var memories:Dictionary={}
var search_party:Dictionary={}
const Dinner=preload("supper/receipt.gd")
var dinner:Dictionary={}
const BazaarPunch=preload("bazaar_stamp/proof.gd")
var punch:Dictionary={}
const Witness=preload("linden_people/witness.gd")
var waiting_room:Dictionary={}
const Watch=preload("crown_signal/reading.gd")
var watch_reel:Dictionary={}
const Meridian=preload("meridian_watch/recorder.gd")
var escapement:Dictionary={}
const Courier=preload("meridian_watch/correspondence.gd")
var clock_post:Dictionary={}
const Post=preload("personal_post.gd")
var post:Dictionary={}
var importing:=false
var maintenance:Array=[]

func snapshot() -> Dictionary:
 var saved:Dictionary={"version":1,"scope":"campaign","totals":totals,"marks":marks,"calls":calls,
  "maintenance":maintenance,"recent":recent,"memories":memories,"post":post}
 if not search_party.is_empty():saved["search_party"]=search_party
 if not dinner.is_empty():saved["dinner"]=dinner
 if not punch.is_empty():saved["punch"]=punch
 if not waiting_room.is_empty():saved["waiting_room"]=waiting_room
 if not watch_reel.is_empty():saved["watch_reel"]=watch_reel
 if not escapement.is_empty():saved["escapement"]=escapement
 if not clock_post.is_empty():saved["clock_post"]=clock_post
 return saved.duplicate(true)

func worked_at(site:int) -> bool:
 return calls.has(str(site))

func count(track:String) -> int:
 return int(totals.get(track,{}).get("count",0))

func record(stream:String,serial:int,track:String,role:String,proof:String,origin:int,site:int,units:int,paid:int,at:int,outcome:String) -> bool:
 if serial<=marks.get(stream,-1):return false
 marks[stream]=serial
 var metric:Dictionary=totals.get(track,{"count":0,"units":0,"paid":0})
 metric.count+=1;metric.units+=units;metric.paid+=paid
 totals[track]=metric
 if track in ["freight","passengers"]:
  for contact in [origin,site]:
   if contact in R.PORT_CONTACT:calls[str(contact)]=true
 recent.append({"case":proof,"id":stream+"/"+str(serial),"track":track,"role":role,
  "actor":"owner","origin":origin,"site":site,"units":units,"paid":paid,"at":at,"outcome":outcome})
 if recent.size()>HISTORY:recent.pop_front()
 if not importing and stream!="orchard":Post.occasion(post,track,stream+"/"+str(serial),site,at)
 return true

func delivery(row:Dictionary) -> bool:
 var freight:bool=row.family=="freight"
 var proof:String=row.id
 var prefix:String="lot-%d-%d-"%[row.source,row.dest] if freight else "line-%d-"%row.source
 if not proof.begins_with(prefix):return false
 var stamp:=proof.trim_prefix(prefix)
 if not stamp.is_valid_int() or str(int(stamp))!=stamp or int(stamp)<0 or int(stamp)>row.at:return false
 var stream:String=("lot/"+str(int(row.dest))) if freight else ("line/"+str(int(row.source)))
 return record(stream,int(stamp),row.family,"carrier" if freight else "pilot",proof,
  row.source,row.dest,row.units,row.get("paid",0),row.at,row.outcome)

func orbit(job:Dictionary,at:int) -> void:
 var units:int=job.seats if job.seats else job.steps.size()
 var role:String={"mining":"prospector","assay":"prospector","power":"engineer","recorder":"investigator","rescue":"rescuer"}[job.family]
 var stream:=("signal" if job.slot<0 else "orbit")+"/%d/%s"%[job.port,job.family]
 # Ore is a delivery to a port, not an assay. A belt is not a port call.
 var track:String="freight" if job.family=="mining" else job.family
 record(stream,Orbit.serial(job),track,role,job.id,job.target,job.port,
  units,job.fee,at,job.get("outcome",job.title))

func expedition(e:Dictionary,at:int) -> void:
 record("field",e.slot,"field",e.role,Field.team_id(e),Field.ISLAND,Field.LAB,1,Field.reward(e),at,"Case filed")

func lark(at:int) -> void:
 record("lark",0,"rescue","rescuer","lark",Rescue.POD,Rescue.INFIRMARY,2,0,at,"Lark crew ashore")

func restore(w,v:Dictionary) -> void:
 search_party={}
 dinner={}
 punch={}
 waiting_room={}
 watch_reel={}
 escapement={}
 clock_post={}
 post={}
 maintenance=[]
 if not v.has("record"):
  importing=true
  totals={};marks={};calls={};memories={};recent=[]
  # Rebuild only from surviving signed-off work. Unknown completion times stay unknown.
  if w.rescue_story=="delivered":lark(-1)
  if w.expedition.get("phase")=="done":expedition(w.expedition,-1)
  for row:Dictionary in w.deliveries:delivery(row)
  for row:Dictionary in w.orbital.receipts.values():
   var job:=Orbit.recover(row,w.now)
   if not job.is_empty() and job.fee==row.paid:orbit(job,row.at)
  importing=false
  recent.sort_custom(func(a,b):return a.at<b.at)
  return
 var saved:Dictionary=v.record.duplicate(true)
 maintenance=saved.get("maintenance",[])
 for receipt:Dictionary in maintenance:
  for key in ["site","cost","at"]:receipt[key]=int(receipt[key])
 search_party=Case.restore(saved.get("search_party",{}))
 dinner=Dinner.restore(saved.get("dinner",{}))
 punch=BazaarPunch.restore(saved.get("punch",{}))
 waiting_room=Witness.restore(saved.get("waiting_room",{}))
 watch_reel=Watch.restore(saved.get("watch_reel",{}))
 escapement=Meridian.restore(saved.get("escapement",{}))
 clock_post=Courier.restore(saved.get("clock_post",{}))
 post=Post.restore(saved.get("post",{}))
 totals=saved.totals;marks=saved.marks;calls=saved.calls;recent=saved.recent;memories=saved.memories
 for key in marks:marks[key]=int(marks[key])
 for metric:Dictionary in totals.values():
  for key in ["count","units","paid"]:metric[key]=int(metric[key])
 for row:Dictionary in recent:
  for key in ["origin","site","units","paid","at"]:row[key]=int(row[key])
 for key in memories:memories[key]=int(memories[key])

static func number(value:Variant,lo:int,hi:int) -> bool:
 return Line.whole(value) and value>=lo and value<=hi

static func valid_stream(key:String) -> bool:
 if key.begins_with(Lifeline.PREFIX):return Lifeline.valid_stream(key)
 if key.begins_with("watch/"):return preload("port_watch/orders.gd").valid_stream(key)
 if key in ["field","lark","orchard"]:return true
 if key.begins_with("linden/"):return key.trim_prefix("linden/") in Office.JOBS
 var parts:=key.split("/")
 if parts.size()<2 or str(int(parts[1]))!=parts[1]:return false
 if parts[0]=="aid":return parts.size()==2 and number(int(parts[1]),0,R.CONTACTS.size()-1) and R.CONTACTS[int(parts[1])].kind=="ship"
 if int(parts[1]) not in R.PORT_CONTACT:return false
 if parts[0] in ["orbit","signal"]:
  if parts.size()!=3 or parts[2] not in Orbit.TYPES:return false
  return parts[2]!="mining" or (parts[0]=="orbit" and Orbit.office(int(parts[1]),"mining"))
 return parts.size()==2 and parts[0] in ["lot","line"]

static func valid(data:Variant,now:int) -> bool:
 if not data is Dictionary or data.get("version")!=1 or data.get("scope")!="campaign":return false
 for key in ["totals","marks","calls","memories"]:
  if not data.get(key) is Dictionary:return false
 var history:Variant=data.get("maintenance",[])
 if not history is Array or history.size()>HISTORY:return false
 for entry in history:
  if not entry is Dictionary or entry.get("kind") not in ["service","repair","fuel","rearm"]:return false
  if not number(entry.get("at"),0,now) or not number(entry.get("cost"),0,9007199254740991):return false
  if not number(entry.get("site"),0,R.CONTACTS.size()-1) or not entry.get("ship") is String or entry.ship.length()>64:return false
 if not Case.valid(data.get("search_party",{}),now):return false
 if not Dinner.valid(data.get("dinner",{}),now):return false
 if not BazaarPunch.valid(data.get("punch",{}),now,data.get("dinner",{})):return false
 if not Witness.valid(data.get("waiting_room",{}),now,data.get("punch",{})):return false
 if not Watch.valid(data.get("watch_reel",{}),now,data.get("waiting_room",{})):return false
 if not Meridian.valid(data.get("escapement",{}),now):return false
 if not Courier.valid(data.get("clock_post",{}),now,data.get("escapement",{}),data.get("watch_reel",{})):return false
 if not Post.valid(data.get("post",{}),now,data.memories):return false
 for key in data.marks:
  if not key is String or not valid_stream(key) or not number(data.marks[key],0,now):return false
 if not Lifeline.ordered(data.marks):return false
 for key in data.calls:
  if not key is String or str(int(key))!=key or int(key) not in R.PORT_CONTACT or not is_same(data.calls[key],true):return false
 var size:=0
 for key in data.totals:
  var m:Variant=data.totals[key]
  if key not in TRACKS or not m is Dictionary:return false
  for field in ["count","units","paid"]:
   if not number(m.get(field),0 if field=="paid" else 1,9007199254740991):return false
  size+=int(m.count)
 if not data.get("recent") is Array or data.recent.size()!=mini(HISTORY,size):return false
 var seen:Dictionary={}
 for row in data.recent:
  if not row is Dictionary or row.get("track") not in data.totals or row.get("actor")!="owner":return false
  for field in ["role","case","id","outcome"]:
   if not row.get(field) is String or row[field].is_empty() or row[field].length()>96:return false
  var stream:String=row.id.get_base_dir()
  var serial:String=row.id.get_file()
  if seen.has(row.id) or not data.marks.has(stream) or not serial.is_valid_int() or int(serial)<0 or int(serial)>data.marks[stream]:return false
  seen[row.id]=true
  if not number(row.get("at"),-1,now) or not number(row.get("units"),1,2147483647) or not number(row.get("paid"),0,2147483647):return false
  if not number(row.get("origin"),0,R.CONTACTS.size()-1) or not number(row.get("site"),0,R.CONTACTS.size()-1):return false
 return true
