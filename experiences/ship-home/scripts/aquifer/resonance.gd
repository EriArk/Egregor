# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Each source is a pair of contacts on one sounding-v1 island. A partial
## pair never becomes either a claim on that island or a settlement survey.
const Plan=preload("../atlas_region_plan.gd")
const Lang=preload("../game_language.gd")
const PREFIX:="frontier/spring/"
const VEIN:=1
const WATER:=2
const BOTH:=VEIN|WATER
var records:Dictionary[int,int]={}

static func t(source:String)->String:return Lang.t(source,"frontier-spring")
static func key(id:int)->String:return PREFIX+str(id)
static func bit(which:String)->int:
 return VEIN if which=="vein" else (WATER if which=="spring" else 0)
func value(id:int)->int:return records.get(id,0)
func next(id:int)->String:
 match value(id):
  VEIN:return "spring"
  WATER:return "vein"
  BOTH:return "exit"
 return ""

# Two bits plus an Atlas ID fit a 16-bit word in sounding-v1.
# A single string preserves first-visit order without one JSON line per
# site. A sparse diary costs four ASCII bytes per touched island.
func payload()->String:
 var data:=PackedByteArray()
 data.resize(records.size()*2)
 var offset:=0
 for id:int in records:
  data.encode_u16(offset,(id<<2)|records[id])
  offset+=2
 return data.hex_encode()

func restore(book,data:Variant)->bool:
 if not data is String or data.length()%4 or data.length()>book.LIMIT*4:return false
 var fresh:Dictionary[int,int]={}
 if not data.is_empty():
  if not data.is_valid_hex_number() or data.begins_with("-") or data.begins_with("+"):return false
  var raw:PackedByteArray=data.hex_decode()
  if raw.size()*2!=data.length() or raw.hex_encode()!=data:return false
  var atlas=book.catalogue()
  for i in range(0,raw.size(),2):
   var n:=raw.decode_u16(i)
   var id:=n>>2
   var mask:=n&BOTH
   if id<24 or id>=book.LIMIT or mask==0 or fresh.has(id):return false
   if Plan.kind_at(atlas,floori(id/6.),id%6)!="island":return false
   fresh[id]=mask
 records=fresh
 return true

# Returns an empty string on one newly committed contact. The local
# response belongs to the caller, strictly after the home save succeeds.
func strike(ship,id:int,which:String)->String:
 var store=ship.store
 var book=store.frontier
 var v=ship.frontier
 var wrong:String=book.t("Check the current assignment")
 var pulse:=bit(which)
 var deed = preload("../pilot_deeds/deeds.gd").watch(ship,"island",id)
 var old:=value(id)
 if not pulse or old&pulse or book.springs!=self:return wrong
 if not book.available(ship):return book.t("Solo flight required")
 if ship.profile=="" or ship.profile!=store.owner or ship.paused:return wrong
 if not book.at_site(ship,id) or v.ship!=ship or not v.under.at_contact(v,which):return wrong
 var trip=ship.flight.expedition
 if id<24 or id>=book.LIMIT or trip.region!=floori(id/6.) or trip.selected!=id%6:return wrong
 if not trip.plan or trip.selected>=trip.plan.echoes.size():return wrong
 var entry:Dictionary=trip.plan.echoes[trip.selected]
 if entry.kind!="island" or entry.key!=v.entry.key:return wrong
 var before:=[store.tracked_job,store.region_state,store.systems,store.suit,store.meadows,store.territories]
 records[id]=old|pulse
 if records[id]==BOTH:
  if store.tracked_job==key(id):store.tracked_job=""
 elif store.tracked_job=="":store.tracked_job=key(id)
 if deed.save():return ""
 if old:records[id]=old
 else:records.erase(id)
 store.tracked_job=before[0];store.region_state=before[1];store.systems=before[2]
 store.suit=before[3];store.meadows=before[4];store.territories=before[5]
 return book.t("Save failed. Nothing changed.")

func active_keys(keys:Dictionary)->void:
 for id:int in records:
  if records[id]!=BOTH:keys[key(id)]=true

func card(book,id:int,archive:bool)->Dictionary:
 var mask:=value(id)
 if mask==0 or (mask==BOTH)!=archive:return {}
 var place:String=book.address(id)
 var vein:=t("Sound the mineral vein")
 var water:=t("Touch the spring")
 var tip:=t("Water and stone sing together") if archive else (vein if mask==WATER else water)
 return {"key":key(id),"aquifer":true,"frontier":id,"title":t("Water and stone")+"  ·  "+place,
  "art":"receiver","goal":-1,"tip":tip,"pay":0,
  "steps":[[t("Descend into the cavern"),true],[vein,bool(mask&VEIN)],[water,bool(mask&WATER)]],
  "drop":"","locked":"","origin":place,"endpoint":t("Underground spring")}

func pages(book,out:Array,archive:bool,compact:bool)->void:
 for id:int in records:
  if (records[id]==BOTH)!=archive:continue
  out.append({"key":key(id),"field_card":id} if compact else card(book,id,archive))

