# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Facts never execute a station action. A hint is recalculated both at
## selection and during the walk, so a repaired device can't remain a goal.
const Memory=preload("companion_memory.gd")
const L=Memory.L
const LOOK:={
 "radio-scanner":["Signal receiver","radio"],
 "computer":["Ship computer","terminal"],
 "cargo-slot":["Cargo module","modules"],
 "cargo":["Cargo hold","cargo"],
 "splitter":["Fuel splitter","fuel"],
 "tank":["Aquarium","fish"],
 "pilot":["Pilot seat","controller"],
 "lift":["Deck lift","next"],
}
const HELLO:=[
 "You found my nest! Want a tour?",
 "At your service, Captain.",
 "Good. Someone to share the watch.",
 "Eight sensors, and I still heard you first.",
 "Companion online.",
 "All five arms ready. Wait. Four."
]
const PET:=[
 "Just there, between my ears.",
 "A most agreeable maintenance procedure.",
 "One more. Then back to work.",
 "Curious. That makes both ears twitch.",
 "Contact confirmed.",
 "Purr protocol… still purring."
]
const WALK:=[
 "Let’s explore together.",
 "At your service, Captain.",
 "I’ll watch our backs.",
 "Which path looks more interesting?",
 "Standing by.",
 "One small step. Well, four."
]
const BACK:=[
 "I can show you around. What shall we find?",
 "Which station shall I point out, Captain?",
 "Need a hand on deck?",
 "Shall we follow a signal?",
 "Standing by.",
 "Today I remember where everything is."
]
const Pier=preload("companion_pier.gd")
const GUIDES:=["radio-scanner","cargo","splitter","computer","pilot","tank"]
const RECEIVED:="A recording is waiting on the right side of the desk."
const LOST:="The signal is drifting. Tune the weaker meter."
const FALLBACK:="Meet me at the lift. I’ll show you the way downstairs."
const UPSTAIRS:="Take the lift up. I’ll meet you at the top."
const CARGO:="Fit the compression module in the slot on the cargo rack."
const EMPTY:="The fuel splitter works even with an empty tank."
const SAVE:="The receiver needs you to retry saving the signal."
const READY:="Your recording is ready to review."
const HOW:={
 "radio-scanner":"The right screen picks up signals. Start a circular scan.",
 "computer":"The left screen shows ship systems and cargo.",
 "cargo":"Use the rack to see what’s in the hold.",
 "splitter":"Choose ice or scraps, then review the fuel yield.",
 "pilot":"Sit here to pick a destination or take off.",
 "tank":"Try the aquarium controls to move a fish here."
}
var memory
var ship
var last_signal:=""
var journal:Array[String]=[]
var hints:={}
var cooldown:=0.
var delay:=0.
var candidate:=""
var chosen:=""

func bind(home,book):
 ship=home;memory=book;reset()

func reset():
 last_signal="";candidate="";chosen=""
 cooldown=0.;delay=0.;hints.clear();journal.clear()

func text(key:String,code:="")->String:
 if code=="" or code==L.current():return Memory.t(key)
 if code=="en":return key
 var col:=L.LANGS.find(code)
 if col<0:return ""
 for row in voice_catalog():
  if row[0]==key:return row[col]
 return ""

static var _phrases:Array=[]
static func voice_catalog()->Array:
 if _phrases.is_empty():
  var contents=JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/companion.json"))
  if contents is Array:_phrases=contents
 return _phrases

func personal(lines:Array)->String:
 return lines[memory.option_for("character")]

func introduction()->String:
 return personal(BACK if memory.option_for("met") else HELLO)

func private_deck()->bool:
 return memory.allowed() and not ship.outside and not (ship.harbour.active or ship.frontier.active) and not ship.viewing_exterior and not ship.eva.active and not ship.fighter.active and not ship.rover.driving and not ship.ferry.Line.travelling(ship.flight.avionics.world.passage)

func advisory_safe()->bool:
 if not private_deck() or not ship.training.trip.safe_deck() or ship.paused or not ship.cabin_ready:return false
 if ship.walker.helm_transfer.active or ship.transit_locked or ship.suspended_for_focus:return false
 if ship.training.lesson!="" or ship.training.intro or ship.training.trip.story.preview>0 or ship.message_time>0:return false
 return not ship.walker.is_moving and not ship.lift_passage.active and not ship.foot.wheel

func signal_fact()->String:
 var w=ship.flight.avionics.world
 var link=w.calls.download
 # The emergency inbox runs on the bridge reserve even with no receiver board.
 var story=ship.training.trip.story
 var emergency:bool=story.available() and story.record.get("phase","")=="signal" and not story.record.get("heard",false)
 if not w.devices.online("radio-scanner"):return RECEIVED if emergency else ""
 if link:
  if link.retry:return SAVE
  if w.calls.connected(ship.flight.avionics) and link.efficiency()>0 and link.density>0 and link.warning():return LOST
 if emergency:return RECEIVED
 if not w.calls.heard.is_empty():return READY
 return ""

