# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A notice unlocks the local timetable. Its times belong to this region,
## never the other captain's save or the dispatch server's wall clock.
const Sight=preload("sightline.gd")
const Line=Sight.Line
const Words=preload("inscription.gd")
const Owner=preload("../supper/receipt.gd")
const Ports=preload("../school_map/words.gd")
const Clock=preload("../linden_plans/schedule.gd")
const Journey=preload("../ferry_journey.gd")
const ID:="reed-window"

static func t(key:String)->String:
 return Words.L.t(key,"meridian-schedule")

static func visible_to(pc,w)->bool:
 var h=pc.ship
 if not Owner.owner(h) or h.store.pilot.world!=w:return false
 var feed=pc.captain_freight
 if feed.reed.open and feed.profile==h.profile and feed.account_id==h.store.pilot.actor:return true
 return w.record.clock_post.get("choice")=="public" and w.record.Courier.question(w.record)

# The two legs are not mirror images in time. Use the observed route's
# own ephemeris, including the current pass right up to the second rim.
static func interval(run:Dictionary)->Dictionary:
 var edges:=Sight.transit(run)
 var start:int=run.number*Line.LEG*1000
 return {"run":run,"enter":start+edges.x,"exit":start+edges.y}

static func upcoming(now:int)->Dictionary:
 var window:=interval(Sight.service(now))
 if now*1000>=window.exit:window=interval(Sight.service(window.run.arrive))
 return window

static func stamp(ms:int)->String:
 var suffix:String=Words.t("seconds")%[0,ms%1000]
 return Clock.clock_text(floori(ms*.001))+suffix.substr(1)

static func countdown(window:Dictionary,now:int)->String:
 if now*1000>=window.exit:return ""
 var left:int=window.enter-now*1000
 if left<=0:return t("Between the rings")
 return t("Rings in %s")%Journey.clock(ceili(left*.001))

static func entry(now:int)->Dictionary:
 var window:=upcoming(now)
 var run:Dictionary=window.run
 var route:=Ports.contact(run.origin)+" → "+Ports.contact(run.dest)
 var range_text:=stamp(window.enter)+" – "+stamp(window.exit)
 var body:=PackedStringArray([route,t("Regional time"),range_text,countdown(window,now),"",
  t("Look out for two bands of light. Between them, a second hand starts up in the old waiting hall.")])
 return {"id":ID,"name":t("The rings of the Meridian"),"symbol":"course","second":now,
  "measure":t("Pier %s  ·  %s")%[Line.PIERS[Sight.LINE],Line.NAMES[Sight.LINE]],"body":"\n".join(body)}

static func list(pc,w,sector:int)->void:
 if sector==Sight.Course.Regions.CONTACTS[Sight.Course.COVE].sector and visible_to(pc,w):
  pc.items.append(entry(w.now))

static func ticket(pc,w,lead_ms:=-1)->String:
 if not Line.travelling(w.passage) or Line.route(w.passage)!=Sight.LINE or not visible_to(pc,w):return ""
 var window:=interval(Line.voyage(w.passage))
 if lead_ms>=0 and window.enter-w.now*1000>lead_ms:return ""
 return countdown(window,w.now)
