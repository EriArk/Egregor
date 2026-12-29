# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## All coastal art and sound are scoped to one landing. No kit advances
## its own sun or tide. The second visit reads the same campaign clock.
const Trail=preload("trail.gd")
var way:=Trail.new()
var planning:=false
const Bays=preload("bays.gd")
const Conches=preload("../conches/shore.gd")
const Scree=preload("../scree/shore.gd")
const Pools=preload("../pools/shore.gd")
const Prints=preload("../prints/shore.gd")
var conches:Conches
var shelves:Scree
var pools:Pools
var prints:Prints
const Brine=preload("../brine/shore.gd")
const Wrack=preload("../wrack/shore.gd")
var map:=Bays.new()
var sound:Brine
var plants:Wrack
var day:=.5
var tide:=0.
var _home
var _held:=true
var _actor

func mount(ship,field)->void:
 _home=ship
 _actor=field
 map.mount(field)
 plants=Wrack.new()
 field.add_child(plants)
 plants.mount(field)
 shelves=Scree.new();field.add_child(shelves)
 shelves.mount(field,map)
 pools=Pools.new();field.add_child(pools)
 pools.mount(field,map)
 conches=Conches.new();field.add_child(conches)
 conches.mount(field,map)
 prints=Prints.new();field.add_child(prints)
 prints.mount(field)
 sound=Brine.new()
 field.add_child(sound)
 if is_instance_valid(ship.get(&"sound")):sound.build(ship,field)
 var points:=PackedVector3Array()
 for bay:Dictionary in map.sites:points.append(bay.centre)
 sound.set_pools(points)
 field.tread.connect(contact)

func outside()->bool:
 if not is_instance_valid(_home) or not is_instance_valid(_actor):return false
 var v=_home.frontier
 return v is RefCounted and v.active and v.visiting and v.shore==_actor and not (v.shop or v.room or v.under.room or v.garden.room or v.ride or ("supper" in v and v.supper.inside()) or ("guild" in v and v.guild.inside()) or v.hydro.inside() or v.waterfront.busy())

func contact(key:String,at:Vector3,up:Vector3,land:bool,crouch:bool,speed:float,right:bool)->void:
 if _held or not outside() or _home.paused or _home.frontier.waterfront.on_deck():return
 var w=_home.walker
 var direction:Vector3=w.visual.global_basis.z.slide(up).normalized() if w.visual else w.global_basis.z.slide(up).normalized()
 if direction.is_finite() and direction.length_squared()>.99:
  prints.touch(key,at,up,land,crouch,speed,right,direction)
 if key=="water":
  var amount:=.95 if land else lerpf(.22 if crouch else .35,.60,smoothstep(2.5,5.5,speed))
  sound.touch("wade",at,amount)

func apply(focus:int,phase:int,hint:float)->void:
 pools.apply(focus,phase,hint)
 conches.apply(focus,phase,hint)

func pulse(index:int,kind:String)->void:
 conches.pulse(index,kind)

func clear()->void:
 prints.clear()
 shelves.clear()
 pools.clear()
 conches.clear()

func tick(dt:float,eye:Vector3,seconds:float,feet:Vector3)->void:
 if not is_instance_valid(_actor) or not is_finite(seconds):return
 tide=Bays.tide(seconds,map.phase)
 var near_land:=outside()
 var here:=feet if near_land and not _home.frontier.waterfront.on_deck() else Vector3.INF
 # Only survey an actual walk after descent, with the real ship and
 # settlement in place. A different pad invalidates this route immediately.
 if _actor.away:
  if planning:way.reset();planning=false
 elif here.is_finite() and not _home.paused:
  if not planning:
   planning=true
   way.begin(map,_actor)
  elif not way.done:way.step(760)
 plants.tick(dt,eye,day,tide,here)
 shelves.tick(dt,eye,day,tide,here)
 pools.tick(dt,eye,day,tide,here)
 conches.tick(dt,eye,day,tide,here)
 prints.tick(dt,eye,day,tide,here)
 if near_land:
  _held=false
  sound.tick(dt,eye,day,tide,here)
 else:hush()

func hush()->void:
 if _held:return
 _held=true
 clear()
 if is_instance_valid(sound):sound.hush()

func drop()->void:
 hush();way.reset();planning=false
 if is_instance_valid(_actor) and _actor.tread.is_connected(contact):_actor.tread.disconnect(contact)
 if is_instance_valid(prints):prints.drop()
 if is_instance_valid(shelves):shelves.drop()
 shelves=null
 if is_instance_valid(pools):pools.drop()
 pools=null
 if is_instance_valid(conches):conches.drop()
 prints=null;conches=null
 if is_instance_valid(sound):sound.drop()
 sound=null;plants=null
 _home=null;_actor=null
