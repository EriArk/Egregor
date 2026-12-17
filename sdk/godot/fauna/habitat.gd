# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A habitat is a convex walkable patch supplied by the caller. It deliberately
## owns no colliders, inputs, avatar bones, save data or inventory grants.
const Animal=preload("animal.gd")
const FoodWeb=preload("food_web.gd")
const Genome=preload("genome.gd")
var food:=FoodWeb.new()
var animals:Array[Animal]=[]
var sites:Array[Vector3]=[]
var elapsed:=0.
const Ecology=preload("ecology.gd")
const Traces=preload("traces.gd")
var ecology:=Ecology.new()
var traces:=Traces.new()
var young:Animal
var sibling:Animal
var parent_slot:=-1
var scenes:={}

func populate(key:String,species:Array,diet:String,energy:float,locations:Array[Vector3],limit:int,renewal:float,meadow:=false)->void:
 assert(animals.is_empty() and locations.size()>=3)
 sites=locations.duplicate()
 for p in sites:food.add_food(p,diet,renewal)
 food.seed_population(key,species,{diet:energy},mini(limit,sites.size()-1))
 ecology.setup(food,meadow)
 add_child(traces)
 for i in food.consumers.size():
  var c:=food.consumers[i]
  var kind:String=c.genes.rig
  assert(kind in Animal.BODIES or Animal.Form.supports(kind))
  if kind in Animal.BODIES and not scenes.has(kind):
   var base:String=get_script().resource_path.get_base_dir()
   scenes[kind]=load(base.path_join("models/"+kind+".scn"))
  var animal:=Animal.new()
  animals.append(animal)
  add_child(animal)
  animal.configure(c.genes,scenes.get(kind))
  animal.position=sites[i]
  animal.rotation.y=Genome.unit(c.genes.identity,"heading")*TAU
  c.last=i;c.retreat=i

func farthest(visitor:Vector3,index:int)->int:
 var best:=0
 var high:=-INF
 for j in sites.size():
  var rank:=sites[j].distance_to(visitor)
  for k in index:
   var peer:=food.consumers[k]
   if peer.state=="Fleeing" and peer.retreat==j:rank-=2.
  if rank>high:best=j;high=rank
 return best

func step(dt:float,visitor:Vector3,rushing:bool,bonus:=0.,others:Array=[])->void:
 if dt<=0.:return
 elapsed+=dt
 ecology.tick(dt)
 ecology.decide(animals)
 food.grow(dt*ecology.rate(),bonus)
 for i in animals.size():
  var c:=food.consumers[i]
  var actor:=animals[i]
  var m:Dictionary=ecology.colony[i]
  if m.away>0.:
   actor.hide();actor.behavior="Away";continue
  if not actor.visible:
   actor.position=sites[m.goal];actor.show();c.state="Foraging"
  var dist:=actor.position.distance_to(visitor)
  var alarm:float=actor.genes.flight_distance*(1.9 if rushing else .57)
  var nearest:=visitor
  for sample in others:
   var radius:float=actor.genes.flight_distance*(1.9 if sample[1] else .57)
   var gap:=actor.position.distance_to(sample[0])
   if gap/radius<dist/alarm:nearest=sample[0];dist=gap;alarm=radius
  for other in ecology.colony.size():
   if ecology.colony[other].target!=i or m.net>=0:continue
   var predator:=animals[other].position
   var gap:=actor.position.distance_to(predator)
   var radius:float=1.55+ecology.cover*.66
   if gap/radius<dist/alarm:nearest=predator;dist=gap;alarm=radius
  var at:=actor.position
  var goal:=at
  var speed:=actor.pace
  c.wait=maxf(0.,c.wait-dt)
  if dist<alarm and m.net<0:
   food.release(i)
   c.retreat=farthest(nearest,i)
   c.wait=1.6;c.state="Fleeing"
  var special:=ecology.steer(i,animals)
  if special.is_finite():
   goal=special
   if c.state=="Hunting":speed*=2.55
   elif c.state=="Migrating":speed*=1.25
  elif c.state in ["Fleeing","Escaped"] and c.wait>0.:
   goal=sites[c.retreat];speed*=2.1
  elif c.wait<=0.:
   var slot:=food.choose(i,at,ecology.roam(i))
   if slot<0:
    c.state="Resting";c.wait=.55
   else:
    c.state="Foraging"
    if food.feed(i,at):ecology.feed(i,slot)
    else:goal=sites[slot]
  actor.behavior=c.state
  var direction:=goal-at
  if direction.length_squared()>.0001:
   var yaw:=atan2(direction.x,direction.z)
   actor.rotation.y=rotate_toward(actor.rotation.y,yaw,dt*5.8)
   # Pivot first. Heading should agree with travel even on short legs.
   var error:=absf(angle_difference(yaw,actor.rotation.y))
   var alignment:=1.-smoothstep(.03,.35,error)
   actor.position=at.move_toward(goal,speed*dt*alignment)
  actor.animate(dt,at.distance_to(actor.position))
  if c.state=="Snared":actor.rotation.y+=sin(elapsed*23.)*dt*1.4
 present(dt)

func hatch(slot:int,second:bool)->Animal:
 var adult:=animals[slot]
 var genes:=adult.genes.duplicate(true)
 genes.identity+="/twin" if second else "/young"
 genes.coat.phase+=.48 if second else 1.37
 genes.coat.tone=genes.coat.tone.lightened(.04 if second else .12)
 var child:=Animal.new()
 add_child(child)
 child.configure(genes,scenes.get(genes.rig))
 child.floor_up=adult.floor_up
 child.position=sites[ecology.colony[slot].den]
 return child

func follow_parent(dt:float,child:Animal,second:bool)->void:
 var leader:=animals[parent_slot]
 child.visible=leader.visible and ecology.growing>=(5. if second else 4.)
 if not child.visible:return
 child.scale=Vector3.ONE*(lerpf(.43,.79,ecology.growing/48.)-(.053 if second else 0.))
 var at:=child.position
 var den:int=ecology.colony[parent_slot].den
 # Stay within the convex habitat. Move towards separate points in the herd
 # so both siblings can follow a fleeing parent without walking in lockstep.
 var goal:=sites[(den+(5 if second else 2))%sites.size()]
 var to:=leader.position.lerp(goal,.23 if second else .17)
 var dir:=to-at
 if dir.length_squared()>.018:
  child.rotation.y=rotate_toward(child.rotation.y,atan2(dir.x,dir.z),dt*8.)
  var pace:=leader.pace*(2.15 if leader.behavior=="Fleeing" else 1.28)
  child.position=at.move_toward(to,pace*dt)
 child.behavior="Following"
 child.animate(dt,at.distance_to(child.position)/child.scale.y)

func present(dt:float)->void:
 traces.update(ecology)
 var slot:=ecology.brood
 if slot!=parent_slot:
  if young:young.free();young=null
  if sibling:sibling.free();sibling=null
  parent_slot=slot
  if slot<0:return
  young=hatch(slot,false)
  if animals[slot].genes.rig in Animal.Form.GRAZERS or animals[slot].genes.rig in Animal.Form.BIRDS:
   sibling=hatch(slot,true)
 if young:follow_parent(dt,young,false)
 if sibling:follow_parent(dt,sibling,true)
