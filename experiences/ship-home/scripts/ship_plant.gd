# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Service points share the flight's installed circuits. A fault derates a
## circuit, a breaker isolates it. Emergency output always permits a return.
const PORT="port-drive"
const STARBOARD="starboard-drive"
const BUS="switchboard"
const SHIELD="shield-core"
const SHIFT="shift-core"
const PARTS=[PORT,STARBOARD,BUS,SHIELD,SHIFT]
const TITLES=["Port drive","Starboard drive","Reactor","Shield generator","Shift core"]
const FIELD_LIMIT:=75.
var devices
var health:Dictionary={}
var bypass:=""
var boost_left:=0.
var cooldown:=0.
var fighter:=100.
var cell:=100.
var deployed:=false

func _init() -> void:restore({})

static func percent(source:Dictionary,key:String,default_value:=100.) -> float:
 var value:Variant=source.get(key)
 if (value is float or value is int) and is_finite(float(value)):
  return clampf(value,0.,100.)
 return default_value

func restore(state:Dictionary) -> void:
 bypass="";boost_left=0.;cooldown=0.
 for key in PARTS:health[key]=percent(state,key)
 fighter=percent(state,"fighter");cell=percent(state,"cell")
 deployed=false

func snapshot() -> Dictionary:
 var state:=health.duplicate()
 state.fighter=fighter;state.cell=cell
 return state

# An engineer can hold one failing circuit online. No repair is written
# into the save and the power penalty returns when the bridge expires.
func bridge_fault()->String:
 if cooldown>0.:return "Bypass cooling"
 var part:=weakest()
 if part=="":return "All circuits healthy"
 bypass=part;boost_left=10.;cooldown=28.
 return TITLES[PARTS.find(part)]+"  ·  Bypass active"

func step(dt:float):
 cooldown=maxf(0.,cooldown-dt)
 boost_left=maxf(0.,boost_left-dt)
 if boost_left<=0.:bypass=""

func sustained(key:String) -> float:
 if devices and not devices.online(key):return 0.
 return .25+.0075*float(health[key])

func factor(key:String) -> float:
 var output:=sustained(key)
 return 1. if bypass==key and output>0. else output

func supply(draw:int,capacity:int) -> float:
 return minf(1.,capacity*factor(BUS)/maxi(1,draw))

func strike(local:Vector3,damage:float) -> String:
 if damage<=0.:return ""
 var key:String
 if absf(local.y)>.6:key=BUS
 elif local.z<-.55:key=SHIELD
 elif local.z>.7 and absf(local.x)<.36:key=SHIFT
 else:key=PORT if local.x<0. else STARBOARD
 health[key]=maxf(0.,health[key]-damage*2.2)
 return key

func weakest() -> String:
 var result:=""
 for key in PARTS:
  if health[key]<100. and (result=="" or health[key]<health[result]):result=key
 return result
