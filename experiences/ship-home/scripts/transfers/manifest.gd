# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The passenger waits on the platform. Only the actual tram can take
## them to the next stop. A walk to the island desk completes the move.
const Invitation=preload("../residents/invitation.gd")
const Needs=Invitation.Needs
const Plan=preload("../atlas_region_plan.gd")
const Words=preload("../game_language.gd")
const PREFIX:="frontier/passenger/"
const NAMES:=["Aila","Nell","Anu","Kai","Miro","Yara","June","Lio","Amal","Vega","Nil","Tess","Eden","Toma","Leni","Izzy"]
const ROLES:=["Botanist","Fitter","Cartographer","Baker","Courier","Astronomer"]
const TRADE:={"nursery":0,"research":0,"fishery":2,"coolant":1,"range":2,"loom":4,
 "homes":3,"mine":1,"glass":5,"council":5,"lodge":3,"exchange":4}
const NEED:=["I know just where I’ll plant each of these cuttings in the new beds.","The pumps need new seals. I could fit those rings with my eyes shut.",
 "The pilots need a chart of the shallows. Sounding with the hull gets expensive.","The morning crew are waiting for fresh bread. Think they’ll let it cool?",
 "I keep patting my bag. I’ve got the first letters from home for the whole island.","I can chart the sky from the island. Which star do you look for first?"]
const WELCOME:=["We can get the cuttings in before sunset. This little one can hardly wait.","The pumps are running again. I’ll keep an ear on them.",
 "I’ll mark the shallows so the pilots can spot them at a glance.","Fresh bread for the morning crew! Give it a minute… Oh, go on then.",
 "Everyone got a letter. Nobody had to hear ‘Maybe next time’.","The star chart’s ready for the next flight. Now I want a window seat."]
# Work at the stop uses local imports and the same stock and shipping
# cooldown as at the quay. Never create currency, tickets or cargo.
const SUPPLY:=[["weave","coolant"],["spares","titanium"],["quartz","relay"],
 ["ice","coolant"],["relay","weave"],["titanium","quartz"]]
var records:Dictionary[int,int]={} # address -> actual point of departure
var _skills:Dictionary[int,int]={}
var target:=-1
var origin:=-1
var arrived:=false
# Seals cover one jump out and one home. The pilot never receives fuel.
const TO_PORT:=1
const TO_HOME:=2
const RELIC:=2 # C is always a relic in sounding-v1, never a tram stop
var used:=0
var follow:=-1 # same short-lived preference as at a workshop

static func t(line:String)->String:return Words.t(line,"frontier-passenger")
static func key(id:int)->String:return PREFIX+str(id)
static func identity(id:int)->String:return Plan.VERSION+str(id)+"/passenger"
static func person(id:int)->String:return t(NAMES[identity(id).hash()%NAMES.size()])
# A passenger's profession is part of their identity. It comes from the
# first call for help, before later ferries, meals or council choices change
# today's vacancies. A place at a workbench is a separate agreement.
static func charter(entry:Dictionary)->int:
 return Invitation.first_call(entry,TRADE).role

static func role(book,id:int)->int:
 var cache:Dictionary=book.passengers._skills
 if not cache.has(id):
  var e:Dictionary=Plan.new(book.catalogue(),floori(id/6.)).echoes[id%6]
  cache[id]=charter(e)
 return cache[id]
static func caption(book,id:int)->String:return person(id)+"  ·  "+t(ROLES[role(book,id)])
static func exchange(book,entry:Dictionary,id:int)->Array:
 var goods:Array=book.goods_for(entry)
 var items:Array=SUPPLY[role(book,id)]
 # Offer a different destination for one unit of the local import.
 var item:String=items[0] if not items[0] in goods else items[1]
 if item in goods:item="copper" if not "copper" in goods else "spares"
 return [goods[0],item]

static func garden(line:String)->String:return Words.t(line,"frontier-garden")