func priority()->String:
 var a=ship.flight.avionics
 var slots=a.world.devices
 for id in slots.missing_power():
  if ship.studio.service.targets.has(id):return id
 if a.fuel<1.:return "splitter"
 if signal_fact()!="":return "radio-scanner"
 return "cargo" if not slots.online() else "pilot"

func actual(key:String)->String:
 if key=="cargo" and not ship.flight.avionics.world.devices.online():return "cargo-slot"
 return key

func device_name(id:String)->String:
 if LOOK.has(id):return Memory.t(LOOK[id][0])
 return preload("deck_labels.gd").name_for(id)

func goal(key:String)->String:
 var id:=actual(key)
 var downstairs:bool=ship.studio.service.targets.has(id)
 if downstairs!=(ship.walker.position.y< -1.):return "lift"
 return id

func subject(id:String)->Vector3:
 if id=="tank":return ship.studio.aquarium.to_global(Vector3(.674,1.247,.457))
 if id=="lift":return ship.studio.lift.global_position+Vector3.UP*.562
 if id in ship.studio.service.targets:return ship.studio.service.targets[id]
 return ship.STATION_TARGETS.get(id,Vector3.ZERO)

func damaged(id:String)->bool:
 var a=ship.flight.avionics
 return ship.studio.service.targets.has(id) and (id in a.world.devices.missing_power() or (id in a.plant.PARTS and a.plant.health.get(id,100.)<100.))

func instruction(key:String)->String:
 var id:=actual(key)
 var a=ship.flight.avionics
 var slot:="cargo" if id=="cargo-slot" else id
 if slot=="radio-scanner" and signal_fact()==RECEIVED:return RECEIVED
 if a.world.devices.FACTORY.has(slot) and not a.world.devices.online(slot):
  if slot=="cargo" and ship.store.personal_modules.get("compression_matrix",0)>0:return CARGO
  return "The slot is empty. Check your equipment for its module."
 if damaged(id):return "This device needs repairs. Inspect it on the lower deck."
 if id=="radio-scanner" and signal_fact()!="":return signal_fact()
 if id=="splitter" and a.fuel<1.:return EMPTY
 return HOW.get(id,"The slot is ready.")

func hints_for_player()->Array:
 var result:=[]
 for key in [priority()]+GUIDES:
  if not result.has(key):result.append(key)
 return result

func guidance(key:String)->String:
 if goal(key)=="lift":return FALLBACK if ship.walker.position.y> -1. else UPSTAIRS
 return instruction(key)

func remember(what:String):
 if not OS.is_debug_build():return
 if journal.size()>10:journal.pop_front()
 journal.append(what)

func poll(dt:float)->String:
 cooldown=maxf(0.,cooldown-dt)
 if not memory.allowed():return ""
 var freq:int=memory.option_for("frequency")
 var state:="" if not private_deck() else signal_fact()
 if state!=last_signal:
  hints.erase(last_signal)
  last_signal=state
 if ship.flight.avionics.fuel>=1.:hints.erase(EMPTY)
 if state==RECEIVED or memory.option_for("radio_note")!=0:state=""
 if state=="" and ship.flight.avionics.fuel<1. and memory.option_for("fuel_note")==0:state=EMPTY
 if state=="" and freq>=2 and cooldown<=0. and not hints.has(Pier.TIP) and memory.option_for("met") and not memory.option_for("hush") and memory.option_for("order")=="follow" and ship.flight.avionics.fuel>=1. and advisory_safe():
  if Pier.timely(ship,memory):state=Pier.TIP
 if state=="" or not memory.option_for("met") or memory.option_for("hush") or memory.option_for("presence")==3 or freq==0 or memory.option_for("order")=="nest":
  chosen="";candidate="";delay=0.;return ""
 if freq==1 and state==READY:state=""
 if not advisory_safe() or cooldown>0 or hints.has(state):
  if candidate!="":remember(candidate+" / busy")
  candidate="";delay=0.;return ""
 if state!=candidate:
  candidate=state;delay=0.;remember(candidate+" / listen");return ""
 delay+=dt
 if delay<(6. if state==Pier.TIP else 1.7):return ""
 chosen=candidate;candidate=""
 if chosen=="":return ""
 if chosen==Pier.TIP:
  # The next ordinary save carries this memory, as with a landing. Do
  # not force a storage transaction from an idle line.
  ship.store.companion.suggested_pier=ship.visit_berth()
 hints[chosen]=true
 remember(chosen+" / shown");cooldown=26. if freq==3 else 74.
 return chosen
