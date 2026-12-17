# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The data model has no scene, frame clock or reward authority. Quantities
## represent local forage, not account items. Can also run without visuals.
const Genome=preload("genome.gd")
var patches:Array[Dictionary]=[]
var consumers:Array[Dictionary]=[]
var meals:=0

# Adapted from Thrive's MichePopulation.CalculateIndividualCost and
# CalculatePopulationInPatch. Split the energy of a niche once among its
# occupants. Resolve small territories one individual at a time.
static func cost(spec:Dictionary,activity:float)->float:
 return maxf(.01,float(spec.basal)+float(spec.motion)*clampf(activity,0.,1.))

static func population(site:String,species:Array,energy:Dictionary,limit:int)->Array[Dictionary]:
 var available:=energy.duplicate()
 var plan:Array[Dictionary]=[]
 var counts:={}
 var order:=species.duplicate()
 order.sort_custom(func(a,b):return a.key<b.key)
 while plan.size()<limit:
  var best:Dictionary={}
  var score:=-1.
  for spec in order:
   var index:int=counts.get(spec.key,0)
   if index>=spec.cap:continue
   var genes:=Genome.create(spec,site,index)
   var demand:=cost(spec,genes.activity)
   if floori(float(available.get(spec.diet,0.))/demand)<1:continue
   var fit:=float(spec.get("fitness",1.))*(.9+Genome.unit(genes.identity,"habitat")*.2)/(index+1.)
   if fit>score:
    genes.demand=demand;genes.diet=spec.diet
    best=genes;score=fit
  if best.is_empty():break
  plan.append(best)
  counts[best.key]=int(counts.get(best.key,0))+1
  available[best.diet]-=best.demand
 return plan

func add_food(pos:Vector3,kind:String,growth:float,stock:=1.)->void:
 patches.append({"point":pos,"insects":.86,"kind":kind,"growth":growth,"stock":stock,"claim":-1})

func seed_population(site:String,species:Array,energy:Dictionary,limit:int)->void:
 consumers.clear();meals=0
 for patch in patches:patch.claim=-1
 for genes in population(site,species,energy,limit):
  if not patches.any(func(p):return p.kind==genes.diet):continue
  consumers.append({"genes":genes,"resource":"stock","meal":-1,"wait":0.,"state":"Foraging","last":-1,"visits":0})

func grow(seconds:float,boost:=0.)->void:
 for p in patches:
  p.stock=clampf(p.stock+seconds*p.growth+boost,0.,1.)
  p.insects=clampf(p.insects+seconds*p.growth*(.22+.91*p.stock)+boost,0.,1.)

func release(i:int)->void:
 var c:=consumers[i]
 if c.meal>=0:patches[c.meal].claim=-1
 c.meal=-1

func choose(i:int,from:Vector3,roam:=false)->int:
 var c:=consumers[i]
 if c.meal>=0:return c.meal
 var score:=-INF
 for j in patches.size():
  var p:=patches[j]
  if p.claim>=0 or p.kind!=c.genes.diet or p[c.resource]<c.genes.meal:continue
  var rank:float=p[c.resource]+(.132 if roam else -.045)*from.distance_to(p.point)-(.8 if c.last==j else 0.)
  if rank>score:c.meal=j;score=rank
 if c.meal>=0:patches[c.meal].claim=i
 return c.meal

func feed(i:int,position:Vector3)->bool:
 var c:=consumers[i]
 if c.meal<0:return false
 var p:=patches[c.meal]
 if p.claim!=i or p.point.distance_squared_to(position)>.09 or p[c.resource]<c.genes.meal:return false
 p[c.resource]-=c.genes.meal;c.last=c.meal;c.visits+=1;meals+=1
 release(i)
 c.state="Feeding";c.wait=4.2-1.4*c.genes.activity
 return true

# A distant patch needs only the last stocks and the rate of consumption.
# Project growth and demand in one pass on return, without ticking the
# absent animals or creating any loot. Production from visits is discrete.
func sample(time:float,visits:int)->Dictionary:
 var demand:={}
 var hunters:={}
 var count:={}
 for p in patches:count[p.kind]=int(count.get(p.kind,0))+1
 for c in consumers:
  var g:Dictionary=c.genes
  var rate:float=g.meal/(4.2-1.4*g.activity+3./g.activity)
  var pool:=hunters if c.resource=="insects" else demand
  pool[g.diet]=float(pool.get(g.diet,0.))+rate
 var insects:=PackedFloat32Array()
 var hatch:=PackedFloat32Array()
 var stock:=PackedFloat32Array()
 var rates:=PackedFloat32Array()
 for p in patches:
  insects.append(p.insects)
  hatch.append(p.growth*(.22+.91*p.stock)-float(hunters.get(p.kind,0.))/count[p.kind])
  stock.append(p.stock)
  rates.append(p.growth-float(demand.get(p.kind,0.))/count[p.kind])
 return {"insects":insects,"hatch":hatch,"stock":stock,"rates":rates,"time":time,"visits":visits}

func resume(sampled:Dictionary,time:float,bonus:float)->void:
 if sampled.stock.size()!=patches.size():return
 var seconds:=maxf(0.,time-sampled.time)
 for j in patches.size():
  if sampled.has("insects"):
   patches[j].insects=clampf(sampled.insects[j]+seconds*sampled.hatch[j]+bonus,0.,1.)
  patches[j].stock=clampf(sampled.stock[j]+seconds*sampled.rates[j]+bonus,0.,1.)
