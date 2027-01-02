# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One private campaign, with optional connections on an open public line.
## Derive phase from the permanent witnesses so receipts cannot advance the story twice.
const Line=preload("public_line.gd")
const Journey=preload("ferry_journey.gd")
const L=preload("game_language.gd")
const R=preload("egregore_regions.gd")
const ORCHARD:=1
const ATOLL:=14
const COUNCIL:=19
const PARTY:="orchard/gardener"
const CASE:="through-ticket/v1"
const NAME:="Sella"
const COAT:=Color("509270")
const MODEL:="Kimono_Female"
const STOPS:={"met":ORCHARD,"asked":ORCHARD,"boarded":ORCHARD,"arranged":ORCHARD,
 "later":ORCHARD,"shuttle":ORCHARD,"arrived":ATOLL,"archive":COUNCIL,"mechanic":COUNCIL,"recorder":ORCHARD,"thanks":ATOLL}
const CLUES:={
 "archive":["Test timetable","Meridian archives","Between departure and arrival the timetable has one blank line. I count again. The pilot signed for three stops."],
 "mechanic":["A mechanic remembers","Meridian · Pier 04","“Forty seconds we had that door open. Funny what sticks with you. Apples. I could smell apples. No platform there on the chart.”"],
 "recorder":["Waterlogged recorder","Echo Orchard · fishing pier","Two chimes on the flight recording, then a boarding call. Under the voice I can still hear both engines running."]}
const REQUEST:="“I promised my daughter Nila a bit of our orchard. Here it is, all packed. But Reed only goes as far as the biostation and she lives on Glass Atoll. Can you get us there?”"
const REASON:="Where would the lines meet? Who’d pay for the pier? Reed and Iris couldn’t settle either question. And the trial crew logged one stop too many."
const AT_HOME:="Nila’s planted both saplings by the east canal on Glass Atoll. I’ll look for the two tubs just south of the bakery."
const NOTE:="“Nila saved room by the canal for the pair of them. Come and see how they’re doing.”"

static func passenger() -> Dictionary:
 return {"id":PARTY+"/0","label":NAME,"model":MODEL,"uniform":COAT}

# A passing private courier, not a fourth ferry or a public route. Use the
# regional clock and a guaranteed spare seat independent of the captain's ticket.
static func due(at:int) -> int:
 var approach:float=R.CONTACTS[ORCHARD].p.length()+R.CONTACTS[ATOLL].p.length()
 return at+Line.DWELL+ceili(approach/R.CRUISE_SPEED)+Line.CROSSING

static func journey(w)->Dictionary:
 return w.replays.get(CASE,w.record.memories)

static func t(h,value:String)->String:
 return L.t(value,"orchard") if h!=null and h.desktop_input else value

# A regular place on Reed, Linden and Iris. Seat 01, charter groups and field
# teams are separate. Never displace a commuting worker already assigned.
static func route(m:Dictionary)->String:
 for plan:String in Line.PLANS:
  if m.has("via/"+plan):return plan
 return ""

static func held(m:Dictionary,line:int,run:Dictionary)->bool:
 if not m.has("arranged") or m.has("arrived"):return false
 var plan:=route(m)
 if plan=="":return false
 var ticket:=Journey.quote(ORCHARD,ATOLL,int(m.arranged),plan)
 for leg:Dictionary in ticket.get("legs",[]):
  if leg.line==line and leg.run==run.number and leg.origin==run.origin and leg.arrive==run.arrive:return true
 return false

static func quote(w)->Dictionary:
 var ticket:=Journey.quote(ORCHARD,ATOLL,w.now,w.corridor)
 if ticket.is_empty():return {}
 for leg:Dictionary in ticket.legs:
  var run:=Line.service(w.now,leg.line,w.corridor)
  if run.number==leg.run and w.transit.riders(leg.line,run,w.corridor).size()>=run.riders:return {}
 return ticket

static func arrival(m:Dictionary)->int:
 var plan:=route(m)
 if plan=="":return due(int(m.arranged))
 return Journey.quote(ORCHARD,ATOLL,int(m.arranged),plan).get("arrival",-1)

# The journal and the clerk share one lead. Speaking at the counter still
# requires the local recipient. Reading an earned report works from anywhere.
static func can_refer(h)->bool:
 var w=h.flight.avionics.world
 var m:=journey(w)
 if w.replays.has(CASE) or m.has("lead") or m.has("met"):return false
 var logbook=h.training.trip.payday
 return logbook.owner_here() and (logbook.facts.has("delivery") or logbook.research_done())

# A lead only creates a Journal destination. No greeting or booking is signed.
static func refer(h)->bool:
 if not can_refer(h):return false
 var w=h.flight.avionics.world
 var m:=journey(w)
 var before:Dictionary=h.store.region_state
 m.lead=w.now
 if h.store.save(h.rows):return true
 m.erase("lead");h.store.region_state=before
 return false

