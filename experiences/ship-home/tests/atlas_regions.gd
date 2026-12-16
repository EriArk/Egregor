# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Catalog:=preload("res://scripts/atlas_catalog.gd")
const Region:=preload("res://scripts/atlas_region_plan.gd")
const Echo:=preload("res://scripts/atlas_echo_mesh.gd")
const Places:=preload("res://scripts/atlas_places.gd")
var failures:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok and failures.size()<10:failures.append(why)

func _initialize() -> void:
 var transfer:=Places.departures(15,0)
 check(transfer.size()==2 and transfer[0].contains("Willow") and transfer[1].contains("Reed"),"Both interchange piers")
 check(Places.departures(0,0)[0].contains("Boarding") and not Places.departures(0,Places.Ferries.DWELL)[0].contains("Boarding"),"Gate clock")
 check(Places.departures(19,0)[0].contains("Glass Atoll") and Places.departures(8,0).is_empty(),"Prism service only at a pier")
 var coast:=Echo.Coast.new()
 var models:Dictionary={}
 var atlas:=Catalog.new()
 var kinds:Dictionary={}
 var structures:Dictionary={}
 var habitats:Dictionary={}
 var ids:Dictionary={}
 var count:=0
 var settled:=0
 var peak:=0.
 var calm:=0.
 var hot:=0
 var cool:=0
 for id in atlas.positions.size():
  var plan:=Region.new(atlas,id)
  if atlas.ports.has(id):
   check(plan.echoes.is_empty(),"Never replace an active region")
   continue
  count+=1
  if plan.settled:settled+=1
  check(plan.echoes.size()>=3 and plan.echoes.size()<=6,"Echo count")
  if id%73==0:check(plan.echoes==Region.new(atlas,id).echoes,"Stable plan")
  var centre:=plan.echoes[0]
  check((centre.kind=="station")==plan.settled,"Civil signal")
  check((centre.kind=="tear")==(atlas.signatures[id]==Catalog.Signature.RIFT),"Rift signature")
  check((centre.kind=="knot")==(atlas.signatures[id]==Catalog.Signature.KNOT),"Knot signature")
  var labels:=[]
  for i in plan.echoes.size():
   var e:=plan.echoes[i]
   check(e.label not in labels,"Distinct silhouettes per region")
   labels.append(e.label)
   check(not ids.has(e.key),"Stable unique keys")
   ids[e.key]=true
   var p:Vector3=e.p
   check(p.is_finite() and p.length()<Region.Clusters.LIMIT,"Boundary")
   for j in i:
    var q:Vector3=plan.echoes[j].p
    check(Vector2(q.x-p.x,q.z-p.z).length()>=Region.CLEARANCE,"Clearance")
   check(plan.settled or (e.kind!="station" and not e.has("district")),"No wild settlements")
   kinds[e.kind]=kinds.get(e.kind,0)+1
   if e.kind=="island":
    habitats[e.habitat.biome]=true
    check(Region.Biome.COMPATIBLE[e.land.form].has(e.habitat.biome),"Biome")
    if plan.settled:check(e.district in Region.League.DISTRICTS,"Civil district")
   var type:String=e.land.form if e.kind=="island" else e.get("style",e.kind)
   if not models.has(type):
    var mesh:=Echo.new().build(e,coast)
    check(mesh.get_surface_count()==1 and mesh.get_aabb().size.is_finite() and mesh.get_aabb().has_volume(),"Single bounded mesh for "+type)
    models[type]=true
   if e.kind!="relic":continue
   if plan.strength>.8:peak+=e.decks;hot+=1
   if plan.strength<.25:calm+=e.decks;cool+=1
   # Exercise every generated structure, without instantiating scenery.
   var route:=Region.topology(e)
   structures[e.style]=true
   var end:int=route.stops.crown
   check(not route.guide.get_point_path(0,end).is_empty() and not route.guide.get_point_path(end,0).is_empty(),"Reachable crown and return")
   if e.style=="excavation":
    check(route.navigable(),"Excavation paths")
    for node:int in route.circuit:check(route.inside(route.nodes[node].p)>=0,"Local field")
 check(count==2058 and settled==58,"Region coverage")
 check(models.size()==16,"All landforms, ruins, stations and anomalies")
 check(structures.size()==5 and habitats.size()==7,"Diversity")
 check(hot>0 and cool>0 and peak/hot>calm/cool,"Stronger distortion raises complexity")
 print("Regions ",count," / ",ids.size()," echoes ",kinds," mean levels ",calm/maxi(1,cool)," -> ",peak/maxi(1,hot))
 print("REGIONAL SOUNDINGS: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
