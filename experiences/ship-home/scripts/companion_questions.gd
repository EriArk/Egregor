# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Answers are projections of the player's own log and live readings, not
## another quest journal. No state writes, transactions or automatic travel.
const Pier=preload("companion_pier.gd")
const Orchard=preload("orchard_passage.gd")
const STATUS:="Our hull’s at %d%% and we’ve got %d out of %d fuel left."
const BUS:="There’s an empty slot on the lower deck. We need the module for %s."
const REPAIR:="I’d start on the lower deck with %s. It’s down to %d%%."
const PRIORITY:="What needs fixing?"
const LOG:="What trips do you remember?"
const CARGO:="What about cargo?"
const PROMISE:="Where’s this cargo going?"
const SELLA:="How is Sella?"
const LANDINGS:=[
 "At %s. I like saying “we’ve landed”. Especially the “we” bit.",
 "At %s, Captain. I took the liberty of remembering for both of us.",
 "At %s. I still brace for the bump, even on a soft landing. Old habit.",
 "At %s. Next time I want to see how long the water in the aquarium keeps rocking after we stop.",
 "Last landing recorded at %s.",
 "I asked all four tentacles. They say %s. Our first unanimous vote!"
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
   add(book,"freight",PROMISE,"cargo","It’s aboard. We unload at %s. The freight desk there needs your confirmation." if load.stage==2 else "We’ve got the job, but the cargo’s still at %s. That’s where we load up.",[name])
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
  if Orchard.route(m)!="":
   add(book,"guest",SELLA,"friends","Her trip is booked. Check the journal for her next stop.")
  else:
   add(book,"guest",SELLA,"friends","The courier found room for Sella. And both apple trees! The journal says how long till they arrive.")
 elif m.has("met") or m.has("lead"):
  add(book,"guest",SELLA,"friends","Let’s meet Sella at Reed pier 03 on Echo Orchard.")
 var logs:Dictionary=h.training.trip.payday.facts
 if logs.has("delivery") and not facts.memory.option_for("past_delivery") and logs.delivery.dest in h.flight.Regions.PORT_CONTACT:
  var port:String=h.flight.Regions.CONTACTS[logs.delivery.dest].name
  add(book,"receipt",LOG,"manual","Our first delivery! They took the cargo at %s. That receipt in our journal deserves a frame.",[port])
 elif logs.has("study") and not facts.memory.option_for("past_study") and h.store.field_scans.has(logs.study.id):
  add(book,"study",LOG,"manual","Our first field reading! I’d love to sit down with Dr. Neri at %s and compare notes.",[h.flight.NAMES[h.flight.lab.SITE]])
 if aboard:
  add(book,"health","How’s the ship?","ship",STATUS,[floori(a.hull),floori(a.fuel),int(a.TANK)])
 var spot:=Pier.topic(h,facts.memory)
 if not spot.is_empty():book["pier"]=spot
 var last:int=h.store.companion.get("last_port",-1)
 if last>=0 and last<h.flight.NAMES.size():
  add(book,"landing","Where did we land last?","clock",facts.personal(LANDINGS),[h.flight.NAMES[last]])
 if not aboard and h.visit_berth()>=0 and h.visit_berth()<h.flight.NAMES.size():
  add(book,"site","Where are we?","pin","We’re at %s.",[h.flight.NAMES[h.visit_berth()]])
 return book
