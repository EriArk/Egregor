# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A service radio, the gauges and a real delivery ticket tell one local
## story. Players can start at any one of the four observation points.
const L=preload("ledger.gd")
const Course=L.Course
const Gauge=preload("gauge.gd")
const STATIONS:={"port":"Supply desk","garden":"Nursery valve","dam":"Intake gate","drive":"Brake and rings","mine":"Pump shed"}
const SIGHTS:={"port":"Watch the ore traffic","garden":"Check the young trees","dam":"See the spillway","drive":"Look through the rings","mine":"Inspect the vein"}
const NAMES:={"port":"Dispatcher","garden":"Orchard keeper","dam":"Lock keeper","drive":"Clockmaker","mine":"Shift foreman"}
const CLUES:={"port":"The ore tug’s still here asking when it can leave. The mine cage is underwater.",
 "garden":"See where the old gauge stopped? Notch %d. That was our water level.",
 "dam":"Watch the water at the gate. It’s running back upstream.",
 "drive":"Brake the outer ring. See the notches on the inner ring? Eight in a full turn.",
 "mine":"The cage has sunk below its mark. Count the stripes from that mark down."}
const PAST:={"port":"First cart’s on its way, loaded to the brim. Now I can give that tug a departure time.",
 "garden":"I checked that branch yesterday. Bare to the tip. Look at the buds now!",
 "dam":"Hear that rush? The spillway’s taking the extra water again.",
 "drive":"I could set my watch by that little wheel again.",
 "mine":"That’s the lower landing back in use. I can send my shift down again."}
const MUTATIONS:=["water_note","water_ticket","water_cancel","water_supply","water_survey","water_crew","water_sample"]
const TURN:=["water_brake","water_less","water_more","water_release","water_match"]
const CHANGE:=["water_supply","water_survey","water_crew"]
const BACK:="water_back"

static func t(s:String)->String:return L.t(s)
static func next(v,h)->String:
 var run:Course=h.status(v)
 if h.role=="port":
  if run.stamped:return "water_door"
  return "water_vista" if run.complete() else "water_clue"
 if h.role=="mine" and run.stamped:return "water_station"
 if not run.found(h.role):return "water_clue"
 if run.complete():return "water_vista"
 if h.role=="drive" and run.understood():return "water_station"
 return "water_door"

static func clue(h,place:String)->String:
 var net:L.Net=h.network
 match place:
  "garden":return t("Old level   ·   %d")%(net.datum+1)
  "dam":return t("Correction   ·   clockwise" if net.turn==1 else "Correction   ·   counterclockwise")
  "mine":return t("Stripes below the mark   ·   %d")%net.depth
  "drive":return t("After notch 8, count from 1 again.")
 return ""

static func season(v,h)->String:
 var run:Course=h.status(v)
 var now:=L.clock(v.ship)
 if h.role=="garden":return t("New leaves   ·   %d%%")%roundi(100.*run.growth(now))
 if h.role=="mine":return t("Flood level   ·   %d%%")%roundi(100.*run.water(now))
 if run.remaining(now)>0:return t("Pump %s")%L.duration(run.remaining(now))
 if run.complete():return L.line(run,now)
 return h.ledger(v).direction(v.ship,h.network.region) if h.ledger(v).records.has(h.network.region) else t("Follow the copper marks on the landing pads.")

