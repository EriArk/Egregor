# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One public catchment, one captain's intervention. Only regional simulation
## time advances the water, supply deadline and leaves. No wall-clock grants.
const Net=preload("network.gd")
const FOREVER:=2147483647
const SUPPLY:=720
const DRAIN:=35.
const BLOOM:=180.
const RUNOUT:=45.
const SIGNALS:=0b1111
const LIMIT:=3
enum Access {NONE, SURVEY, CREW}
var clues:=0
var stamped:=false
var supplied:=-1
var fixed:=-1
var access:=Access.NONE
var samples:=0

func copy():
 var other=get_script().new()
 other.clues=clues;other.stamped=stamped;other.supplied=supplied;other.fixed=fixed
 other.access=access;other.samples=samples
 return other

static func bit(role:String)->int:
 var i:=Net.TASKS.find(role)
 return 0 if i<0 else 1<<i

func found(role:String)->bool:return (clues&bit(role))!=0
func complete()->bool:return fixed>=0
func understood()->bool:return clues==SIGNALS
func remaining(now:int)->int:
 if complete() or now<supplied or supplied<0:return 0
 return maxi(0,SUPPLY-(now-supplied))

func active_time(now:int)->int:
 if complete():return maxi(0,now-fixed)
 return maxi(0,now-supplied) if remaining(now)>0 else -1

func needs(now:int)->String:
 if complete():return "port"
 if stamped:return "mine"
 for role:String in Net.TASKS:
  if not found(role):return role
 return "drive"

func observe(role:String)->bool:
 if bit(role)==0 or found(role) or complete():return false
 clues|=bit(role)
 return true

func sign_ticket(now:int)->bool:
 if stamped or complete() or remaining(now)>0 or now<0 or now>FOREVER-SUPPLY:return false
 if supplied>=0 and now<supplied:return false
 stamped=true
 return true

func deliver(now:int)->bool:
 if not stamped or complete() or now<0 or now>FOREVER-SUPPLY:return false
 if supplied>=0 and now<supplied+SUPPLY:return false
 stamped=false
 supplied=now
 return true

func align(now:int)->bool:
 if not understood() or complete() or now<0 or now<supplied or now>FOREVER:return false
 # The delivery note has no goods on it. Choosing repair leaves the cargo
 # in the captain's own hold, including when a ticket was pending.
 fixed=now;stamped=false
 return true

func assign(who:int,now:int)->bool:
 if not complete() or now<fixed or now-fixed<DRAIN or access!=Access.NONE:return false
 if who!=Access.SURVEY and who!=Access.CREW:return false
 access=who as Access
 return true

# [region, observation mask & flags, latest delivery, permanent repair]
# A completed survey can migrate to a newer layout without pose snapshots.
func row(region:int)->Array:
 return [region,clues|(int(stamped)<<4)|(access<<5)|(samples<<7),supplied,fixed]

func parse(data:Array)->bool:
 if data.size()!=4:return false
 for n:Variant in data:
  if not (n is int or n is float) or not is_finite(n) or n< -1 or n>FOREVER or int(n)!=n:return false
 var raw:=int(data[1])
 if raw<0 or raw>>9:return false
 var choice:=(raw>>5)&3
 var taken:=raw>>7
 var booking:=(raw&16)!=0
 var supply:=int(data[2])
 var done:=int(data[3])
 if choice>Access.CREW or taken>LIMIT or supply>FOREVER-SUPPLY:return false
 if done>=0 and ((raw&SIGNALS)!=SIGNALS or booking or done<supply):return false
 if choice!=Access.NONE and done<0:return false
 if taken>0 and choice!=Access.CREW:return false
 clues=raw&SIGNALS;stamped=booking;access=choice as Access
 supplied=supply;fixed=done;samples=taken
 return true

func _temporary(now:int,span:float)->float:
 if supplied<0 or now<supplied:return 0.
 var age:=float(now-supplied)
 return smoothstep(0.,span,age)*(1.-smoothstep(float(SUPPLY),float(SUPPLY)+RUNOUT,age))

func _state(now:int,span:float,limit:float)->float:
 var t:=_temporary(mini(now,fixed) if complete() else now,span)*limit
 if not complete() or now<fixed:return t
 return lerpf(t,1.,smoothstep(0.,span,float(now-fixed)))

func water(now:int)->float:return 1.-_state(now,DRAIN,.72)
func growth(now:int)->float:return _state(now,BLOOM,.68)

func carries(now:int)->bool:
 return (remaining(now)>0 or (complete() and now>=fixed)) and water(now)<=.29

func pose(net:Net,role:String,now:int)->Dictionary:
 return {"water":water(now),"growth":growth(now),"progress":0.,"effort":0.,
  "angle":float(net.target if complete() else posmod(net.target+3+net.seed%3,8)),
  "brake":false,"fixed":complete(),"relief":remaining(now)>0,"freight":carries(now),
  "access":access,"found":found(role)}

