# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The board belongs either to the pilot or to one ship, never to its own hold.
const CARGO:="cargo"
const MATRIX:="compression_matrix"
const HINT:="Cargo offline · Install the compression module on the lower deck."
const COMPATIBLE:={CARGO:[MATRIX]}
const FACTORY:={CARGO:MATRIX}
const STARTER:={CARGO:""}
var fitted:=FACTORY.duplicate()

static func valid_bag(bag:Variant)->bool:
 if not bag is Dictionary:return false
 for sku in bag:
  var n:Variant=bag[sku]
  if sku!=MATRIX or typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or n!=int(n) or n<1 or n>999:return false
 return true

static func valid(slots:Variant) -> bool:
 if not slots is Dictionary or slots.size()!=COMPATIBLE.size():return false
 for id in COMPATIBLE:
  var sku:Variant=slots.get(id)
  if not sku is String or (sku!="" and sku not in COMPATIBLE[id]):return false
 return true

func online(id:String=CARGO) -> bool:
 return COMPATIBLE.has(id) and fitted.get(id) in COMPATIBLE[id]

func blocked(ship) -> String:
 if ship.crew.bridge.guest:return "Captain only"
 if ship.profile.is_empty() or ship.store.owner!=ship.profile:return "Profile changed"
 if not ship.store.writable:return "Save unavailable"
 if not online():
  if ship.store.personal_modules.get(MATRIX,0)<1:return "Compression module required"
  return ""
 var pc=ship.computer
 var feed=pc.captain_freight
 if feed.writing or ship.instruments.radio.pending!="":return "Wait for dispatch"
 var w=ship.flight.avionics.world
 if w.expedition.get("carrier")=="private" and w.Trip.aboard(w.expedition):return "Unload the field case first"
 if w.cargo_contract()!="":return "Finish or release the freight order first"
 if pc.use_shared_freight():
  if feed.profile!=ship.profile or not feed.ready_manifest:return "Waiting for the freight manifest"
  if not feed.active.is_empty() or feed.service_cargo() or (feed.service.get("status")=="active" and feed.service.get("kind") in ["transship","tanker"]):
   return "Finish or release the freight order first"
 return ""

# Move an actual unit between the pilot’s inventory and a matching socket.
# Roll back the in-memory equipment and the sampled flight state together.
func exchange(ship,id:String,sku:String) -> String:
 if not COMPATIBLE.has(id) or (sku!="" and sku not in COMPATIBLE[id]):return "Incompatible module"
 var old:String=fitted[id]
 if old==sku:return "Already fitted" if sku!="" else "Slot empty"
 var why:=blocked(ship)
 if why!="":return why
 var stock:Dictionary=ship.store.personal_modules
 var before:Dictionary=stock.duplicate()
 var previous:Dictionary=ship.store.systems
 if old!="" and stock.get(old,0)>=999:return "Inventory full"
 if sku!="":
  if stock.get(sku,0)<1:return "Module required"
  stock[sku]-=1
  if stock[sku]==0:stock.erase(sku)
 if old!="":stock[old]=int(stock.get(old,0))+1
 fitted[id]=sku
 if not ship.store.save(ship.rows):
  fitted[id]=old
  stock.clear();stock.merge(before)
  ship.store.systems=previous
  return "Save failed · Module unchanged"
 return ""
