# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Pocket/hold boundary. Local consumables change containers. Account supplies
## have one authoritative quantity, only their placement is part of this save.
const STOCK=["ore","botanical","material","pigment","ingredient"]
const Life=preload("district_life.gd")
var held:={}

func restore(data:Variant):
 held.clear()
 if not data is Dictionary:return
 for key in data:
  if not key is String or key.length()>112 or key.count("/")!=1:continue
  var kind:String=key.get_slice("/",0)
  var sku:String=key.get_slice("/",1)
  if not allowed(kind,sku) or typeof(data[key]) not in [TYPE_INT,TYPE_FLOAT]:continue
  var n:=int(data[key])
  if n>0 and n<=limit(kind):held[key]=n

static func limit(kind:String)->int:
 return Life.CAP if kind=="meal" else 999999

static func allowed(kind:String,sku:String)->bool:
 if sku.is_empty() or sku.contains("/") or sku.length()>95:return false
 if kind=="meal":return Life.MENU.any(func(d):return d[0]==sku)
 if kind=="bloom":return sku in ["0","1","2"]
 return kind in STOCK

func count(kind:String,sku:String)->int:
 return held.get(kind+"/"+sku,0)

func reconcile(ship):
 if ship.sample_player()=="" or not ship.avatar_client.inventory.has("stock"):return
 var totals:={}
 for row in ship.avatar_client.inventory.stock:
  if row.kind in STOCK:totals[row.kind+"/"+row.sku]=int(row.units)
 for key in held.keys():
  if key.get_slice("/",0) in STOCK:
   var amount:=mini(held[key],totals.get(key,0))
   if amount>0:held[key]=amount
   else:held.erase(key)

# Both the shelf and the computer read this same list. Only physical contents
# belong here. A personal item is not cargo until the captain stows it.
func stacks(ship)->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 var store=ship.store
 for sku in store.drift.GOODS:
  var n:int=store.drift.stock.get(sku,0)
  if n>0:result.append({"kind":"salvage","sku":sku,"units":n})
 for group:Dictionary in [store.botany,store.ore]:
  for sku in group:
   var n:int=group[sku].days.size()
   if n>0:result.append({"kind":"sample","sku":sku,"units":n})
 for i in 3:
  var n:=count("bloom",str(i))
  if n>0:result.append({"kind":"bloom","sku":str(i),"units":n})
 for dish in Life.MENU:
  var n:=count("meal",dish[0])
  if n>0:result.append({"kind":"meal","sku":dish[0],"units":n,"label":dish[1]})
 var pending:int=store.hunts.get(ship.hare.SKU,{}).get("days",[]).size()
 if pending>0:result.append({"kind":"hunt","sku":ship.hare.SKU,"units":pending})
 if ship.sample_player()!="":
  for row in ship.avatar_client.inventory.get("stock",[]):
   var n:int=int(row.units) if row.kind=="upgrade" else mini(int(row.units),count(row.kind,row.sku))
   if n>0:result.append({"kind":row.kind,"sku":row.sku,"units":n})
 return result

func carried(ship,kind:String,sku:String)->int:
 if kind=="meal":return ship.galley.life.meals.get(sku,0)
 if kind=="bloom":return ship.store.bloom_pack[int(sku)]
 if ship.sample_player()!="":
  for row in ship.avatar_client.inventory.get("stock",[]):
   if row.kind==kind and row.sku==sku:return maxi(0,int(row.units)-count(kind,sku))
 return 0

func move(ship,kind:String,sku:String,step:int)->String:
 # +1 stow, -1 retrieve, 0 discard one locally owned unit.
 if not allowed(kind,sku) or step not in [-1,0,1] or ship.profile=="" or ship.profile!=ship.store.owner:return "Item unavailable"
 if not ship.store.writable:return "Could not save"
 if step and (ship.outside or ship.crew.bridge.guest or ship.walker.seated or ship.eva.active):return "Return to your ship"
 if step and not ship.flight.avionics.world.devices.online():return ship.flight.avionics.world.devices.HINT
 if kind in STOCK:
  if step==0 or ship.sample_player()=="" or ship.avatar_client.busy:return "Check inventory first"
  reconcile(ship)
 var before:=count(kind,sku)
 var bag:=carried(ship,kind,sku)
 if (step==-1 and not before) or (step!=-1 and not bag):return "Item unavailable"
 if step>0 and before>=limit(kind):return "Locker full"
 if step<0 and bag>=limit(kind):return "No space in inventory"
 var key:=kind+"/"+sku
 var meals:Dictionary=ship.galley.life.meals
 var existed:=meals.has(sku)
 var after:=bag+(1 if step<0 else -1)
 if kind=="meal":meals[sku]=after
 if kind=="bloom":ship.store.bloom_pack[int(sku)]=after
 if before+step:held[key]=before+step
 else:held.erase(key)
 if ship.store.save(ship.rows):return ""
 if before:held[key]=before
 else:held.erase(key)
 if kind=="bloom":ship.store.bloom_pack[int(sku)]=bag
 if kind=="meal":
  if existed:meals[sku]=bag
  else:meals.erase(sku)
 ship.store.region_state=ship.flight.avionics.world.snapshot()
 return "Could not save"
