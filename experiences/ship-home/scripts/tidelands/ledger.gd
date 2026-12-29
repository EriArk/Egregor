# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One melody and one irreversible answer per island and local campaign.
## Geography is saved by Atlas ID. Never retain a generated bay, prop index
## or local GPU state in the captain's log.
const Plan=preload("../atlas_region_plan.gd")
const Lang=preload("../game_language.gd")
const PREFIX:="frontier/tide/"
const FIND:={"fen":"weave","reed":"weave","orchard":"weave","autumn":"copper","ember":"copper","steppe":"quartz","prism":"quartz"}
enum {UNSEEN,HEARD,GATHERED,NURSERY}
var records:Dictionary[int,int]={}

static func t(line:String)->String:return Lang.t(line,"frontier-tide")
static func key(id:int)->String:return PREFIX+str(id)
func phase(id:int)->int:return records.get(id,UNSEEN)

# At most two bits per address. The first and last zero runs are implicit.
# Use the canonical lower-case encoding so a malformed representation cannot
# be mistaken for an unexplored coast, even after reading an older chart.
func payload()->Array:
 if records.is_empty():return []
 var first:int=records.keys().min()>>2
 var last:int=records.keys().max()>>2
 var raw:=PackedByteArray()
 raw.resize(last-first+1);raw.fill(0)
 for id:int in records:raw[(id>>2)-first]|=records[id]<<((id&3)*2)
 return [first,raw.hex_encode()]

func restore(book,data:Variant)->bool:
 if not data is Array:return false
 if data.is_empty():records.clear();return true
 if data.size()!=2 or not book.number(data[0]) or not data[1] is String:return false
 if data[0]<6 or data[0]>((book.LIMIT-1)>>2):return false
 var first:=int(data[0])
 var encoded:String=data[1]
 if encoded.is_empty() or encoded.length()%2 or encoded.length()>2*(((book.LIMIT+3)>>2)-first):return false
 if not encoded.is_valid_hex_number() or encoded[0] in ["+","-"]:return false
 var raw:=encoded.hex_decode()
 if raw.is_empty() or raw[0]==0 or raw[-1]==0 or raw.hex_encode()!=encoded:return false
 var atlas=book.catalogue()
 var valid:Dictionary[int,int]={}
 for j in raw.size():
  if not raw[j]:continue
  for offset in 4:
   var value: int=(raw[j]>>(2*offset))&3
   if value==UNSEEN:continue
   var id: int=(first+j)*4+offset
   if id>=book.LIMIT or Plan.kind_at(atlas,floori(id/6.),id%6)!="island":return false
   valid[id]=value
 records=valid
 return true

func change(ship,id:int,action:String)->String:
 var store=ship.store
 var book=store.frontier
 var v=ship.frontier
 var wrong:String=book.t("Check the current assignment")
 if self!=book.tides or ship.profile=="" or store.owner!=ship.profile or ship.paused:return wrong
 if not book.available(ship):return book.t("Solo flight required")
 if not book.at_site(ship,id) or v.ship!=ship or not v.tidal.at_contact(v):return wrong
 var trip=ship.flight.expedition
 if id<24 or id>=book.LIMIT or trip.region!=floori(id/6.) or trip.selected!=id%6:return wrong
 if not trip.plan or trip.plan.id!=trip.region or trip.selected>=trip.plan.echoes.size():return wrong
 var entry:Dictionary=trip.plan.echoes[trip.selected]
 if entry.kind!="island" or entry.key!=v.entry.key or not FIND.has(entry.habitat.biome):return wrong
 var deed = preload("../pilot_deeds/deeds.gd").watch(ship,"island",id)
 var prior:=phase(id)
 var updated:=HEARD
 if action=="hear":
  if prior!=UNSEEN:return wrong
 elif action in ["gather","release"]:
  if prior!=HEARD or not v.tidal.answered(v):return wrong
  updated=GATHERED if action=="gather" else NURSERY
 else:return wrong
 var material:String=FIND[entry.habitat.biome]
 var stock:Dictionary=store.drift.stock
 var count:int=stock.get(material,0)
 if updated==GATHERED:
  if not ship.flight.avionics.world.devices.online():return book.Freight.t("Install the compression module on the lower deck first.")
  if count<0 or count>=2147483647:return book.t("Hold full")
 var before:=[store.tracked_job,store.region_state,store.systems,store.suit,store.meadows,store.territories]
 records[id]=updated
 if updated==GATHERED:stock[material]=count+1
 if updated==HEARD:
  if store.tracked_job=="":store.tracked_job=key(id)
 elif store.tracked_job==key(id):store.tracked_job=""
 if deed.save():return ""
 if prior==UNSEEN:records.erase(id)
 else:records[id]=prior
 if updated==GATHERED:
  if count:stock[material]=count
  else:stock.erase(material)
 store.tracked_job=before[0];store.region_state=before[1];store.systems=before[2]
 store.suit=before[3];store.meadows=before[4];store.territories=before[5]
 return book.t("Save failed. Nothing changed.")

func active_keys(keys:Dictionary)->void:
 for id:int in records:
  if records[id]==HEARD:keys[key(id)]=true

func card(book,id:int,archive:bool)->Dictionary:
 var phase_at:=phase(id)
 if phase_at==UNSEEN or (phase_at>HEARD)!=archive:return {}
 var island:String=book.address(id)
 var answer:=t("Echo the three calls")
 var outcome:=t("Keep the cast shell or shelter the young")
 if phase_at==NURSERY:outcome=t("The young have a nursery")
 elif phase_at==GATHERED:outcome=t("A shed shell became a supply")
 return {"key":key(id),"tidal":id,"frontier":id,"title":t("The tide answers")+"  ·  "+island,
  "art":"receiver","goal":-1,"tip":outcome if archive else t("Find a tide pool and echo its call"),
  "steps":[[t("Listen by the water"),true],[answer,archive],[outcome,archive]],
  "pay":0,"drop":"","locked":"","origin":island,"endpoint":t("Tide pool")}

func pages(book,out:Array,archive:bool,compact:bool)->void:
 for id:int in records:
  if (records[id]>HEARD)!=archive:continue
  out.append({"key":key(id),"field_card":id} if compact else card(book,id,archive))
