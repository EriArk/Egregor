# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One trial order per public counter in the captain's personal Atlas.
## An offer has no effect. Only a signed slip can reserve supplies, pay
## a worker or fill a request. The captain is never the employer or payee.
const Needs=preload("need.gd")
const Guests=preload("../transfers/manifest.gd")
const Jobs=preload("../vocations/catalogue.gd")
enum {LOCAL,MASTER,RIDER,FERRY}
enum {WAIT,REGULAR,ALTERNATE}
enum {RESTING,VACANT,PLEDGED,WORKING,READY,SERVED}
const PREP:=[4,0,2,0]
const ALTS:=["millet","cloth","seed"]
const STOCK:=["flour","chart_sheet","cuttings"]
const RESERVE:=["millet_meal","weave","sowing_seed"]
const FUNDS:=[300,520,490]
const FOREVER:=2147483647
const TRAVEL:=8  # local minutes to the quay on the chartered departure
const RETURN:=50 # two regional tickets at 25, paid by the sponsor
const MEALS:=25
const TRAM:=10
const HOME:=6

static func minutes(entry:Dictionary,clock:int)->int:
 var home:Dictionary=entry.habitat
 return floori(60.*float(home.offset)+1440.*clock/float(home.cycle))

static func seconds(entry:Dictionary,duration:int)->int:
 return ceili(duration*float(entry.habitat.cycle)/1440.)

static func waiting(profile:Dictionary,slot:int)->bool:
 if profile.service:return false
 match slot:
  Needs.BREAD:return not profile.wheat
  Needs.CHART:return not (profile.port or profile.science or profile.links&Needs.OBSERVATORY)
  _:return not (profile.fertile or profile.nursery or profile.links&(Needs.NURSERY|Needs.TIDAL))

# The co-op keeps one emergency measure per trade, in a different form
# from the usual supplies. The water in a tray or churn is already ashore.
static func opening(profile:Dictionary,slot:int)->Dictionary:
 var shelf:={RESERVE[slot]:1}
 if not waiting(profile,slot):shelf[STOCK[slot]]=1
 if slot!=Needs.CHART:shelf.water=1
 return shelf

static func has_rider(book,id:int,slot:int)->bool:
 return book.passengers.records.has(id) and Guests.role(book,id)==Needs.CLOTH[slot]

static func name_at(id:int,slot:int,pick:int)->String:
 if pick==RIDER:return Guests.person(id)
 # Separate names within one hall, including the person who travelled
 # with the captain. Names are display text, not keys.
 var first:int=Guests.identity(id).hash()%Guests.NAMES.size()
 var next:=1+3*slot+(2 if pick==FERRY else pick)
 return Guests.t(Guests.NAMES[(first+next)%Guests.NAMES.size()])

static func actor(entry:Dictionary,id:int,slot:int,pick:int)->String:
 return Guests.identity(id) if pick==RIDER else Needs.stamp(entry,slot,pick)

static func home(book,id:int,pick:int)->int:
 return book.Yards.source(book,id) if pick==FERRY else id

static func applicant(entry:Dictionary,id:int,slot:int,pick:int)->Dictionary:
 var d:=Jobs.describe(Needs.Roles[slot])
 var pay:int=d.pay+[0,70,20,40][pick]
 var fare:=RETURN if pick==FERRY else 0
 var prep:int=PREP[pick]
 var commute:=TRAM if pick==LOCAL else 0
 var level:int=d.level+[0,2,1,2][pick]
 return {"key":actor(entry,id,slot,pick),"choice":pick,"trade":Needs.CLOTH[slot],
  "name":name_at(id,slot,pick),"skill":d.skill,"level":level,"prep":prep,
  "travel":TRAVEL if pick==FERRY else 0,"pay":pay,"fare":fare,"cost":pay+fare,
  "commute":commute,"savings":pay-MEALS-HOME-commute}

static func choices(book,id:int,slot:int,profile:Dictionary)->PackedInt32Array:
 var picks:=PackedInt32Array([LOCAL,MASTER])
 if has_rider(book,id,slot):picks.append(RIDER)
 if profile.service:picks.append(FERRY)
 return picks

static func council(book,id:int,slot:int,profile:Dictionary)->int:
 if has_rider(book,id,slot):return RIDER
 # A critical shortfall favours the shorter preparation time. Smaller
 # requests leave more money with the neighbourhood cooperative.
 return MASTER if profile.priority[slot]>=75 else LOCAL

static func method(slot:int,recipe:int)->String:
 return ALTS[slot] if recipe==ALTERNATE else "standard"

static func forecast(entry:Dictionary,id:int,slot:int,pick:int,profile:Dictionary,recipe:int,clock:int)->Dictionary:
 var who:=applicant(entry,id,slot,pick)
 var d:=Jobs.describe(Needs.Roles[slot])
 var start:=minutes(entry,clock)+int(who.travel)+int(who.prep)
 if recipe==ALTERNATE:start+=3
 return Jobs.forecast(d.key,{"venue":d.workplace,"target":entry.key+"/"+d.target,
  "day":floori(start/1440.),"minute":start%1440,"available":d.minutes,
  "tools":{d.tool:true},"skills":{d.skill:who.level},"state":{d.condition:true},
  "wanted":profile.needs[slot],"stock":opening(profile,slot),"space":Needs.LOT[slot],
  "method":method(slot,recipe),"pay":who.pay,"budget":{d.budget:FUNDS[slot]-who.fare}})

