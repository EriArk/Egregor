# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Home owns the page, input and reveal. The companion keeps her own camera
## and speech queue, even when the captain chooses text or the headset.
const L=preload("../game_language.gd")
const ID:="companion/fox"
const DOMAIN:="helper-talk"
# Same order as the six personalities in companion_memory.gd.
const ASIDES:=[
 "I like the little click your boots make. I know it’s you before I look up.",
 "I can offer you my full attention. Tea is a little beyond my fittings.",
 "A quiet watch is a good watch. It’s better with company.",
 "I wonder how the ship sounds to a fish in the tank.",
 "Listening with both ears. One would do, but I like to be thorough.",
 "My left ear votes for a nap. My right ear wants to hear everything."
]
const AGAIN:=[
 "Sometimes I purr just to hear the deck hum along.",
 "Shall I keep you company? No appointment needed.",
 "Funny how your footsteps make this place feel like home.",
 "If I could draw a chart of sounds, what would we put in the middle?",
 "Requesting permission to spend a moment doing absolutely nothing.",
 "Four arms, two ears, one very ticklish spot. Classified."
]
const SHORE:=[
 "I like to listen with one ear to the ground. A whole other world down there!",
 "If I hover, I can hear your steps without mine getting in the way."
]
const HEADSET:=[
 "You can whisper. I’m right here in your ear.",
 "I’ll keep you company on this end of the line."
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
