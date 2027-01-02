# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Fixed anchors keep their routes and ids. A cluster adds two related
## excavations, their reserved airspace and a catalogue of physical traces.
const Seed=preload("region_generator.gd")
const REVISION:="strata/v1/"
const ROOTS:=["lantern","prism","cinder","stillwater"]
const MATERIALS:=["reed","prism","ember","reef"]
const NAMES:=["Lumen","Opal","Pyre","Tidal"]
const PURPOSES:=[
 ["Observatory","Lens frame","Star index","The region gate sat dead centre in the lens.","Point by point, the last readings trace the neighbouring island’s path."],
 ["Weir","Intake vane","Flow gauge","Water from the oldest channels fills a reservoir beneath the deck.","The later gauges caught the moment the current turned back."],
 ["Nursery","Root lattice","Seed prism","A store of spores lay sheltered beneath the lower lattice.","After the roof fell in, a colony lived on seeds from the last chambers."],
 ["Belfry","Tuning fork","Echo dial","A note from the tuning fork carried a bearing from tower to tower.","The dial is cracked. It still repeats the station’s last signal."]]
const SPACE:=2600.
const LIMIT:=36700.
const PAD_LANE:=550.

static func anchors(chart:Array,sector:int,seed_key:String,third:="relic")->Array:
 var selected:=[]
 for family in ["island","station",third]:
  var best:=-1
  var score:=INF
  for id in chart.size():
   var row:Dictionary=chart[id]
   if row.sector!=sector or row.kind!=family or not row.has("site") or row.has("cluster") or id in selected:continue
   var dist:=0.
   for neighbor:int in selected:dist+=chart[neighbor].p.distance_to(row.p)
   var weight:=dist+Seed.sample(seed_key+"/anchor/"+str(id))*7200.
   if weight<score:score=weight;best=id
  if best<0:return []
  selected.append(best)
 return selected

static func clear_slot(chart:Array,sector:int,p:Vector3)->bool:
 if p.length()>LIMIT:return false
 var pad:=Vector2(p.x,p.z)
 for row:Dictionary in chart:
  if row.sector!=sector:continue
  if row.has("lane"):
   var a:Vector3=chart[row.lane.x].p
   var b:Vector3=chart[row.lane.y].p
   if Geometry2D.get_closest_point_to_segment(pad,Vector2(a.x,a.z),Vector2(b.x,b.z)).distance_to(pad)<PAD_LANE:return false
  elif row.has("p"):
   var q:=Vector2(row.p.x,row.p.z)
   if q.distance_to(pad)<SPACE:return false
   if not row.has("site") or q.length()<1000.:continue
   # Clear both the new approach and established radial routes from the gate.
   if Geometry2D.get_closest_point_to_segment(q,Vector2.ZERO,pad).distance_to(q)<PAD_LANE:return false
   if Geometry2D.get_closest_point_to_segment(pad,Vector2.ZERO,q).distance_to(pad)<PAD_LANE:return false
 return true

static func place(chart:Array,sector:int,ids:Array,stream:String)->Vector3:
 var origin:Vector3=chart[ids[0]].p
 var pivot:=origin.lerp(chart[ids[1]].p,.16).lerp(chart[ids[2]].p,.13)
 var turn:=TAU*Seed.sample(stream+"/orbit")
 for attempt in 64:
  var angle:=turn+2.39996323*attempt
  var radius:=3300.+Seed.sample(stream+"/radius/"+str(attempt))*minf(11800.,2600.+attempt*260.)
  var p:=(pivot+Vector3(cos(angle)*radius,320.*Seed.sample(stream+"/altitude")-130.,sin(angle)*radius)).round()
  if p.distance_to(origin)<14800. and clear_slot(chart,sector,p):return p
 return Vector3.INF

static func build(base:Array,first:int,salt:="")->Dictionary:
 var result:={"contacts":[],"keys_list":[],"entries":{},"links":{}}
 var chart:=base.duplicate()
 for i in ROOTS.size():
  var seed_key:=REVISION+str(ROOTS[i])+salt
  var ids:=anchors(base,i,seed_key)
  if ids.is_empty():continue
  var family:=(i+int(Seed.sample(REVISION+salt+"/purpose")*PURPOSES.size()))%PURPOSES.size()
  var pair:=[]
  for slot in 2:
   var key:="dig-%s-%d"%[ROOTS[i],slot]
   var stream:=seed_key+"/"+str(slot)
   var p:=place(chart,i,ids,stream)
   if not p.is_finite():break
   var purpose:=(family+slot*(1+int(Seed.sample(REVISION+salt+"/shift")*3.)))%PURPOSES.size()
   var profile:Array=PURPOSES[purpose]
   var label:String=NAMES[i]+" "+profile[0]
   var age:=3+int(Seed.sample(stream+"/age")*9.)
   var spec:={"key":key,"name":label,"kind":"relic","style":"excavation","decks":1,
    "sector":i,"p":p,"cluster":ids,"site":first+result.contacts.size()+slot,"purpose":purpose,
    "biome":MATERIALS[i],"age":age,"stream":stream,"mirror":slot==1}
   pair.append(spec);chart.append(spec)
  if pair.size()!=2:
   chart.resize(chart.size()-pair.size())
   push_error("Cannot reserve both dig sites in "+seed_key)
   continue
  var group:=ids+[chart.size()-2,chart.size()-1]
  for id in group:result.links[id]=group
  for spec:Dictionary in pair:
   result.contacts.append(spec);result.keys_list.append(spec.key)
   var profile:Array=PURPOSES[spec.purpose]
   for j in 2:
    result.entries[spec.key+"-"+str(j)]=["Technology",NAMES[i]+" "+profile[1+j],"%s · %d cycles ago. "%[spec.name,spec.age*100-j*70]+profile[3+j]]
   result.entries[spec.key+"-core"]=["Places",spec.name,"The two strata share a field circuit with "+chart[ids[2]].name+". The short passage returns to the landing pier."]
 return result
