# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A village owns its lighter. Its crates never occupy the captain's hold.
## Each commission belongs to one resident of one island in one pilot log.
const Guest=preload("../transfers/manifest.gd")
const Words=preload("../game_language.gd")
const PREFIX:="frontier/mooring/"
enum {QUIET,EXPECTED,LANDED,OPEN}
const LOADS:=["Seed trays","Pump parts","Sounding buoys","Bread oven","Post sacks","Mirror mount"]
const IMPORTS:=["weave","spares","relay","ice","coolant","quartz","titanium","copper"]
var records:Dictionary[int,int]={}

static func t(line:String)->String:return Words.t(line,"frontier-mooring")
static func key(id:int)->String:return PREFIX+str(id)
static func consignment(book,id:int)->String:return t(LOADS[Guest.role(book,id)])

func phase(id:int)->int:return records.get(id,QUIET)

# The quay buys the island's actual export. It shares the existing timer
# and one-for-one stock transaction with the workshop and village counter.
static func exchange(book,entry:Dictionary,id:int)->Array:
 var local:Array=book.goods_for(entry)
 var shop:=Guest.exchange(book,entry,id)
 for i in IMPORTS.size():
  var product:String=IMPORTS[(Guest.role(book,id)+i)%IMPORTS.size()]
  if product not in local and product!=shop[1]:return [local[1],product]
 return []

# Two bits per absolute address, trimmed to the occupied byte range.
# The whole atlas needs at most 3,093 bytes before the text encoding.
func payload()->Array:
 if records.is_empty():return []
 var start:int=records.keys().min()>>2
 var end:int=records.keys().max()>>2
 var bits:=PackedByteArray()
 bits.resize(end-start+1);bits.fill(0)
 for id:int in records:
  bits[(id>>2)-start]|=records[id]<<((id&3)*2)
 return [start,bits.hex_encode()]

func restore(book,guests,data:Variant)->bool:
 if not data is Array:return false
 if data.is_empty():records.clear();return true
 if data.size()!=2 or not book.number(data[0]) or data[0]<6 or data[0]>((book.LIMIT-1)>>2):return false
 var start:=int(data[0])
 var text=data[1]
 if not text is String or text.is_empty() or text.length()%2 or text.length()>2*((book.LIMIT+3)>>2)-2*start:return false
 if not text.is_valid_hex_number() or text.begins_with("+") or text.begins_with("-"):return false
 var bits:PackedByteArray=text.hex_decode()
 if bits.is_empty() or not bits[0] or not bits[-1] or bits.hex_encode()!=text:return false
 var checked:Dictionary[int,int]={}
 for n in bits.size():
  if not bits[n]:continue
  for lane in 4:
   var value: int=(bits[n]>>(lane*2))&3
   if value==QUIET:continue
   var id: int=(start+n)*4+lane
   if id>=book.LIMIT or not guests.records.has(id):return false
   checked[id]=value
 records=checked
 return true

# At the village office we agree to meet, or finish the handover. Only the
# last settled crane pose can record an unload. Interruption before that
# point leaves a single crate on the boat when the player returns.
func present(ship,id:int)->bool:
 var store=ship.store
 var book=store.frontier
 if self!=book.moorings or ship.profile=="" or ship.profile!=store.owner or ship.paused or not book.available(ship):return false
 if not book.passengers.records.has(id) or not book.at_site(ship,id):return false
 var v=ship.frontier
 var trip=ship.flight.expedition
 if v.ship!=ship or not trip.plan or trip.plan.id!=trip.region or trip.selected<0 or trip.selected>=trip.plan.echoes.size():return false
 return book.site(trip.region,trip.selected)==id and trip.plan.echoes[trip.selected].key==v.entry.key

func change(ship,id:int,action:String)->String:
 var store=ship.store
 var book=store.frontier
 var wrong:String=book.t("Check the current assignment")
 if not present(ship,id):return wrong
 var v=ship.frontier
 var here:String=v.nearby()
 var old:=phase(id)
 var deed = preload("../pilot_deeds/deeds.gd").watch(ship,"lighter",id)
 var next:=QUIET
 match action:
  "quay_join":
   if old!=QUIET or here!="town":return wrong
   next=EXPECTED
  "quay_decline":
   if old!=EXPECTED or here!="town":return wrong
  "quay_unload":
   if old!=EXPECTED or here!="winch" or not v.waterfront.can_land(v,id):return wrong
   next=LANDED
  "quay_open":
   if old!=LANDED or here!="town":return wrong
   next=OPEN
  _:return wrong
 var prior:=[store.tracked_job,store.region_state,store.systems,store.suit,store.meadows,store.territories]
 if next==QUIET:records.erase(id)
 else:records[id]=next
 if next==EXPECTED and store.tracked_job=="":store.tracked_job=key(id)
 if (next==QUIET or next==OPEN) and store.tracked_job==key(id):store.tracked_job=""
 if deed.save():return ""
 if old==QUIET:records.erase(id)
 else:records[id]=old
 store.tracked_job=prior[0];store.region_state=prior[1];store.systems=prior[2]
 store.suit=prior[3];store.meadows=prior[4];store.territories=prior[5]
 return book.t("Save failed. Nothing changed.")

func active_keys(keys:Dictionary)->void:
 for id:int in records:
  if records[id]!=OPEN:keys[key(id)]=true

func direction(ship,id:int)->String:
 var book=ship.store.frontier
 if not records.has(id):return book.t("Check the current assignment")
 var v=ship.frontier
 if not v.active or not v.visiting or v.id!=id:return book.Yards.t("Open the atlas for %s")%book.address(id)
 if v.waterfront.on_deck():
  match phase(id):
   EXPECTED:return t("Meet %s at the winch")%Guest.person(id)
   LANDED:return t("Take the boat back to the village")
   OPEN:return t("Trade at the floating market")
 if phase(id)==LANDED:return t("Deliver the crate to %s")%Guest.person(id)
 return t("Meet %s at the village office")%Guest.person(id)

func card(book,id:int,history:bool)->Dictionary:
 var state:=phase(id)
 if state==QUIET or (state==OPEN)!=history:return {}
 var name:=Guest.person(id)
 var island:String=book.address(id)
 var one:=t("Meet %s at the village office")%name
 var two:=t("Unload the boat together")
 var three:=t("Deliver the crate to %s")%name
 var hint:=t("Trade at the floating market") if history else (three if state==LANDED else t("Take the boat with %s")%name)
 return {"key":key(id),"mooring":id,"frontier":id,"title":consignment(book,id)+"  ·  "+name,
  "art":"boarding","goal":-1,"tip":hint,"pay":0,"drop":"","locked":"","origin":island,"endpoint":island,
  "steps":[[one,true],[two,state>=LANDED],[three,history]]}

func pages(book,out:Array,history:bool,compact:bool)->void:
 if records.is_empty():return
 # The welcoming order survives saving even when sparse bytes are sorted.
 for id:int in book.passengers.records:
  if not records.has(id) or (phase(id)==OPEN)!=history:continue
  out.append({"key":key(id),"field_card":id} if compact else card(book,id,history))
