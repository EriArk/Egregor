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

func populate(key:String,species:Array,diet:String,energy:float,locations:Array[Vector3],limit:int,renewal:float)->void:
 assert(animals.is_empty() and locations.size()>=3)
 sites=locations.duplicate()
 for p in sites:food.add_food(p,diet,renewal)
 food.seed_population(key,species,{diet:energy},mini(limit,sites.size()-1))
 var scenes:={}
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
 food.grow(dt,bonus)
 for i in animals.size():
  var c:=food.consumers[i]
  var actor:=animals[i]
  var dist:=actor.position.distance_to(visitor)
  var alarm:float=actor.genes.flight_distance*(1.9 if rushing else .57)
  var nearest:=visitor
  for sample in others:
   var radius:float=actor.genes.flight_distance*(1.9 if sample[1] else .57)
   var gap:=actor.position.distance_to(sample[0])
   if gap/radius<dist/alarm:nearest=sample[0];dist=gap;alarm=radius
  var at:=actor.position
  var goal:=at
  var speed:=actor.pace
  c.wait=maxf(0.,c.wait-dt)
  if dist<alarm:
   food.release(i)
   c.retreat=farthest(nearest,i)
   c.wait=1.6;c.state="Fleeing"
  if c.state=="Fleeing" and c.wait>0.:
   goal=sites[c.retreat];speed*=2.1
  elif c.wait<=0.:
   var slot:=food.choose(i,at)
   if slot<0:
    c.state="Resting";c.wait=.55
   else:
    c.state="Foraging"
    if not food.feed(i,at):goal=sites[slot]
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