static func outside(a:int,b:int)->bool:
 return a>=24 and b>=24 and floori(a/6.)!=floori(b/6.)

func express()->bool:return outside(origin,target)
# On a tram the passenger reaches the village with the committed ride.
# On a private ship boarding makes the passenger available at the village
# counter, but only a welcome in person completes either kind of trip.
func aboard()->bool:return express() and arrived

func ticket(region:int)->int:
 if not express() or region!=floori(goal(target)/6.):return 0
 var leg:=TO_HOME if arrived else TO_PORT
 return 0 if used&leg else leg

static func provider(book,sites:Dictionary,id:int)->int:
 if not book.Yards.valid_site(book,sites,id):return -1
 var region:=floori(id/6.)
 if book.catalogue().zones[region]>=0:return -1
 return book.Yards.source(book,id)

func can_request(book,plan:Plan,slot:int)->bool:
 if target>=0 or not plan or plan.settled or slot<0 or slot>=plan.echoes.size():return false
 var id:int=book.site(plan.id,slot)
 return not records.has(id) and plan.echoes[slot].kind=="island" and book.stage(id)==2 and book.connected(plan,slot).is_empty() and provider(book,book.sites,id)>=24

func empty()->bool:return target<0 and records.is_empty()
func goal(id:int)->int:
 if records.has(id):return id
 if id!=target or target<0:return -1
 return target if arrived else origin

# A region has at most six slots. At most five of them can be other
# stops. Skip the destination number to fit both addresses in 16 bits.
func payload()->Dictionary:
 var out:={}
 if not records.is_empty():
  var data:=PackedByteArray()
  data.resize(records.size()*2)
  var offset:=0
  for id:int in records:
   # For an off-region office the origin is a pure function of the
   # island. Keep the two-byte format and the pilot's original order.
   var slot:=RELIC if outside(records[id],id) else records[id]%6
   data.encode_u16(offset,id*5+slot-int(slot>id%6))
   offset+=2
  out.log=data.hex_encode()
 if express():out.flight=[origin,target,arrived,used]
 elif target>=0:out.trip=[origin,target,arrived]
 return out

static func valid(book,sites:Dictionary,start:int,finish:int)->bool:
 if start<24 or finish<24 or start>=book.LIMIT or finish>=book.LIMIT or start==finish:return false
 var region:=floori(finish/6.)
 if floori(start/6.)!=region or not book.Yards.valid_site(book,sites,finish):return false
 var atlas=book.catalogue()
 return Plan.kind_at(atlas,region,start%6)=="station" or book.Yards.valid_site(book,sites,start)

func restore(book,sites:Dictionary,data:Variant)->bool:
 if not data is Dictionary or data.size()>2 or (data.has("trip") and data.has("flight")):return false
 for field in data:
  if field not in ["trip","log","flight"]:return false
 var fresh:Dictionary[int,int]={}
 if data.has("log"):
  var text=data.log
  if not text is String or text=="" or text.length()%4 or text.length()>book.LIMIT*4:return false
  if not text.is_valid_hex_number() or text.begins_with("+") or text.begins_with("-"):return false
  var raw:PackedByteArray=text.hex_decode()
  if raw.hex_encode()!=text:return false
  for i in range(0,raw.size(),2):
   var n:=raw.decode_u16(i)
   @warning_ignore("integer_division")
   var id:=n/5
   var from_id:=id-id%6+n%5+int(n%5>=id%6)
   if fresh.has(id):return false
   if from_id%6==RELIC:
    from_id=provider(book,sites,id)
    if from_id<24:return false
   elif not valid(book,sites,from_id,id):return false
   fresh[id]=from_id
 var a:=-1
 var b:=-1
 var here:=false
 var seals:=0
 if data.has("flight"):
  var flight=data.flight
  if not flight is Array or flight.size()!=4 or not flight[2] is bool:return false
  if not book.number(flight[0]) or not book.number(flight[1]) or not book.number(flight[3]):return false
  a=int(flight[0]);b=int(flight[1]);here=flight[2];seals=int(flight[3])
  if not outside(a,b) or fresh.has(b) or provider(book,sites,b)!=a:return false
  if seals<0 or seals>3 or (not here and seals&TO_HOME):return false
 elif data.has("trip"):
  var trip=data.trip
  if not trip is Array or trip.size()!=3:return false
  if not book.number(trip[0]) or not book.number(trip[1]) or not trip[2] is bool:return false
  a=int(trip[0]);b=int(trip[1]);here=trip[2]
  if fresh.has(b) or not valid(book,sites,a,b):return false
 records=fresh;origin=a;target=b;arrived=here;used=seals;follow=-1
 return true