static func data(v,h,spot:String)->Array:
 var run:Course=h.status(v)
 var now:=L.clock(v.ship)
 var active:=run.remaining(now)>0
 var live:=run.carries(now)
 var body:=t(CLUES[h.role])
 var note:=season(v,h)
 if h.role=="garden":body=body%(h.network.datum+1)
 if spot=="clue":
  if h.role!="port":note=clue(h,h.role)
  if h.role=="drive" and run.understood():note=Gauge.ruled(h.network)
  if h.role=="port" and h.ledger(v).records.has(h.network.region):body=t("Put all four readings together and we’ll know how to reverse the drive.")
  if h.role!="port" and run.found(h.role) and not run.complete():body=t("You’ve already got this reading in your journal.")
  if run.complete():body=t(PAST[h.role]) if live else t("The pumps are running. It’ll take a little while for the water to drop.")
  return [body,note]
 if spot=="station":
  match h.role:
   "port":
    body=t("The mine can run a spare pump on one block of ice and a relay.")
    note=t("Delivery to %s pays %d cr.")%[v.Log.address(h.network.sites.mine),L.FEE]
    if run.stamped:body=t("Waybill stamped. The cargo stays in your hold until you hand it over.")
   "garden":
    body=t("You’d be surprised how far we’ve walked with a watering can to keep these saplings alive.")
   "dam":
    body=t("I’ve checked the gate. It’s sound. The drive’s pulling the water upstream.")
   "drive":
    body=t("Guesswork’s a fine way to ruin a clock. I need all four readings.")
    if run.understood():body=t("Brake on. Turn the ring till the pins line up. Then release the brake.");note=Gauge.ruled(h.network)
   "mine":
    body=t("We’ve got a spare pump here. The port can stamp a waybill for the supplies.")
    note=v.Log.address(h.network.sites.port)+"    ·    "+t("Supply desk")
    if run.stamped:
     body=t("That load will keep the spare pump going for twelve minutes.")
     note=t("1 ice block + 1 relay   ·   %d cr")%L.FEE
 if spot=="vista":
  match h.role:
   "port":body=t("That lighter’s ready to sail. I can’t send it out without ore.")
   "garden":body=t("It’s the youngest roots I worry about. They need water running past them.")
   "dam":body=t("I’m used to raising my voice here. The sluice has been quiet for days.")
   "drive":body=t("Get those two rings in step and the water will run downhill again.")
   "mine":body=t("There’s a seam down there. You’ll see it when the water drops.")
 if active:
  body=t("The spare pump’s buying us time. We still need to fix the drive.")
  note=t("Pump %s")%L.duration(run.remaining(now))
 elif run.complete():
  note=season(v,h)
  body=t(PAST[h.role]) if live else t("The pumps are running. It’ll take a little while for the water to drop.")
  if h.role=="garden" and run.growth(now)<.12:body=t("There! The first drops have made it down to the roots.")
  if h.role=="mine" and spot=="vista" and now-run.fixed>=Course.DRAIN:
   match run.access:
    Course.Access.NONE:body=t("Who do we put in charge of the seam, the surveyors or my crew?");note=t("The decision is permanent for this pilot.")
    Course.Access.SURVEY:body=t("My crew’s leaving the seam untouched for the surveyors.");note=t("Research reserve")
    Course.Access.CREW:body=t("My crew set aside three titanium samples for you, all told.");note=t("Titanium left   ·   %d")%(Course.LIMIT-run.samples)
 return [body,note]

static func options(v,h)->void:
 var rows:=[]
 for mark:String in ["clue","station","vista","door"]:
  var key:="water_"+mark
  rows.append(["water_find",h.label(key),key])
 rows.append(["leave",v.Log.t("Return to helm")])
 rows.append(["close",v.Log.t("Back")])
 v.open_menu(rows,"",false)

static func tasks(v,h,here:String)->Array:
 var run:Course=h.status(v)
 var now:=L.clock(v.ship)
 var rows:=[]
 if here=="water_clue" and not run.complete():
  if h.role=="port":
   if not h.ledger(v).records.has(h.network.region):rows.append(["water_note",t("Investigate the delay")])
  elif not run.found(h.role):rows.append(["water_note",t("Record the reading")])
 if here=="water_station" and not run.complete():
  if h.role=="port" and not run.stamped and run.remaining(now)==0:rows.append(["water_ticket",t("Get a waybill")])
  if h.role=="mine" and run.stamped:rows.append(["water_supply",t("Deliver the pump supplies")])
  if h.role in ["mine","port"] and run.stamped:rows.append(["water_cancel",t("Return the waybill")])
  if h.role=="drive" and run.understood():rows.append(["water_brake",t("Apply the brake")])
 if here=="water_vista" and h.role=="mine" and run.complete() and now-run.fixed>=Course.DRAIN:
  if run.access==Course.Access.NONE:
   rows.append(["water_survey",t("Leave it to the surveyors")])
   rows.append(["water_crew",t("Leave it to the miners")])
  elif run.access==Course.Access.CREW and run.samples<Course.LIMIT:rows.append(["water_sample",t("Collect one titanium sample")])
 if h.ledger(v).records.has(h.network.region) and not run.complete():
  rows.append(["water_course",t("Mark the next stop")])
 for spot:String in ["station","vista","clue","door"]:
  var key:="water_"+spot
  if here!=key:rows.append(["water_find",h.label(key),key])
 rows.append(["close",v.Log.t("Back")])
 return rows

