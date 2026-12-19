# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One private campaign. The two operators have no public connection yet.
## Derive phase from the permanent witnesses so receipts cannot advance the story twice.
const Line=preload("public_line.gd")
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
 "arrived":ATOLL,"archive":COUNCIL,"mechanic":COUNCIL,"recorder":ORCHARD,"thanks":ATOLL}
const CLUES:={
 "archive":["Test timetable","Meridian archives","The timetable lists a departure, an empty row and an arrival. The pilot signed for three stops."],
 "mechanic":["A mechanic remembers","Meridian · Pier 04","“We had the door open for forty seconds. I remember the smell of apples. There was no platform on the chart.”"],
 "recorder":["Waterlogged recorder","Echo Orchard · fishing pier","The flight log plays two chimes. A voice calls for passengers to board. Both engines were still running."]}
const REQUEST:="“My daughter Nila lives on Glass Atoll. I promised her a piece of our orchard. Reed only goes to the biostation. Can you help me get there?”"
const REASON:="Reed and Iris never agreed where to meet or who would pay for the pier. The trial crew also logged an extra stop."
const AT_HOME:="Nila planted the saplings by the east canal. Visit the two planters south of the bakery on Glass Atoll."
const NOTE:="“Nila kept a place for both trees. Come and see them by the canal.”"

static func passenger() -> Dictionary:
 return {"id":PARTY+"/0","label":NAME,"model":MODEL,"uniform":COAT}

# A passing private courier, not a fourth ferry or a public route. Use the
# regional clock and a guaranteed spare seat independent of the captain's ticket.
static func due(at:int) -> int:
 var approach:float=R.CONTACTS[ORCHARD].p.length()+R.CONTACTS[ATOLL].p.length()
 return at+Line.DWELL+ceili(approach/R.CRUISE_SPEED)+Line.CROSSING

static func journey(w)->Dictionary:
 return w.replays.get(CASE,w.record.memories)

static func possible(w,op:String,site:int,own_ship:bool) -> bool:
 var m:=journey(w)
 if w.replays.has(CASE) and op not in ["met","asked","boarded","arranged"]:return false
 if STOPS.get(op,-1)!=site or m.has(op):return false
 if op in CLUES or op=="met":return true
 if op=="thanks":return m.has("arrived")
 if not m.has("met"):return false
 if op=="asked":return true
 if op not in ["boarded","arranged"] or m.has("boarded") or m.has("arranged"):return false
 return op=="arranged" or (own_ship and w.passage.is_empty() and w.passengers()<w.seat_limit)

static func choose(w,op:String,site:int,own_ship:bool) -> bool:
 if not possible(w,op,site,own_ship):return false
 if op=="boarded" and not w.embark_party(PARTY,NAME,1):return false
 journey(w)[op]=w.now
 return true

static func land(w,site:int) -> bool:
 var m:=journey(w)
 if site!=ATOLL or not m.has("boarded") or m.has("arrived"):return false
 if not w.disembark_party(PARTY):return false
 if w.replays.has(CASE):return w.Replay.close(w,CASE,true)
 m.arrived=w.now
 w.record.record("orchard",0,"passengers","pilot",CASE,ORCHARD,ATOLL,1,0,w.now,"Sella met Nila")
 return true

static func tick(w) -> void:
 var m:=journey(w)
 if not m.has("arranged") or m.has("arrived") or w.now<due(m.arranged):return
 w.courier_notice=true
 if w.replays.has(CASE):w.Replay.close(w,CASE,true);return
 m.arrived=w.now
 w.record.record("orchard",0,"referral","coordinator",CASE,ORCHARD,ATOLL,1,0,w.now,"Sella met Nila")

static func valid(v:Dictionary,parties:Dictionary) -> bool:
 var book:Dictionary=v.get("record",{})
 var m:Dictionary=book.get("memories",{})
 for key in m:
  if key not in STOPS or not Line.whole(m[key]) or m[key]<0 or m[key]>v.now:return false
 for key in ["boarded","arranged","asked"]:
  if m.has(key) and (not m.has("met") or m[key]<m.met):return false
 if m.has("boarded") and m.has("arranged"):return false
 if m.has("arranged"):
  var time:=due(int(m.arranged))
  if (time<=v.now)!=m.has("arrived") or (m.has("arrived") and m.arrived!=time):return false
 elif m.has("arrived") and (not m.has("boarded") or m.arrived<m.boarded):return false
 if m.has("thanks") and (not m.has("arrived") or m.thanks<m.arrived):return false
 if m.has("arrived")!=book.get("marks",{}).has("orchard"):return false
 if parties.has(PARTY)!=((m.has("boarded") and not m.has("arrived")) or v.get("replays",{}).get(CASE,{}).has("boarded")):return false
 if parties.has(PARTY):
  var guest:Variant=parties[PARTY]
  if not guest is Dictionary or guest.get("title")!=NAME or guest.get("seats")!=1 or guest.has("ticket"):return false
 return true
