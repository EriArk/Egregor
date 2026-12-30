# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The board belongs either to the pilot or to one ship, never to its own hold.
const CARGO:="cargo"
const MATRIX:="compression_matrix"
const HINT:="Cargo offline · Install the compression module on the lower deck."
# Stable station keys. A hull owns its fitted hardware, the pilot owns loose boards.
const FACTORY:={
 CARGO:MATRIX,"workbench":"fabrication_board","refinery":"refinery_board",
 "wardrobe":"dye_board","radio-scanner":"receiver_board","computer":"computer_board",
 "port-drive":"port_controller","starboard-drive":"starboard_controller",
 "switchboard":"reactor_board","fuel-loop":"fuel_board","shield-core":"shield_board",
 "shift-core":"shift_board","buggy-bay":"buggy_controller","fighter-bay":"fighter_controller",
 "sorter":"sorter_board"}
const NAMES:={
 CARGO:"Compression","workbench":"Fabrication","refinery":"Refinery",
 "wardrobe":"Dye","radio-scanner":"Signal","computer":"Computer",
 "port-drive":"Port drive","starboard-drive":"Starboard drive",
 "switchboard":"Reactor","fuel-loop":"Fuel","shield-core":"Shield",
 "shift-core":"Shift","buggy-bay":"Buggy","fighter-bay":"Fighter","sorter":"Ore sorting"}
const POWER:=[
 "port-drive","starboard-drive","switchboard","fuel-loop","shield-core","shift-core"]
const INSTALL:={
 CARGO:"In the lower hold, this board switches on spatial compression.",
 "workbench":"Fit it in the fabricator upstairs to print from blueprints.",
 "refinery":"The refinery upstairs needs this board to process raw samples.",
 "wardrobe":"Fit below the wardrobe cartridges to dye clothes. You can still change without it.",
 "radio-scanner":"The receiver goes on the right of the bridge desk. Fit it to pick up signals.",
 "computer":"Fit on the left of the bridge desk to bring the ship computer online.",
 "buggy-bay":"Fit this in the buggy bay below deck before you drive out.",
 "fighter-bay":"Fit this in the fighter bay below deck to launch the fighter.",
 "sorter":"Get more ore per haul. Fit this in Bison’s sorter on the upper deck."}
var fitted:=FACTORY.duplicate()

static func equipment(saved:Dictionary) -> Dictionary:
 # A missing key is a pre-sockets save. An explicit empty string stays empty.
 var result:=FACTORY.duplicate()
 result.merge(saved,true)
 return result

static func hint(id:String) -> String:
 if id==CARGO:return HINT
 return NAMES[id]+" module offline · Fit at "+("the wardrobe" if id=="wardrobe" else "the bridge desk" if id in ["computer","radio-scanner"] else "the fabricator" if id=="workbench" else "the "+id.replace("-"," "))+"."

static func valid_bag(bag:Variant)->bool:
 if not bag is Dictionary:return false
 for sku in bag:
  var n:Variant=bag[sku]
  if not sku is String or not FACTORY.values().has(sku) or typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or n!=int(n) or n<1 or n>999:return false
 return true

static func valid(slots:Variant) -> bool:
 if not slots is Dictionary or not slots.has(CARGO):return false
 for id in slots:
  if not FACTORY.has(id) or slots[id] not in ["",FACTORY[id]]:return false
 return true

func online(id:String=CARGO) -> bool:
 return FACTORY.has(id) and fitted.get(id)==FACTORY[id]

# The lamp, interaction prompt and engineering panel read the same faults.
# Never derive installed hardware or integrity from charge or tank level.
const BREAKERS:={"port-drive":0,"starboard-drive":0,"shield-core":1,"shift-core":4}

func missing_power()->Array:
 var ids:=[]
 for id in POWER:
  if not online(id):ids.append(id)
 return ids

func launch_blocker() -> String:
 var missing:=missing_power()
 if missing.size()==1:return hint(missing[0])
 return "Fit below deck · "+", ".join(missing.map(func(id):return NAMES[id])) if missing.size()>1 else ""

