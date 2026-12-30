# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Home owns the page, input and reveal. The companion keeps her own camera
## and speech queue, even when the captain chooses text or the headset.
const L=preload("../game_language.gd")
const ID:="companion/fox"
const DOMAIN:="helper-talk"
# Same order as the six personalities in companion_memory.gd.
const ASIDES:=[
 "There’s a little double click to your step. I always know it’s you before I even look up.",
 "You have my undivided attention, Captain. I’d offer you tea as well, but I seem to be missing a spout.",
 "Give me a quiet watch any day. Especially if it’s you and me on it.",
 "If we dipped a microphone into the aquarium, could we hear the ship the way a fish does?",
 "Both ears on duty. One would be sufficient, but I like to cross-check.",
 "My left ear votes for a nap. My right ear wants to hear everything."
]
const AGAIN:=[
 "Sometimes I start purring very softly, just to see if the deck will hum along. It does.",
 "Shall I keep you company, Captain? Let me see… Yes, I can give you the rest of my watch.",
 "I’d know your footsteps on any deck. Soon as I hear them, I’m home.",
 "Let’s draw a map of the ship with nothing but sounds. Which one goes right in the middle?",
 "Requesting one minute of complete idleness. Shall I put you down for one too?",
 "Four tentacles, two ears and one very ticklish spot. No, you don’t get to guess where."
]
const SHORE:=[
 "Have you ever listened with one ear to the ground? I keep wondering what they’re all so busy with down there.",
 "Know why I like to hover? I can listen to your footsteps without mine getting in the way."
]
const HEADSET:=[
 "You can whisper. I’m right here in your ear.",
 "Still here. You don’t have to keep talking for me to stay."
]
static var _translations:Array=[]
var panel
var sources:Array=[]
var values:Array=[]
var current:=-1
var stamp:=-1

static func greeting(link,first:String)->Array:
 var n:int=link.ship.speech.visits(ID)
 var style:int=link.memory.option_for("character")
 var aside:String=ASIDES[style] if n%2==0 else AGAIN[style]
 if link.memory.headset():aside=HEADSET[n%2]
 elif link.ship.outside:aside=SHORE[n%2]
 return [first,aside]

# Preserve the exact original keys for the recording bank. For additional
# lines the optional local synthesizer can speak a different display locale.
static func words(facts,source:String,code:="")->String:
 if source not in ASIDES and source not in AGAIN and source not in SHORE and source not in HEADSET:
  return facts.text(source,code)
 if code=="" or code==L.current():return L.t(source,DOMAIN)
 if code=="en":return source
 var column:=L.LANGS.find(code)
 if column<0:return ""
 if _translations.is_empty():
  var rows:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/"+DOMAIN+".json"))
  if rows is Array:_translations=rows
 for row in _translations:
  if row is Array and row.size()==L.LANGS.size() and row[0]==source:return row[column]
 return ""

func active()->bool:
 return current>=0

func begin(card,lines:Array,args:Array=[],note:="")->bool:
 var link=card.link
 var speech=link.ship.speech
 if active() or speech.visible or not card.visible or not link.memory.allowed() or link.memory.option_for("presence")==3:return false
 var pages:Array[String]=[]
 for key in lines:
  var text:=words(link.facts,key)
  if text.is_empty():return false
  pages.append(text if args.is_empty() else text%args)
 var actor:Node3D=link.fox if link.memory.visible() and not link.remote_show else null
 var options:={"blocked":true,"camera":false,"note":note,"alive":_alive,"done":_done}
 if not speech.begin(ID,link.memory.name_for(),pages,actor,options):return false
 panel=card;sources=lines;values=args
 card.cancel_contact();card.paper.hide()
 _read(0)
 return true

func _alive()->bool:
 # Home holds walker.stationary during speech. can_talk() is an entry
 # condition only, as it would reject the very next frame of this visit.
 if not is_instance_valid(panel) or not panel.visible:return false
 var link=panel.link
 return link.memory.allowed() and link.memory.option_for("presence")!=3 and is_instance_valid(link.companion_camera) and link.companion_camera.current

func _read(index:int):
 current=index
 stamp=panel.link.ship.speech.stamp
 panel.link.speak(sources[index],true,values)

func tick():
 if not active():return
 var speech=panel.link.ship.speech
 if not speech.visible or speech.page.identity!=ID:
  _done("");return
 if speech.stamp==stamp:return
 # A manual reveal changes the input surface without turning the page.
 # Let a recording continue when the text finishes naturally.
 var index:int=speech.page.page
 panel.link.quiet()
 stamp=speech.stamp
 if index!=current and index<sources.size():
  current=index
  if not speech.page.full() or panel.link.ship.preferences.values.get("Dialogue speed")=="Instant":_read(index)

func stop():
 if not active():return
 var speech=panel.link.ship.speech
 if speech.visible and speech.page.identity==ID:speech.interrupt()
 else:_done("")

func _done(answer:String):
 if not active():return
 current=-1;stamp=-1;sources=[];values=[]
 var card=panel
 panel=null
 if not is_instance_valid(card):return
 card.link.quiet()
 card.reply_done(answer)