# One offer per destination, never a copy of a passenger at every stop.
# Once accepted, even a newly connected earlier island cannot move them.
func offers(book,plan:Plan,slot:int)->Array[int]:
 var choices:Array[int]=[]
 if target>=0:
  if not express() and not arrived and origin==book.site(plan.id,slot):choices.append(target)
  return choices
 for to in book.lines(plan,slot):
  var id:int=book.site(plan.id,to)
  if records.has(id) or plan.echoes[to].kind!="island":continue
  if book.lines(plan,to)[0]==slot:choices.append(id)
 return choices

func offer(book,plan:Plan,slot:int)->int:
 var choices:=offers(book,plan,slot)
 return choices[0] if choices else -1

func riding(from_id:int,to_id:int)->bool:
 return not express() and not arrived and target>=0 and target==to_id and origin==from_id

func mark(ship,id:int)->bool:
 var book=ship.store.frontier
 if self!=book.passengers or not book.available(ship) or goal(id)<0:return false
 follow=id;book.focus=goal(id);book.freight.follow=false;book.yards.follow=-1;book.water.follow=-1
 return true

func direction(ship,id:int)->String:
 var book=ship.store.frontier
 var next:=goal(id)
 if next<0:return book.t("Check the current assignment")
 if id==target and express():
  if not arrived:return garden("%s is waiting in the departure garden at %s")%[person(id),book.address(origin)]
  return garden("%s is aboard. Next stop, the village office at %s")%[person(id),book.address(id)]
 if id==target and not arrived and book.towing:return t("Finish the escort before boarding")
 var v=ship.frontier
 if v.active and v.visiting and next==v.id:
  if v.nearby()!=("town" if v.entry.kind=="island" else "desk"):
   return t("Meet %s at the tram stop")%person(id)
  if id==target and not arrived:return t("Ride together to %s")%book.address(id)
  return t("Meet %s at the tram stop")%person(id)
 return book.Yards.t("Open the atlas for %s")%book.address(next)

