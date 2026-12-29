# SPDX-License-Identifier: GPL-3.0-or-later
# Batch input checks and consumption adapted from The Space Project, MIT, © 2026 Kalcode.
# See licenses/Regional-simulation.md and licenses/The-Space-Project-MIT.txt.
extends RefCounted

# Commodity indices match Region Director's regional warehouse catalogue.
const COMPONENTS:=1
const INPUTS:={0:2,2:2}
const OUTPUT:=4
const CYCLE:=60
const MELT_TIME:=30
const PLATES:=2

# The two plate mould reserves one real assembly slot. It joins the usual
# production line once the alloy has set, even if the captain has left.
static func cast_waiting(port:Dictionary) -> bool:
 return port.get("melt",{}).get("kind","")=="parts"

static func cast_ready(port:Dictionary,now:int) -> bool:
 return cast_waiting(port) and now>=port.melt.due

const BUFFER_BATCHES:=5
const RELIEF_BATCHES:=2

# Freight categories are shared across regions. The local service determines
# what the shift does and how many units it consumes and releases to dispatch.
const SHIPYARD:={"title":"Shipyard production","activity":"Fabricating","product":"Replacement components","inputs":INPUTS,"good":COMPONENTS,"yield":OUTPUT,"cycle":CYCLE}
const SERVICES:={
 "rigging":{"title":"Materials lab","activity":"Testing stay cables","product":"Stress samples","inputs":{1:2,0:1},"good":2,"yield":4,"cycle":90},
 "life_sciences":{"title":"Life sciences lab","activity":"Culturing specimens","product":"Culture samples","inputs":{1:2,0:1},"good":2,"yield":4,"cycle":90},
 "cartography":{"title":"Wayfinders’ chart office","activity":"Processing field surveys","product":"Survey data samples","inputs":{0:2,1:1},"good":2,"yield":3,"cycle":60},
 "mineral_assay":{"title":"Mineral assay office","activity":"Assaying component lots","product":"Graded mineral samples","inputs":{1:2},"good":2,"yield":3,"cycle":60},
 "hydrography":{"title":"Hydrography workshop","activity":"Calibrating instruments","product":"Calibrated sensor components","inputs":{0:1,2:2},"good":1,"yield":4,"cycle":90}
}

static func recipe_at(contact:Dictionary) -> Dictionary:
 if contact.get("shipyard",false):return SHIPYARD
 return SERVICES.get(contact.get("industry",""),{})

static func has_space(stock:Array,capacity:int,recipe:Dictionary=SHIPYARD) -> bool:
 return int(stock[recipe.good])+int(recipe["yield"])<=capacity

static func ready(stock:Array,recipe:Dictionary=SHIPYARD,held:Dictionary={}) -> bool:
 for good:int in recipe.inputs:
  if stock[good]-int(held.get(good,0))<recipe.inputs[good]:return false
 return true

# Count future batches. The current batch already owns its inputs and its output space.
static func output_slots(port:Dictionary,capacity:int,recipe:Dictionary) -> int:
 var free:=capacity-int(port.stock[recipe.good])
 return maxi(0,floori(float(free)/int(recipe["yield"]))-int(port.batch_due>0)-int(cast_waiting(port)))

static func queued_batches(port:Dictionary,capacity:int,recipe:Dictionary) -> int:
 var count:=output_slots(port,capacity,recipe)
 for good:int in recipe.inputs:
  count=mini(count,floori(float(port.stock[good])/int(recipe.inputs[good])))
 return count

# A running shift holds its output capacity and has already consumed its inputs.
static func tick(port:Dictionary,now:int,capacity:int,recipe:Dictionary=SHIPYARD,relief:bool=false,held:Dictionary={}) -> void:
 var stock:Array=port.stock
 if port.batch_due>0:
  if now<port.batch_due:return
  stock[recipe.good]+=int(recipe["yield"])
  port.batches+=1;port.batch_due=0
  if port.get("melt",{}).get("kind")=="assembling":port.erase("melt")
 if not has_space(stock,capacity,recipe):return
 if cast_ready(port,now):
  port.melt.kind="assembling"
 else:
  if output_slots(port,capacity,recipe)==0 or not ready(stock,recipe,held):return
  for good:int in recipe.inputs:stock[good]-=int(recipe.inputs[good])
 port.batch_due=now+maxi(30,int(recipe.cycle)-(30 if relief else 0))
