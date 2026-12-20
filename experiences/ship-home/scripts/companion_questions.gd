# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Answers are projections of the player's own log and live readings, not
## another quest journal. No state writes, transactions or automatic travel.
const Pier=preload("companion_pier.gd")
const Orchard=preload("orchard_passage.gd")
const STATUS:="Hull %d%%. Fuel %d out of %d."
const BUS:="The %s module is missing. The slot is below deck."
const REPAIR:="%s is at %d%%. Check it on the lower deck."
const PRIORITY:="What needs attention?"
const LOG:="What have we done?"
const CARGO:="What about cargo?"
const PROMISE:="Where is the delivery?"
const SELLA:="How is Sella?"
const LANDINGS:=[
 "I remember %s. That was our latest landing.",
 "Our last port of call was %s, Captain.",
 "Last stop, %s. I still have the bearing.",
 "Last time we touched down at %s. Can we go back?",
 "Last landing recorded at %s.",
 "All eight feet say %s. For once they agree."
]

static func add(book:Dictionary,id:String,title:String,icon:String,source:String,args:=[],dest:=""):
 book[id]={"title":title,"icon":icon,"line":source,"args":args,"target":dest}

static func answer(facts,row:Dictionary,code:="")->String:
 var line:String=facts.text(row.line,code)
 return (line%row.args if not row.args.is_empty() else line) if line!="" else ""

static func list(facts)->Dictionary:
 var h=facts.ship
 if not h or not facts.memory.allowed() or not facts.memory.option_for("met"):return {}
 var a=h.flight.avionics
 var w=a.world
 var d=w.devices
 var aboard:bool=facts.private_deck()
 var book:={}
 if aboard:
  # A flight controller outranks a commodity. The ship can survey and
  # return without a cargo board, so it never counts as a launch fault.
  for id in d.POWER:
   if not d.online(id):
    add(book,"repair",PRIORITY,"modules",BUS,[facts.device_name(id)],id)
    break
  if not book.has("repair"):
   var choice:=""
   for part in a.plant.PARTS:
    if not h.studio.service.targets.has(part) or not d.online(part):continue
    if a.plant.health.get(part,100.)<a.plant.health.get(choice,100.):choice=part
   if choice!="":
    add(book,"repair",PRIORITY,"modules",REPAIR,[facts.device_name(choice),floori(a.plant.health[choice])],choice)
  if a.fuel<1.:add(book,"empty","Where can we get fuel?","fuel",facts.EMPTY,[],"splitter")
  var radio:String=facts.signal_fact()
  if radio!="":add(book,"receiver","Did we hear anything?","radio",radio,[],"radio-scanner")
 var guide=h.computer.freight
 var load:Dictionary=guide.manifest()
 if not load.is_empty() and load.stage in [1,2]:
  var where:int=guide.destination(load)
  if where>=0 and where<h.flight.Regions.CONTACTS.size():
   var name:String=h.flight.Regions.CONTACTS[where].name
   add(book,"freight",PROMISE,"cargo","Unload at %s. The freight desk has the receipt." if load.stage==2 else "Pick up the shipment at %s before leaving.",[name])
 elif aboard and not d.online():
  add(book,"cargo",CARGO,"cargo","Fit the module downstairs for freight. You can survey without it." if h.store.personal_modules.get("compression_matrix",0)>0 else facts.instruction("cargo"),[],"cargo")
 # Consult only the actual witnesses of a meeting, never the unrevealed
 # destination, hidden story clues, or another crew member's passenger list.
 var m:Dictionary=Orchard.journey(w)
 if m.has("invited"):
  add(book,"guest",SELLA,"friends","They invited us back to the canal on Glass Atoll.")
 elif m.has("thanks"):
  if not facts.memory.option_for("past_trees"):add(book,"guest",SELLA,"friends","Remember the two saplings at the canal on Glass Atoll?")
 elif m.has("arrived"):
  add(book,"guest",SELLA,"friends","Meet Sella at the canal south of the bakery on Glass Atoll.")
 elif m.has("boarded"):
  add(book,"guest",SELLA,"friends","Sella is aboard. She needs a ride to Glass Atoll.")
 elif m.has("arranged"):
  add(book,"guest",SELLA,"friends","Her trip is booked. Check the journal for her next stop.")
 elif m.has("met") or m.has("lead"):
  add(book,"guest",SELLA,"friends","Let’s meet Sella at Reed pier 03 on Echo Orchard.")
 var logs:Dictionary=h.training.trip.payday.facts
 if logs.has("delivery") and not facts.memory.option_for("past_delivery") and logs.delivery.dest in h.flight.Regions.PORT_CONTACT:
  var port:String=h.flight.Regions.CONTACTS[logs.delivery.dest].name
  add(book,"receipt",LOG,"manual","Our first shipment went to %s. The receipt is in the journal.",[port])
 elif logs.has("study") and not facts.memory.option_for("past_study") and h.store.field_scans.has(logs.study.id):
  add(book,"study",LOG,"manual","I remember our first survey. Dr. Neri has the report at %s.",[h.flight.NAMES[h.flight.lab.SITE]])
 if aboard:
  add(book,"health","How’s the ship?","ship",STATUS,[floori(a.hull),floori(a.fuel),int(a.TANK)])
 var spot:=Pier.topic(h,facts.memory)
 if not spot.is_empty():book["pier"]=spot
 var last:int=h.store.companion.get("last_port",-1)
 if last>=0 and last<h.flight.NAMES.size():
  add(book,"landing","Where did we last land?","clock",facts.personal(LANDINGS),[h.flight.NAMES[last]])
 if not aboard and h.visit_berth()>=0 and h.visit_berth()<h.flight.NAMES.size():
  add(book,"site","Where are we?","pin","We’re at %s.",[h.flight.NAMES[h.visit_berth()]])
 return book