func change(ship,action:String,id:int)->String:
 var store=ship.store
 var book=store.frontier
 var v=ship.frontier
 var wrong:String=book.t("Check the current assignment")
 if not book.available(ship):return book.t("Solo flight required")
 if self!=book.passengers or ship.profile=="" or ship.profile!=store.owner or ship.paused:return wrong
 if not v.active or not v.visiting or v.ship!=ship or v.entry.kind not in ["station","island"]:return wrong
 var trip=ship.flight.expedition
 if not trip.plan or trip.region!=trip.plan.id or trip.selected<0 or trip.selected>=trip.plan.echoes.size():return wrong
 if v.id!=book.site(trip.region,trip.selected) or trip.plan.echoes[trip.selected].key!=v.entry.key:return wrong
 if records.has(id) or id<24 or id>=book.LIMIT:return wrong
 var counter:String=v.nearby()
 if action in ["garden_board","garden_decline"]:
  if not express() or arrived or id!=target or v.id!=origin or v.entry.kind!="station" or counter!="garden":return wrong
  if not v.garden.room or not v.garden.at_desk(v):return wrong
 elif counter!=("town" if v.entry.kind=="island" else "desk"):return wrong
 var deed = preload("../pilot_deeds/deeds.gd").watch(ship,"island",id)
 var before:=[origin,target,arrived,store.tracked_job,store.region_state,store.systems,store.suit,store.meadows,store.territories,used]
 match action:
  "garden_request":
   if v.id!=id or counter!="town" or not can_request(book,trip.plan,trip.selected):return wrong
   target=id;origin=provider(book,book.sites,id);used=0
   if store.tracked_job=="":store.tracked_job=key(id)
  "garden_board":
   arrived=true
  "guest_invite":
   if target>=0 or id not in offers(book,trip.plan,trip.selected):return wrong
   target=id;origin=v.id
   if store.tracked_job=="":store.tracked_job=key(id)
  "guest_cancel","garden_decline","garden_withdraw","guest_welcome":
   if action=="guest_cancel" and express():return wrong
   if action=="garden_withdraw":
    if not express() or arrived or v.id!=id or counter!="town":return wrong
   elif v.id!=goal(id):return wrong
   if id!=target or arrived!=(action=="guest_welcome"):return wrong
   if arrived:records[id]=origin
   target=-1;origin=-1;arrived=false;used=0
   if store.tracked_job==key(id):store.tracked_job=""
  _:return wrong
 if deed.save():
  if action=="garden_board" and follow==id:book.focus=id
  if action in ["guest_cancel","garden_decline","garden_withdraw"] and follow==id:
   if book.focus==before[0]:book.focus=-1
   follow=-1
  return ""
 records.erase(id)
 origin=before[0];target=before[1];arrived=before[2];used=before[9]
 store.tracked_job=before[3];store.region_state=before[4];store.systems=before[5]
 store.suit=before[6];store.meadows=before[7];store.territories=before[8]
 return book.t("Save failed. Nothing changed.")

func active_keys(keys:Dictionary)->void:
 if target>=0:keys[key(target)]=true

func card(book,id:int,history:bool)->Dictionary:
 if id<24 or (not records.has(id) if history else id!=target):return {}
 # The map tracks the next meeting. The diagram always shows the full journey.
 var place:String=book.address(id)
 var source:String=book.address(records[id] if history else origin)
 if outside(records[id] if history else origin,id):
  var tip:=garden("%s is aboard. Next stop, the village office at %s")%[person(id),place] if arrived else garden("%s is waiting in the departure garden at %s")%[person(id),source]
  if history:tip=t(WELCOME[role(book,id)])
  return {"key":key(id),"passenger":id,"frontier":goal(id),"title":caption(book,id),"art":"boarding",
   "goal":-1,"tip":tip,"pay":0,"drop":"","locked":"","origin":source,"endpoint":place,
   "steps":[[garden("Call a specialist from %s")%place,true],[garden("Board at the garden on %s")%source,history or arrived],
   [garden("Welcome %s at the village office")%person(id),history]]}
 var meet:=t("Meet %s at the tram stop")%person(id)
 var ride:=t("Ride together to %s")%place
 var tip:=meet if arrived else (t("Finish the escort before boarding") if book.towing else ride)
 if history:tip=t(WELCOME[role(book,id)])
 return {"key":key(id),"passenger":id,"frontier":goal(id),"title":caption(book,id),"art":"boarding",
  "goal":-1,"tip":tip,"pay":0,"drop":"","locked":"","origin":source,"endpoint":place,
  "steps":[[t("Board at %s")%source,history or arrived],[ride,history or arrived],[meet,history]]}

func pages(book,out:Array,history:bool,compact:bool)->void:
 if history:
  for id:int in records:out.append({"key":key(id),"field_card":id} if compact else card(book,id,true))
 elif target>=0:
  out.push_front({"key":key(target),"field_card":target} if compact else card(book,target,false))

