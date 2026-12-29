# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Four bits per island. A region has six addresses, exactly three bytes.
## A saved supper belongs to an island, never to a generated door position.
const Recipe=preload("recipe.gd")
const Plan=Recipe.Map
const PREFIX:="frontier/table/"
const ALPHABET:="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
enum {OPEN,INVITED,CHOSEN,SERVED,SHARED}
var records:Dictionary[int,int]={}

static func key(id:int)->String:return PREFIX+str(id)
static func t(line:String)->String:return Recipe.t(line)

func phase(id:int)->int:
 var v:int=records.get(id,0)
 return v if v<2 else CHOSEN+floori((v-2)/3.)

func flavour(id:int)->int:
 var v:int=records.get(id,0)
 return (v-2)%3 if v>=2 else -1

func stage(id:int)->int:
 var at:=phase(id)
 return 2 if at==SHARED else int(at>OPEN)

func payload()->Array:
 if records.is_empty():return []
 var first:=floori(int(records.keys().min())/6.)
 var last:=floori(int(records.keys().max())/6.)
 var bytes:=PackedByteArray()
 bytes.resize(3*(last-first+1))
 for id:int in records:
  bytes[(id>>1)-3*first]|=records[id]<<((id&1)*4)
 return [first,Marshalls.raw_to_base64(bytes)]

func restore(book,sites:Dictionary,data:Variant)->bool:
 if not data is Array:return false
 if data.is_empty():records.clear();return true
 if data.size()!=2 or not book.number(data[0]) or not data[1] is String:return false
 if data[0]<4 or data[0]>=book.LIMIT/6.:return false
 var first:=int(data[0])
 var text:String=data[1]
 if text.is_empty() or text.length()%4 or text.length()>4*(floori(book.LIMIT/6.)-first):return false
 for ch in text:
  if not ALPHABET.contains(ch):return false
 var bytes:=Marshalls.base64_to_raw(text)
 if bytes.size()!=3*floori(text.length()/4.) or Marshalls.raw_to_base64(bytes)!=text:return false
 if not (bytes[0]|bytes[1]|bytes[2]) or not (bytes[-1]|bytes[-2]|bytes[-3]):return false
 var valid:Dictionary[int,int]={}
 var atlas=book.catalogue()
 for j in bytes.size():
  if not bytes[j]:continue
  for offset in 2:
   var value: int=(bytes[j]>>(offset*4))&15
   if not value:continue
   var id:=first*6+j*2+offset
   var region:=floori(id/6.)
   if value>10 or id>=book.LIMIT or Plan.kind_at(atlas,region,id%6)!="island":return false
   if atlas.zones[region]<0 and int(sites.get(id,0))>>2!=2:return false
   valid[id]=value
 records=valid
 return true

func change(ship,id:int,action:String,choice:=-1)->String:
 var store=ship.store
 var book=store.frontier
 var v=ship.frontier
 var wrong:String=book.t("Check the current assignment")
 if self!=book.suppers or ship.profile=="" or store.owner!=ship.profile or ship.paused:return wrong
 if not book.available(ship):return book.t("Solo flight required")
 if not book.at_site(ship,id) or v.ship!=ship or not v.supper.inside():return wrong
 var exp=ship.flight.expedition
 if id<24 or id>=book.LIMIT or exp.region!=floori(id/6.) or exp.selected!=id%6:return wrong
 if not exp.plan or exp.plan.id!=exp.region or not book.serviced(exp.plan,exp.selected):return wrong
 var entry:Dictionary=exp.plan.echoes[exp.selected]
 if entry.key!=v.entry.key or entry.kind!="island" or not Recipe.HOUSE.has(entry.habitat.biome):return wrong
 var here:String=v.nearby()
 if here.is_empty() or here!=v.contact:return wrong
 var deed = preload("../pilot_deeds/deeds.gd").watch(ship,"island",id)
 var prior:int=records.get(id,0)
 var chosen:=flavour(id)
 var updated:=0
 match action:
  "meal_invite":
   if prior!=0 or here!="meet_table":return wrong
   updated=1
  "meal_pick":
   if phase(id) not in [INVITED,CHOSEN] or here!="meet_shelf":return wrong
   if choice<0 or choice>2 or chosen==choice:return wrong
   updated=2+choice
  "meal_pour":
   if phase(id)!=CHOSEN or here!="meet_stove" or choice!=chosen or not v.supper.brewed(id,choice):return wrong
   updated=5+chosen
  "meal_share":
   if phase(id)!=SERVED or here!="meet_table" or choice!=chosen or not v.confirm:return wrong
   updated=8+chosen
  _:return wrong
 var before:=[store.tracked_job,store.region_state,store.systems,store.suit,store.meadows,store.territories]
 records[id]=updated
 if phase(id)==SHARED:
  if store.tracked_job==key(id):store.tracked_job=""
 elif store.tracked_job=="":store.tracked_job=key(id)
 if deed.save():return ""
 if prior==0:records.erase(id)
 else:records[id]=prior
 store.tracked_job=before[0];store.region_state=before[1];store.systems=before[2]
 store.suit=before[3];store.meadows=before[4];store.territories=before[5]
 return book.t("Save failed. Nothing changed.")

func active_keys(keys:Dictionary)->void:
 for id:int in records:
  if phase(id)!=SHARED:keys[key(id)]=true

func card(book,id:int,archive:bool)->Dictionary:
 var at:=phase(id)
 if at==OPEN or archive!=(at==SHARED):return {}
 var island:String=book.address(id)
 var prep:=t("Choose a blend at the sideboard")
 var brew:=t("Warm the kettle")
 if at>=CHOSEN:
  var picked:=flavour(id)
  prep=t(Recipe.FLAVOURS[picked])
  brew+="  ·  "+Recipe.request(id,picked)
 var finish:=t("Raise a cup with the neighbours")
 var tip:=prep if at==INVITED else brew if at==CHOSEN else finish
 if archive:tip=t("The kitchen is open for supper")
 return {"key":key(id),"supper":id,"frontier":id,"title":t("A place at the table")+"  ·  "+island,
  "art":"galley","goal":-1,"tip":tip,
  "steps":[[t("Ring the supper bell"),true],[prep,at>=CHOSEN],[brew,at>=SERVED],[finish,archive]],
  "pay":0,"drop":"","locked":"","origin":island,"endpoint":t("Neighbourhood kitchen")}

func pages(book,out:Array,archive:bool,compact:bool)->void:
 for id:int in records:
  if archive!=(phase(id)==SHARED):continue
  out.append({"key":key(id),"field_card":id} if compact else card(book,id,archive))

