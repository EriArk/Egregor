# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local, consumable objects only. A stowage marker for a server-owned item
## is not possession. A transfer whose reply could have been lost is never
## authoritative local stock. Do not use avatar_client.inventory balances.
const Life=preload("district_life.gd")
const Fish=preload("shore_catch.gd")
const Garden=preload("botanical_garden.gd")
const L=preload("game_language.gd")
const FOODS:={"fillet":"Fresh fillet","greens":"Fresh greens","milk":"Fresh milk","game":"Wild meat"}
const MAX_TRANSFER:=8

static func t(key:String)->String:return L.t(L.t(key,"goods"),"splitter")

static func output(kind:String,sku:String)->int:
 if kind=="salvage":
  if sku=="ice":return MAX_TRANSFER
  if sku=="hull_scrap":return 2
  if sku in ["spares","coolant","relay"]:return 4
  return 3
 if kind in ["trial","meal","fish"]:return 2
 if kind=="ore":return 3
 return 1

static func row(kind:String,sku:String,title:String,hold:bool,ref:="")->Dictionary:
 return {"kind":kind,"sku":sku,"title":title,"hold":hold,"token":ref,"rate":output(kind,sku)}

static func loose_fish(home,item:Dictionary)->bool:
 if item.place!="bag" or item.has("destination"):return false
 var client=home.avatar_client
 return not client.fish_bag.any(func(f):return f.id==item.id) and not client.fish_tank.any(func(f):return f.id==item.id)

static func sample(home,sku:String,day:String)->bool:
 var store=home.store
 if store.shelf_id==sku+"/"+day:return false
 var sample_:Dictionary=store.field_cargo(sku).get(sku,{})
 if sample_.get("targets",{}).has(day):return false
 return sample_.get("days",[]).any(func(n):return str(int(n))==day)

static func stock(home,item:Dictionary)->int:
 var store=home.store
 if item.hold and not home.flight.avionics.world.devices.online():return 0
 var sku:String=item.sku
 match item.kind:
  "trial":return int(not store.splitter_trial_used)
  "fish":
   for fish in store.fish:
    if fish.id==item.token and fish.species==sku:return int(loose_fish(home,fish))
  "ore","herb":return int(sample(home,sku,item.token))
  "salvage":return store.drift.stock.get(sku,0) if item.hold else 0
  "pantry":return home.galley.life.pantry.get(sku,0)
  "bloom","meal":
   if item.hold:return store.locker.count(item.kind,sku)
   return store.locker.carried(home,item.kind,sku)
 return 0

static func inventory(home)->Array[Dictionary]:
 var store=home.store
 var supplies:Array[Dictionary]=[]
 var raw:Array[Dictionary]=[]
 for held in [false,true]:
  if held:
   if not home.flight.avionics.world.devices.online():break
   for sku in store.drift.GOODS:
    raw.append(row("salvage",sku,store.drift.GOODS[sku][0],true))
  for dish in Life.MEALS:raw.append(row("meal",dish[0],Life.meal_name(dish),held))
  for i in 3:raw.append(row("bloom",str(i),home.region_session.garden.NAMES[i],held))
 for sku in FOODS:raw.append(row("pantry",sku,FOODS[sku],false))
 for fish in store.fish:
  raw.append(row("fish",fish.species,Fish.SPECIES[fish.species][0],false,fish.id))
 if home.flight.avionics.world.devices.online():
  for group in [store.ore,store.botany]:
   for sku in group:
    var flower:int=Garden.PLANTS.find(sku)
    var title:String=Garden.NAMES[flower] if flower>=0 else str(sku).capitalize()
    for d in group[sku].days:
     raw.append(row("herb" if flower>=0 else "ore",sku,title,true,str(int(d))))
 for item in raw:
  if stock(home,item)>0:supplies.append(item)
 return supplies

static func specimen(home,item:Dictionary)->String:
 match item.kind:
  "fish":
   for fish in home.store.fish:
    if fish.id==item.token:return "%d cm  ·  %s"%[Fish.length_cm(fish),item.token.left(6).to_upper()]
  "herb","ore":return t("Sample · Day %d")%int(item.token)
  "pantry":return t("Pantry")
  "trial":return t("One per captain")
 return t("Cargo" if item.hold else "Pocket")

# Only replace keys already validated by stock(). The holder of each
# collection stays the same object, including after rolling back a write.
static func take(home,item:Dictionary,n:int):
 var store=home.store
 var left:=stock(home,item)-n
 var sku:String=item.sku
 match item.kind:
  "trial":store.splitter_trial_used=true
  "fish":
   for i in store.fish.size():
    if store.fish[i].id==item.token:
     store.fish.remove_at(i);break
  "herb","ore":
   var entry:Dictionary=store.field_cargo(sku)[sku]
   entry.days=entry.days.filter(func(day):return str(int(day))!=item.token)
   # "last" still guards against a second daily harvest.
  "pantry":home.galley.life.pantry[sku]=left
  "salvage":store.drift.stock[sku]=left
  "meal","bloom":
   if item.hold:
    var key:String=item.kind+"/"+sku
    if left==0:store.locker.held.erase(key)
    else:store.locker.held[key]=left
   elif item.kind=="bloom":store.bloom_pack[int(sku)]=left
   else:home.galley.life.meals[sku]=left

static func commit(home,quote:Dictionary)->bool:
 var store=home.store
 var a=home.flight.avionics
 var stockpiles:=[store.drift.stock,store.locker.held,store.bloom_pack,home.galley.life.meals,
  home.galley.life.pantry,store.fish,store.ore,store.botany]
 var saved:=stockpiles.duplicate(true)
 var previous:Dictionary=store.systems.duplicate(true)
 var region:Dictionary=store.region_state.duplicate(true)
 var used:bool=store.splitter_trial_used
 var memory:Dictionary=store.field_memory.duplicate()
 store.field_memory=store.discoveries()
 for line in quote.lines:take(home,line.row,line.quantity)
 a.fuel=quote.after
 store.systems=a.snapshot()
 if store.save(home.rows):return true
 for i in stockpiles.size():
  if stockpiles[i] is Dictionary:
   stockpiles[i].clear();stockpiles[i].merge(saved[i])
  else:stockpiles[i].assign(saved[i])
 a.fuel=quote.fuel;store.systems=previous;store.region_state=region
 store.field_memory=memory;store.splitter_trial_used=used
 return false
