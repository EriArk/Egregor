# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local workshop rate card. Prices are whole credits. Fuel is metered in
## millionths of a credit so three purchases of one credit make one unit,
## including after a save between them. Freight stock is a separate unit.
const Plant=preload("../ship_plant.gd")
const KINDS:=["service","fuel","repair","rearm"]
const FUEL_PRICE:=3
const MISSILE_PRICE:=250
const LIMIT:=21900
const CAPACITY:=100
const MAGAZINE:=3
const METER:=1000000
const UNIT:=FUEL_PRICE*METER
const FULL:=CAPACITY*UNIT
const PART:=10000
const UNDAMAGED:=100*PART

static func reading(quantity:float)->int:
 return roundi(quantity*UNIT)

static func fuel_price(before:float,goal:float)->int:
 return ceili(maxi(0,reading(goal)-reading(before))/float(METER))

static func tank_after(before:float,price:int)->float:
 if price<=0:return before
 return mini(FULL,reading(before)+price*METER)/float(UNIT)

# The same damaged component costs the same on its own and in full service.
# Fractions of a percent matter. Charging or discharging a healthy shield
# or the fighter's cell is not structural damage.
static func condition(a)->Array:
 var parts:=[roundi(a.hull*PART),roundi(a.plant.fighter*PART)]
 for part:String in Plant.PARTS:parts.append(roundi(float(a.plant.health[part])*PART))
 return parts

static func damage(parts:Array)->int:
 var points:=4*(UNDAMAGED-int(parts[0]))+2*(UNDAMAGED-int(parts[1]))
 for i in range(2,parts.size()):points+=UNDAMAGED-int(parts[i])
 return points

# Compute the surcharge in whole wear points. Subtracting two condition
# percentages as floats can turn an exact price into a one-credit overcharge.
@warning_ignore("integer_division")
static func _step(points:int,price:int,span:int)->int:
 return (points*price+span-1)/span

static func repair_price(parts:Array)->int:
 var points:=damage(parts)
 if points<=0:return 0
 var patch:=25*4*PART
 var rebuild:=65*4*PART
 # Patching, replacing assemblies and rebuilding the pressure frame.
 # Continuous at both boundaries. A single dent cannot trigger a refit.
 if points<=patch:return 100+_step(points,400,patch)
 if points<=rebuild:return 500+_step(points-patch,4500,rebuild-patch)
 return 5000+_step(points-rebuild,15000,210*4*PART)

static func total(bill:Dictionary)->int:
 var value:=0
 if bill.has("fill"):value+=ceili(int(bill.fill)/float(METER))
 if bill.has("parts"):value+=repair_price(bill.parts)
 if bill.has("rack"):value+=MISSILE_PRICE*(MAGAZINE-int(bill.rack))
 return value

# Only the affected components are bound to the receipt. A repair doesn't
# invalidate a fuel order, but moving a module between ships must not let
# the player fulfil somebody else's estimate.
static func quote(a,model:String,kind:String,limit:=-1)->Dictionary:
 if kind not in KINDS:return {}
 var bill:={"v":1,"model":model}
 if kind in ["fuel","service"]:
  var tank:=reading(a.fuel)
  bill.tank=tank
  bill.fill=mini(FULL-tank,limit*METER) if kind=="fuel" and limit>=0 else FULL-tank
 if kind in ["repair","service"]:bill.parts=condition(a)
 if kind in ["rearm","service"]:bill.rack=a.missiles
 return bill

static func _count(value:Variant,maximum:int)->bool:
 return (value is int or value is float) and is_finite(float(value)) and value>=0 and value<=maximum and value==int(value)

static func valid(bill:Variant,kind:String,price:int)->bool:
 if not bill is Dictionary or kind not in KINDS or not _count(bill.get("v"),1) or bill.v!=1:return false
 if not bill.get("model") is String or bill.model.is_empty():return false
 var fields:=2
 if kind in ["fuel","service"]:
  if not _count(bill.get("tank"),FULL) or not _count(bill.get("fill"),FULL-int(bill.tank)):return false
  # The pump may round the last partial unit only when the tank is full.
  if int(bill.fill)!=FULL-int(bill.tank) and (kind!="fuel" or int(bill.fill)!=price*METER):return false
  fields+=2
 if kind in ["repair","service"]:
  if not bill.get("parts") is Array or bill.parts.size()!=Plant.PARTS.size()+2:return false
  for level in bill.parts:
   if not _count(level,UNDAMAGED):return false
  fields+=1
 if kind in ["rearm","service"]:
  if not _count(bill.get("rack"),MAGAZINE):return false
  fields+=1
 return bill.size()==fields and price>0 and price<=LIMIT and total(bill)==price

static func normalize(raw:Dictionary)->Dictionary:
 var bill:=raw.duplicate(true)
 for key in ["v","tank","fill","rack"]:
  if bill.has(key):bill[key]=int(bill[key])
 if bill.has("parts"):
  for i in bill.parts.size():bill.parts[i]=int(bill.parts[i])
 return bill

# Pre-rate-change orders are already in flight. Use that order's original
# prices only on settlement, never to make a new request.
static func legacy_matches(a,kind:String,price:int)->bool:
 var loss:float=100.-a.hull+(100.-a.plant.fighter)*.5
 for level in a.plant.health.values():loss+=(100.-level)*.25
 var fuel:=ceili(maxf(0.,a.TANK-a.fuel)/4.)
 var repair:=ceili(loss*.4)
 var rack:int=2*(a.RACK_SIZE-a.missiles)
 match kind:
  "fuel":return price>0 and price<=fuel
  "repair":return price==repair
  "rearm":return price==rack
  "service":return price==fuel+repair+rack
 return false
