# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Per pilot, not per hull. Only observed, low-risk local facts. Never send
## a companion record to a guest, the crew bridge, the market or the radio.
const L=preload("game_language.gd")
const NATURES:=["Companion","Butler","Veteran","Explorer","Protocol","Eccentric"]
const LEVELS:=["On request","Important only","Normal","Chatty"]
const MODES:=["At your side","Gestures & text","Headset","Off"]
const NOTES:=["On","Next landing","Off"]
const ORDERS:=["follow","wait","nest"]
const DEFAULTS:={"nickname":"","met":false,"intro":false,"order":"follow","character":0,"presence":0,
 "pier":-1,"suggested_pier":-1,"frequency":2,"radio_note":0,"fuel_note":0,"past_delivery":false,"past_study":false,"past_trees":false,
 "effects":true,"light":true,"pulse":true,"voice":"","spoken":"","hush":false}

static func nickname(raw:String)->String:
 var result:=""
 for i in mini(raw.length(),96):
  var code:=raw.unicode_at(i)
  if code<32 or code in [60,62,91,93,127,0x061c,0xfeff] or (code>=0x80 and code<0xa0) or (code>=0x200b and code<=0x200f) or (code>=0x2028 and code<=0x202e) or (code>=0x2060 and code<=0x206f):continue
  if code==32 and (result.is_empty() or result.ends_with(" ")):continue
  result+=raw[i]
  if result.length()==18:break
 return result.strip_edges()

static func read(raw:Variant)->Dictionary:
 if not raw is Dictionary or raw.get("v")!=1:return {}
 var book:={"v":1}
 for field in DEFAULTS:
  var value:Variant=raw.get(field,DEFAULTS[field])
  var ok:=false
  match field:
   "nickname":
    if value is String:value=nickname(value);ok=true
   "character":ok=option(value,NATURES.size())
   "presence":ok=option(value,MODES.size())
   "frequency":ok=option(value,LEVELS.size())
   "radio_note","fuel_note":ok=option(value,NOTES.size())
   "pier","suggested_pier":ok=option(value,1000000) and preload("shore_catch.gd").WATERS.has(int(value))
   "spoken":ok=value is String and (value in L.LANGS or value=="")
   "voice":ok=value is String and value.length()<=180 and not value.contains("\n")
   "order":ok=value is String and value in ORDERS
   _:ok=value is bool
  if ok and value!=DEFAULTS[field]:book[field]=int(value) if value is float else value
 for memory in ["landings","last_port","quiet_port"]:
  var number:Variant=raw.get(memory)
  if option(number,1000000):book[memory]=int(number)
 return book

static func option(value:Variant,maximum:int)->bool:
 return (value is int or value is float) and is_finite(value) and value>=0 and value<maximum and int(value)==value

static func t(source:String)->String:
 return L.t(source,"companion")

var ship
var owner:=""

func bind(home):
 ship=home;owner=ship.profile

func allowed()->bool:
 return ship and owner!="" and owner==ship.profile and owner==ship.store.owner and not ship.crew.bridge.guest and not ship.flight.remote_helm and not ship.crew.seat

func option_for(key:String):
 if not allowed():return DEFAULTS[key]
 return ship.store.companion.get(key,DEFAULTS[key])

func name_for()->String:
 var pet:String=option_for("nickname")
 return t("Little fox") if pet.is_empty() else pet

func headset()->bool:
 return allowed() and option_for("presence")==2

func visible()->bool:
 return allowed() and option_for("presence") in [0,1]

func save(changes:Dictionary)->bool:
 if not allowed() or not ship.store.writable:return false
 var previous:Dictionary=ship.store.companion
 var data:=previous.duplicate()
 data.v=1
 data.merge(changes,true)
 ship.store.companion=read(data)
 if not ship.store.companion.get("hush",false):ship.store.companion.erase("quiet_port")
 if ship.store.save(ship.rows):return true
 ship.store.companion=previous
 return false

func forget_trips()->bool:
 if not allowed():return false
 var logs:Dictionary=ship.training.trip.payday.facts
 var m:Dictionary=ship.orchard.T.journey(ship.flight.avionics.world)
 # Long-term witnesses belong to the world and journal. Suppress only
 # fond recollections of their current outcomes, never an active promise.
 return save({"pier":-1,"suggested_pier":-1,"last_port":-1,"landings":0,"past_delivery":logs.has("delivery"),
  "past_study":logs.has("study"),"past_trees":m.has("thanks")})

func remember_arrival(port:int):
 if not allowed() or not option_for("met") or option_for("presence")==3 or port<0:return
 var book:Dictionary=ship.store.companion
 book.v=1
 book.last_port=port
 book.landings=mini(999999,book.get("landings",0)+1)
 book.erase("hush");book.erase("quiet_port")
 for note in ["radio_note","fuel_note"]:
  if book.get(note)==1:book.erase(note)