static func open(v,h,here:String)->void:
 var spot:=here.trim_prefix("water_")
 var script:=data(v,h,spot)
 v.open_menu(tasks(v,h,here),here,false)
 h.focus(v,spot)
 h.audio.touch(spot)
 v.conversation.show(v,t(NAMES[h.role]),script[0],script[1],v.entry.key+"/keeper","warm")

static func controls(v,h)->void:
 var rows:=[["water_less",t("One notch counterclockwise")],["water_more",t("One notch clockwise")],
  ["water_release",t("Release the brake")]]
 if h._mistakes>=2:rows.append(["water_match",t("Match the readings")])
 rows.append(["close",v.Log.t("Back")])
 v.open_menu(rows,"water_station",false)
 v.cursor=2
 h.focus(v,"station")

static func hint(v,h,row:Array)->String:
 match row[0]:
  "water_show":return t("Find the copper lift on the pad")
  "water_find":return t("Show the way")
  "water_note":return L.title(h.network)
  "water_course":return h.ledger(v).direction(v.ship,h.network.region)
  "water_ticket","water_supply":
   var reason:=L.needs_stock(v.ship)
   if reason!="":return reason
   return t("1 ice block + 1 relay   ·   %d cr")%L.FEE
  "water_cancel":return t("Keep the cargo aboard")
  "water_crew":return t("A working mine with three samples")
  "water_survey":return t("Keep the seam intact")
  "water_sample":return t("Titanium left   ·   %d")%(Course.LIMIT-h.status(v).samples)
  "water_brake":return t("Brake first to unlock the dial")
  "water_match":return t("Align the pins, then release the brake")
  "water_less","water_more","water_release":return t("Tap a notch or turn with left and right")
  BACK:return v.Log.t("Back")
 return h.caption()

static func choose(v,h,row:Array)->void:
 var action:String=row[0]
 if action=="water_show":
  if h.ready(v):v.close_menu();v.guide=h.LIFT
  return
 if not h.inside():return
 if action=="water_find":
  v.close_menu();v.guide=row[2]
  return
 var here:String=h.nearby(v)
 if v.contact=="" or here!=v.contact:return
 if action==BACK:open(v,h,here);return
 if action=="water_course":
  if not h.ledger(v).mark(v.ship,h.network.region):return
  v.close_menu();v.guide=next(v,h)
  v.notify(h.ledger(v).direction(v.ship,h.network.region));return
 if action in TURN:h.operate(v,action);return
 if action not in MUTATIONS:return
 if action in CHANGE and (row.size()<3 or row[2]!=true):
  var agreed:=t("Confirm delivery") if action=="water_supply" else t("Confirm this choice")
  var caption:=hint(v,h,row)
  v.open_menu([[BACK,v.Log.t("Back")],[action,agreed,true]],here,false)
  v.confirm=true
  v.conversation.show(v,row[1],caption,t("The decision is permanent for this pilot.") if action!="water_supply" else t("The ice and relay leave your hold on delivery."),v.entry.key+"/keeper","warm")
  return
 commit(v,h,action)

static func commit(v,h,action:String)->void:
 var failure:String=h.ledger(v).change(v.ship,v.id,action)
 if failure!="":
  v.close_menu();v.notify(failure)
  v.ship.sound.cue("warn",-11.,.94)
  return
 h.winch.clear()
 v.close_menu();v.guide=next(v,h)
 h.audio.touch("station" if action!="water_note" else "clue")
 v.ship.sound.cue("clear",-12.,.93)
 var line:String=h.ledger(v).direction(v.ship,h.network.region)
 match action:
  "water_note":
   if h.role!="port" and v.guide!="water_door":line=clue(h,h.role)
  "water_supply":line=t("Pump %s")%L.duration(Course.SUPPLY)
  "water_sample":line=t("Titanium left   ·   %d")%(Course.LIMIT-h.status(v).samples)
  "water_survey":line=t("Research reserve")
  "water_crew":line=t("A working mine with three samples")
 v.notify(line)