func fault(a,id:String) -> String:
 if not online(id):return "NO MOD"
 if id!="fuel-loop" and not online("switchboard"):return "NO BUS"
 if BREAKERS.has(id) and not a.enabled[BREAKERS[id]]:return "OFF"
 return ""

func instruction(a,id:String) -> String:
 match fault(a,id):
  "NO MOD":return hint(id)
  "NO BUS":return "Fit the reactor module at Power distribution"
  "OFF":return "Switch on "+a.MODULES[BREAKERS[id]]+(" in Engineering" if a.f.mode==a.f.Mode.BERTH else " after docking")
 if a.plant.health.get(id,100.)<a.plant.FIELD_LIMIT:return "Repair here to 75%"
 if a.plant.health.get(id,100.)<100.:return "Full repair at a station or by spacewalk"
 return ""

func circuit_fault(a,index:int) -> String:
 if not online("switchboard"):return hint("switchboard")
 for id in BREAKERS:
  if BREAKERS[id]==index and not online(id):return hint(id)
 return ""

func blocked(ship,id:String=CARGO) -> String:
 if not FACTORY.has(id):return "Unknown device"
 if ship.flight.avionics.world.devices!=self:return "Profile changed"
 if ship.crew.bridge.guest:return "Captain only"
 if ship.profile.is_empty() or ship.store.owner!=ship.profile:return "Profile changed"
 if not ship.store.writable:return "Save unavailable"
 if id=="sorter" and ship.store.model!=ship.store.Fleet.INDUSTRIAL:return "Bison only"
 if not online(id):
  if ship.store.personal_modules.get(FACTORY[id],0)<1:
   if id==CARGO:return "Compression module needed  ·  Check Gear or your other ship"
   return NAMES[id]+" module required"
  return ""
 var flight=ship.flight
 if id in POWER and flight.mode!=flight.Mode.BERTH:return "Dock before removing flight modules"
 if id=="fuel-loop" and ship.computer.wallet.pending():return "Payment pending"
 if id=="fighter-bay" and flight.avionics.plant.deployed:return "Recover the fighter first"
 if id=="buggy-bay" and (ship.rover.touring() or not ship.rover.berthed()):return "Recover the buggy first"
 if id=="radio-scanner" and flight.avionics.world.calls.download!=null:return "Finish the download first"
 if id in ["workbench","refinery"] and ship.studio.machines.running_jobs[int(id=="refinery")]>0:return "Wait for the job to finish"
 if id in ["workbench","refinery","wardrobe"] and ship.avatar_client.busy:return "Wait for the workshop"
 if id!=CARGO:return ""
 var pc=ship.computer
 var feed=pc.captain_freight
 if feed.writing or ship.instruments.radio.pending!="":return "Wait for dispatch"
 var w=ship.flight.avionics.world
 if w.expedition.get("carrier")=="private" and w.Trip.aboard(w.expedition):return "Unload the field case first"
 if w.get("trade_office") and w.trade_office.aboard():return w.trade_office.hint()
 if w.cargo_contract()!="" or (w.get("company") and w.company.aboard()) or (w.get("workshop") and w.workshop.aboard()):return "Finish or release the freight order first"
 if pc.use_shared_freight():
  if feed.profile!=ship.profile or not feed.ready_manifest:return "Waiting for the freight manifest"
  if not feed.active.is_empty() or feed.service_cargo() or (feed.service.get("status")=="active" and feed.service.get("kind") in ["transship","tanker"]):
   return "Finish or release the freight order first"
 return ""

# Move an actual unit between the pilot’s inventory and a matching socket.
# Roll back the in-memory equipment and the sampled flight state together.
func exchange(ship,id:String,sku:String) -> String:
 if not FACTORY.has(id) or sku not in ["",FACTORY[id]]:return "Incompatible module"
 var old:String=fitted[id]
 if old==sku:return "Already fitted" if sku!="" else "Slot empty"
 var why:=blocked(ship,id)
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
 var systems=ship.flight.avionics
 var shield:float=systems.shield
 if id=="shield-core" and sku=="":systems.shield=0.
 fitted[id]=sku
 if not ship.store.save(ship.rows):
  systems.shield=shield
  fitted[id]=old
  stock.clear();stock.merge(before)
  ship.store.systems=previous
  return "Save failed · Module unchanged"
 return ""