static func progress(h,w,m:Dictionary)->String:
 if m.has("arrived"):return t(h,"Visit Sella by the canal south of the bakery.")
 if m.has("boarded"):return t(h,"Land at Glass Atoll with Sella aboard.")
 if m.has("arranged"):
  var via:=route(m)
  var left:=maxi(0,arrival(m)-w.now)
  if via=="":
   return t(h,"Courier to Glass Atoll · %s")%Journey.clock(left)
  var trip:=Journey.quote(ORCHARD,ATOLL,int(m.arranged),via)
  for leg:Dictionary in trip.legs:
   if w.now>=leg.arrive:continue
   var line:String=Line.NAMES[leg.line]+" "+Line.PIERS[leg.line]
   return t(h,"Transfer to %s · %s")%[line,Journey.clock(leg.leave-w.now)] if w.now<leg.leave else t(h,"%s to %s · %s")%[line,R.CONTACTS[leg.dest].name,Journey.clock(leg.arrive-w.now)]
 return t(h,"Meet Sella by Reed pier 03 on Echo Orchard.") if not m.has("met") else t(h,"Talk to Sella at pier 03 about a crossing.")

static func possible(w,op:String,site:int,own_ship:bool) -> bool:
 var m:=journey(w)
 if w.replays.has(CASE) and op not in ["met","asked","boarded","arranged"]:return false
 if STOPS.get(op,-1)!=site or m.has(op):return false
 if op in CLUES or op=="met":return true
 if op=="thanks":return m.has("arrived")
 if not m.has("met"):return false
 if op=="asked":return true
 if m.has("boarded") or m.has("arranged"):return false
 if op=="shuttle":return not quote(w).is_empty()
 if op=="boarded":return own_ship and w.passage.is_empty() and w.passengers()<w.seat_limit
 return op in ["later","arranged"]

static func choose(w,op:String,site:int,own_ship:bool) -> bool:
 if not possible(w,op,site,own_ship):return false
 if op=="boarded" and not w.embark_party(PARTY,NAME,1):return false
 var m:=journey(w)
 if op in ["boarded","arranged","shuttle"]:m.erase("later")
 if op=="shuttle":
  # Keep the original departure and timetable variant. No cached fare or
  # client-provided arrival time can shorten an existing journey.
  m["via/"+w.corridor]=w.now
  op="arranged"
 m[op]=w.now
 if op=="arranged" and w.replays.has(CASE):w.Replay.release_flight(w)
 return true

static func land(w,site:int,recalled:=false) -> bool:
 var m:=journey(w)
 if site!=ATOLL or not m.has("boarded") or m.has("arrived"):return false
 if not w.disembark_party(PARTY):return false
 if w.replays.has(CASE):
  if recalled:w.Replay.release_flight(w)
  return w.Replay.close(w,CASE,true)
 m.arrived=w.now
 w.record.record("orchard",0,"passengers","pilot",CASE,ORCHARD,ATOLL,1,0,w.now,"Sella met Nila")
 return true

static func tick(w) -> void:
 var m:=journey(w)
 if not m.has("arranged") or m.has("arrived") or w.now<arrival(m):return
 w.courier_notice=true
 if w.replays.has(CASE):w.Replay.close(w,CASE,true);return
 m.arrived=w.now
 w.record.record("orchard",0,"referral","coordinator",CASE,ORCHARD,ATOLL,1,0,w.now,"Sella met Nila")

static func valid(v:Dictionary,parties:Dictionary) -> bool:
 var book:Dictionary=v.get("record",{})
 var m:Dictionary=book.get("memories",{})
 for key in m:
  if typeof(key) not in [TYPE_STRING,TYPE_STRING_NAME] or not Line.whole(m[key]) or m[key]<0 or m[key]>v.now:return false
  if key in ["lead","invited"]:continue
  if str(key).begins_with("via/"):
   if str(key).trim_prefix("via/") not in Line.PLANS or m.get("arranged")!=m[key]:return false
   continue
  if key not in STOPS or key=="shuttle":return false
 if m.has("lead") and m.has("met") and m.met<m.lead:return false
 if m.has("later") and (not m.has("met") or m.later<m.met or m.has("arranged") or m.has("boarded")):return false
 if m.has("invited") and (not m.has("thanks") or m.invited<m.thanks):return false
 for key in ["boarded","arranged","asked"]:
  if m.has(key) and (not m.has("met") or m[key]<m.met):return false
 if m.has("boarded") and m.has("arranged"):return false
 if m.has("arranged"):
  var plan:=route(m)
  if plan!="":
   for other:String in Line.PLANS:
    if other!=plan and m.has("via/"+other):return false
   if not m.has("arrived"):
    if v.get("corridor","")!=plan:return false
    # The live roster cannot occupy the passenger's reserved place.
    for line in Line.ROUTES.size():
     var run:=Line.service(int(v.now),line,plan)
     if not held(m,line,run):continue
     var seats:int=run.riders
     for worker:Dictionary in v.get("transit",{}).get("workers",[]):
      if preload("transit_exchange.gd").aboard(worker,line,run,plan):seats-=1
     if seats<1:return false
  var time:=arrival(m)
  if time<0:return false
  if (time<=v.now)!=m.has("arrived") or (m.has("arrived") and m.arrived!=time):return false
 elif m.has("arrived") and (not m.has("boarded") or m.arrived<m.boarded):return false
 if m.has("thanks") and (not m.has("arrived") or m.thanks<m.arrived):return false
 if m.has("arrived")!=book.get("marks",{}).has("orchard"):return false
 if parties.has(PARTY)!=((m.has("boarded") and not m.has("arrived")) or v.get("replays",{}).get(CASE,{}).has("boarded")):return false
 if parties.has(PARTY):
  var guest:Variant=parties[PARTY]
  if not guest is Dictionary or guest.get("title")!=NAME or guest.get("seats")!=1 or guest.has("ticket"):return false
 return true
