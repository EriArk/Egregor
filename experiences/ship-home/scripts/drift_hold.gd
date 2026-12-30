# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Personal ship stores. Timers run on the saved regional simulation clock.
## Account samples still use their genuine harvest date and the standard outbox.
const YardParts=preload("res://scripts/yard_catalog.gd")
const SCRAP:="hull_scrap"
const GOODS:={SCRAP:["Hull scrap",0,"Foundry","The shipyard can recast two salvaged hull plates as drive spares or buy them to make components."],
 "copper":[YardParts.NAMES.copper,480,"View fittings","Conductors for the cruise drive, boost and cooling loop."],
 "quartz":[YardParts.NAMES.quartz,600,"View fittings","Clear crystals for field optics and the shield regulator."],
 "titanium":[YardParts.NAMES.titanium,660,"View fittings","Lightweight metal for drive and shield fittings."],
 "coolant":[YardParts.NAMES.coolant,720,"View fittings","Sealed coolant for the loop radiator."],
 "relay":[YardParts.NAMES.relay,780,"View fittings","Control electronics for optics, shields and boost."],
 "weave":[YardParts.NAMES.weave,720,"View fittings","Reinforced insulation for a drive inductor."],
 "ice":["Volatile ice",300,"Open splitter","Split a block for 8 units of fuel or save it for the loop radiator."],
 "spares":["Drive spares",720,"Repair Kite +25%","In the cradle, one spare repairs up to 25% of Kite’s hull."],
 "bauxite":["Bauxite",420,"Send sample","Move one ore sample to your inventory for refining."],
 "magnetite":["Magnetite",540,"Send sample","Move one ore sample to your inventory for refining."]}
var stock:={}
var deadlines:={}

func reset() -> void:
 stock={};deadlines={}

func restore(v:Variant) -> bool:
 reset()
 if not v is Dictionary:return false
 var counts:Variant=v.get("stock",{});var due:Variant=v.get("due",{})
 if not counts is Dictionary or not due is Dictionary or due.size()>4096:return false
 for table in [counts,due]:
  for key in table:
   var n:Variant=table[key]
   if not key is String or key.length()>128 or not (n is int or n is float) or not is_finite(n) or int(n)!=n or n<0 or n>2147483647:return false
   table[key]=int(n)
 for sku in counts:
  if not GOODS.has(sku):return false
 stock=counts;deadlines=due
 return true

func snapshot(now:int) -> Dictionary:
 for key in deadlines.keys():
  if deadlines[key]<=now:deadlines.erase(key)
 return {"stock":stock,"due":deadlines}

func wait_for(site:Dictionary,now:int) -> int:
 return maxi(0,deadlines.get(site.key,0)-now)

# The preview and collection take the same path, including the first daily
# sample, industrial yields and the casing on a generated wreck cache.
func daily_sample(ship,site:Dictionary) -> bool:
 return site.get("ambient",false) and site.sku in ["bauxite","magnetite"] and ship.store.ore.get(site.sku,{}).get("last",-1)!=ship.garden.today()

func amount(ship,site:Dictionary) -> int:
 if not site.get("ambient",false) and site.sku in ship.store.Fleet.MINERALS:
  if not ship.flight.avionics.world.devices.online("sorter"):return 1
  return ship.store.Fleet.MODELS[ship.store.model].yield_ore
 return 1

func casing(site:Dictionary) -> bool:
 return site.get("plating",false) and not site.get("ambient",false)

func destination(ship,site:Dictionary) -> String:
 if daily_sample(ship,site):return "Inventory   ·   Daily sample"
 if not ship.flight.avionics.world.devices.online():return ship.flight.avionics.world.devices.HINT
 var result:="Cargo   ·   ×%d"%amount(ship,site)
 if casing(site):return result+"   +   Hull scrap"
 return result+"   ·   "+str(GOODS[site.sku][2])

func collect(ship,site:Dictionary) -> String:
 if not ship.flight.avionics.world.devices.online() and not daily_sample(ship,site):return ship.flight.avionics.world.devices.HINT
 var now:int=ship.flight.avionics.world.now
 if wait_for(site,now)>0:return "Already collected"
 var sku:String=site.sku
 var before:int=stock.get(sku,0)
 # Only generated wreck caches carry plating. One pickup, one cooldown,
 # one save for both the original item and its recoverable casing.
 var plate:=casing(site)
 var scraps:int=stock.get(SCRAP,0)
 if plate and scraps>=2147483647:return "Hold full"
 var daily:=daily_sample(ship,site)
 var deed = preload("pilot_deeds/deeds.gd").watch(ship,"drift",site.key)
 deadlines[site.key]=now+GOODS[sku][1]
 var error:=""
 if daily:
  error=ship.keep_sample(sku,ship.garden.today())
 else:
  var count:=amount(ship,site)
  if before>2147483647-count:deadlines.erase(site.key);return "Hold full"
  stock[sku]=before+count
  if plate:stock[SCRAP]=scraps+1
  if not deed.save():error="Could not save cargo"
 if error!="":
  deadlines.erase(site.key)
  if plate:
   if scraps>0:stock[SCRAP]=scraps
   else:stock.erase(SCRAP)
  if before>0:stock[sku]=before
  else:stock.erase(sku)
 elif not daily:
  ship.finds.cargo(sku,stock[sku]-before)
  if plate:ship.finds.cargo(SCRAP,1)
 return error

func blocker(ship,sku:String) -> String:
 if not ship.flight.avionics.world.devices.online():return ship.flight.avionics.world.devices.HINT
 var a=ship.flight.avionics
 if stock.get(sku,0)<1:return "Out of stock"
 if sku==SCRAP:return "Recycle at a shipyard"
 if sku in YardParts.VEINS or sku in YardParts.SALVAGE:return "Fit at a shipyard"
 match sku:
  "ice":
   if a.fuel>=a.TANK:return "Tank full"
  "spares":
   if a.plant.deployed:return "Recall Kite first"
   if a.plant.fighter>=100.:return "Kite at full integrity"
  _:
   if ship.store.ore.get(sku,{}).get("last",-1)==ship.garden.today():return "Daily sample sent"
 return ""

func use(ship,sku:String) -> String:
 if sku=="ice":return "Use the fuel splitter"
 if sku=="spares" and (ship.computer.access.device!="fighter-bay" or not ship.computer.access.valid(ship) or ship.flight.remote_helm):
  return "Visit the fighter cradle"
 var why:=blocker(ship,sku)
 if why!="":return why
 var a=ship.flight.avionics
 var saved:Dictionary=ship.store.systems.duplicate(true)
 var fuel:float=a.fuel;var fighter:float=a.plant.fighter
 var deed = preload("pilot_deeds/deeds.gd").watch(ship,"cradle")
 stock[sku]-=1
 var error:=""
 if sku in ["bauxite","magnetite"]:
  error=ship.keep_sample(sku,ship.garden.today())
 else:
  a.plant.fighter=minf(100.,fighter+25.)
  ship.store.systems=a.snapshot()
  if not deed.save():error="Could not save cargo"
 if error!="":
  stock[sku]+=1;a.fuel=fuel;a.plant.fighter=fighter;ship.store.systems=saved
 return error
