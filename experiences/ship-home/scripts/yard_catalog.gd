# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Ship-bound salvage, distinct from transferable account goods and mission cargo.
## Field keys and contract geometry are independent of the material roll.
const VEINS:=["copper","quartz","titanium"]
const SALVAGE:=["coolant","relay","weave"]
const NAMES:={"ice":"Volatile ice","spares":"Drive spares","bauxite":"Bauxite","magnetite":"Magnetite",
 "copper":"Native copper","quartz":"Optical quartz","titanium":"Titanium ore",
 "coolant":"Coolant cell","relay":"Signal relay","weave":"Carbon weave"}
const COLORS:={"hull_scrap":Color("f3ae76"),"ice":Color("75efef"),"bauxite":Color("ffc570"),"magnetite":Color("98aee4"),"spares":Color("87edd8"),
 "copper":Color("ff9564"),"quartz":Color("deacff"),"titanium":Color("a4cdf3"),"coolant":Color("53dfbb"),
 "relay":Color("ffcf67"),"weave":Color("8da4bb")}
const Rates=preload("yard_pricing/rates.gd")
const KITS:=["economiser","capacitor","scanner","radiator","inductor","regulator"]
const FITTINGS:={
 "economiser":{"name":"Cruise economiser","icon":"fuel","label":"CRUISE","cr":Rates.KITS.economiser,
  "effect":"Cruise uses 20% less fuel.","parts":{"bauxite":3,"copper":2,"spares":1}},
 "capacitor":{"name":"Boost capacitor","icon":"boost","label":"BOOST","cr":Rates.KITS.capacitor,
  "effect":"Boost draws 27 energy instead of 36.","parts":{"magnetite":2,"copper":3,"relay":1}},
 "scanner":{"name":"Field scanner lens","icon":"scan","label":"OPTICS","cr":Rates.KITS.scanner,
  "effect":"Scan specimens in 1.10 seconds instead of 1.65.","parts":{"quartz":2,"relay":1}},
 "radiator":{"name":"Loop radiator","icon":"tune","label":"COOLING","cr":Rates.KITS.radiator,
  "effect":"Dissipate heat 25% faster, even under load.","parts":{"copper":2,"ice":2,"coolant":1}},
 "inductor":{"name":"Drive inductor","icon":"work","label":"DRIVE","cr":Rates.KITS.inductor,
  "effect":"Recharge drive energy 25% faster at the same power setting.","parts":{"titanium":2,"magnetite":1,"weave":1}},
 "regulator":{"name":"Shield regulator","icon":"shield","label":"SHIELD","cr":Rates.KITS.regulator,
  "effect":"Recover shields 25% faster after the recharge delay.","parts":{"quartz":2,"titanium":2,"relay":1}}}

static func source(sku:String) -> String:
 return "Derelicts" if sku in SALVAGE or sku in ["magnetite","spares"] else "Asteroid belts"

static func uses(sku:String) -> Array:
 return KITS.filter(func(id):return FITTINGS[id].parts.has(sku))

static func enough(stock:Dictionary,id:String) -> bool:
 var needs:Dictionary=FITTINGS[id].parts
 for sku in needs:
  if stock.get(sku,0)<needs[sku]:return false
 return true

static func eligible(pc) -> bool:
 var site:int=pc.freight_port()
 return site>=0 and pc.ship.flight.avionics.world.is_yard(site) and not pc.visiting() and not pc.ship.crew.bridge.guest and not pc.ship.flight.remote_helm