# The agreement fixes a real request, the source of its supplies and
# the travel option. Changing a different ferry later cannot revoke a seat.
# Seven bytes: applicant 2, recipe 2, distribution 1, council 1, local
# services 7, quantity 7, world timestamp 31. A zero word is never valid.
static func slip(pick:int,recipe:int,delivered:bool,voted:bool,links:int,wanted:int,clock:int)->int:
 if pick<0 or pick>FERRY or recipe<WAIT or recipe>ALTERNATE:return 0
 if delivered and recipe==WAIT:return 0
 if links<0 or links>=128 or wanted<=0 or wanted>=128:return 0
 if pick==FERRY and not (links&Needs.FERRY):return 0
 if pick==RIDER and not (links&Needs.VISIT):return 0
 if clock<0 or clock>FOREVER-90:return 0
 return pick|(recipe<<2)|(int(delivered)<<4)|(int(voted)<<5)|(links<<6)|(wanted<<13)|(clock<<20)

static func picker(value:int)->int:return value&3
static func recipe_of(value:int)->int:return (value>>2)&3
static func signed_off(value:int)->bool:return bool(value&16)
static func delegated(value:int)->bool:return bool(value&32)
static func links_of(value:int)->int:return (value>>6)&127
static func request(value:int)->int:return (value>>13)&127
static func stamp(value:int)->int:return value>>20
static func valid(value:int)->bool:
 return value>0 and value==slip(picker(value),recipe_of(value),signed_off(value),delegated(value),links_of(value),request(value),stamp(value))

static func timetable(entry:Dictionary,slot:int,value:int)->Vector2i:
 var pick:=picker(value)
 var prep:int=PREP[pick]+(3 if recipe_of(value)==ALTERNATE else 0)
 var travel:=TRAVEL if pick==FERRY else 0
 var start:=stamp(value)+seconds(entry,travel)
 var d:Dictionary=Jobs.Roles.JOBS[Needs.Roles[slot]]
 return Vector2i(start,stamp(value)+seconds(entry,travel+prep+int(d.minutes)))

static func phase(entry:Dictionary,slot:int,value:int,clock:int)->int:
 if signed_off(value):return SERVED
 if recipe_of(value)==WAIT:return PLEDGED
 return READY if clock>=timetable(entry,slot,value).y else WORKING

# Derive each transfer from ONE signed order, without a production tick
# or daily deposits. Closing the scene cannot buy the same order again.
static func statement(entry:Dictionary,id:int,slot:int,value:int,clock:int)->Dictionary:
 if not valid(value):return {}
 var snap:=Needs.survey(entry,links_of(value))
 if snap.needs[slot]!=request(value):return {}
 var pick:=picker(value)
 var recipe:=recipe_of(value)
 var who:=applicant(entry,id,slot,pick)
 var when:=timetable(entry,slot,value)
 if clock<stamp(value) or (signed_off(value) and clock<when.y):return {}
 var mode:=phase(entry,slot,value,clock)
 var started:=mode>=WORKING
 var here:bool=pick!=FERRY or (started and clock>=when.x)
 var paid:=mode>=READY
 var sent:=mode==SERVED
 var fare:int=who.fare if started else 0
 var wage:int=who.pay if paid else 0
 var travel:int=who.commute if paid else 0
 var meals:=(MEALS+HOME) if paid else 0
 var balance:=wage-travel-meals
 var stock:=opening(snap,slot)
 var amount:=0
 var issued:=0
 var active:=true
 if started:
  var quote:=forecast(entry,id,slot,pick,snap,recipe,stamp(value))
  if not quote.ok or quote.cost!=who.pay:return {}
  if here:
   # Forecast includes both consumption and production. A positive
   # output remains in progress until the shift ends, then moves to shelf.
   for key:String in quote.stock_delta:
    if quote.stock_delta[key]<0:stock[key]+=quote.stock_delta[key]
  if paid:amount=quote.effect.amount
  if sent:issued=-quote.demand_delta
  if slot==Needs.CHART:
   active=minutes(entry,clock)<int(quote.effect.valid_until)
 return {"worker":who,"phase":mode,"recipe":recipe,"here":here,"when":when,
  "need":request(value),"remaining":request(value)-issued,"produced":amount,
  "stock":stock,"shelf":amount-issued,"supplied":issued,"current":active,
  "funds":FUNDS[slot],"left":FUNDS[slot]-fare-wage,"reserved":0 if paid else who.pay+who.fare-fare,
  "wage":wage,"commute":travel,"fare":fare,"transport":travel+fare,"food":meals,"saved":balance}