# Materials are an alternative to a credit order. Never send a sample, sell an
# inventory item or consume a linked workshop kit as part of this transaction.
static func fit(pc,id:String) -> String:
 if not pc.ship.flight.avionics.world.devices.online():return pc.ship.flight.avionics.world.devices.HINT
 if id not in FITTINGS or not eligible(pc):return "Dock at a shipyard."
 if pc.wallet.pending():return pc.wallet.PENDING
 var ship=pc.ship
 var a=ship.flight.avionics
 var stock:Dictionary=ship.store.drift.stock
 if id in a.installed:return "Already fitted."
 if not enough(stock,id):return "Missing parts in Cargo."
 var needs:Dictionary=FITTINGS[id].parts
 var previous:Dictionary=ship.store.systems
 var deed = preload("pilot_deeds/deeds.gd").watch(ship,"fit",id)
 for sku in needs:stock[sku]-=needs[sku]
 a.fittings.append(id);a.installed.append(id)
 ship.store.systems=a.snapshot()
 if not deed.save():
  for sku in needs:stock[sku]+=needs[sku]
  a.fittings.erase(id);a.installed.erase(id);ship.store.systems=previous
  return "Save failed · Parts returned"
 ship._sync_service_deck()
 return FITTINGS[id].name+" fitted · Parts used"

# The shop replenishes its five-batch reserve even when dispatch is
# waiting for someone to collect finished components.
static func sample_coverage(w,site:int) -> int:
 # Includes the board, trade office, ferry and both workshops once.
 # Promised exports stay on the shelf until actually withdrawn.
 if w.has_method("stock_room"):return w.MAX_STOCK-w.stock_room(site,2)
 # A stand-alone counter has just the local stock and one waybill.
 var order:Dictionary=w.jobs.get(str(site),{})
 var booked:=int(order.units) if order.get("good",-1)==2 and not order.has("lines") else 0
 return w.ports[str(site)].stock[2]+booked

static func _budget(w,site:int) -> int:
 return w.new_work_budget(site) if w.has_method("new_work_budget") else w.available_credits(site)

static func premium(sku:String) -> int:
 return 6 if sku in SALVAGE or sku=="spares" else (3 if sku in VEINS else 0)

static func _rate(w,sku:String,stock:int) -> int:
 var target:int=w.Yard.INPUTS[2]*w.Yard.BUFFER_BATCHES
 if stock>=mini(w.MAX_STOCK,target):return 0
 return w.goods_unit_price(2,stock)+premium(sku)

static func bid(pc,sku:String,extra:=0) -> int:
 if extra<0 or not eligible(pc) or not NAMES.has(sku):return 0
 var site:int=pc.freight_port()
 var w=pc.ship.flight.avionics.world
 var fee:=_rate(w,sku,sample_coverage(w,site)+extra)
 return fee if fee<=_budget(w,site) else 0

static func lot(pc,sku:String) -> Dictionary:
 var store=pc.ship.store
 var cap:=mini(store.drift.stock.get(sku,0),store.Fleet.MODELS[store.model].lot)
 var site:int=pc.freight_port()
 var offer:={"sale":sku,"site":site,"cr":0,"units":0}
 if cap<=0 or not NAMES.has(sku) or not eligible(pc):return offer
 var w=pc.ship.flight.avionics.world
 if not w.devices.online():return offer
 var stock:=sample_coverage(w,site)
 var money:=_budget(w,site)
 for offset in cap:
  var price:=_rate(w,sku,stock+offset)
  if price==0 or offer.cr+price>money:break
  offer.cr+=price;offer.units+=1
 return offer

static func sell(pc,sku:String,site:int,amount:int,units:=1) -> String:
 var current:=lot(pc,sku)
 if amount<=0 or current.site!=site or current.units!=units or current.cr!=amount:return "Yard demand changed · Check price"
 var ship=pc.ship
 var stock:Dictionary=ship.store.drift.stock
 var w=ship.flight.avionics.world
 if stock.get(sku,0)<1 or pc.wallet.pending():return "Cargo unavailable."
 var deed = preload("pilot_deeds/deeds.gd").watch(ship,"sale",sku)
 if w.pay_local(site,amount)!=amount:return "Yard budget unavailable."
 stock[sku]-=units;w.ports[str(site)].stock[2]+=units
 if not deed.save():
  stock[sku]+=units;w.ports[str(site)].stock[2]-=units;w.undo_local_payment(site,amount)
  return "Save failed · Cargo returned"
 return "%d × %s sold · +%d cr"%[units,NAMES[sku],amount]
