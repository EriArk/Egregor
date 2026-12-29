# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The expedition seed and stable slot keys are part of the saved-world contract.
## Slots occupy separate arcs of a cluster; individual features use independent samples.
const League=preload("res://scripts/island_confederation.gd")
const CLUSTERS:=[{
 "name":"Stillwater Fold","seed":"stillwater/v1","center":Vector3(28,4,-21),"origin":Vector3(192000,1600,-61000),"tint":Color("97c7ff"),
 "office":"Sounding House","industry":"hydrography","key":"sounding-house","courier":"Sounding Tender","lifeboat":"Stillwater Lifeboat",
 "islands":[
  {"name":"Raincatch Basin","key":"raincatch-basin","form":"delta","goods":[0,2],"instrument":"gauge",
   "marker":"Raincatch water gauge","brief":["Rain basin","Chart the branching watercourses.","Two spill channels feed the same suspended reservoir."]},
  {"name":"Split Choir","key":"split-choir","form":"rift","goods":[2,1],"instrument":"receiver",
   "marker":"Choir receiver","brief":["Split resonance","Map the twin escarpments.","Parallel ridges shelter a narrow trough from the field current."]},
  {"name":"Copper Steps","key":"copper-steps","form":"mesa","goods":[1,2],"instrument":"datum",
   "marker":"Terrace datum","brief":["Copper terraces","Sound the plateau edges.","The upper shelves form a continuous route above the flood line."]}]}]

static func sample(key:String) -> float:
 return key.sha256_text().left(7).hex_to_int()/268435456.0

static func build(recipes:Array,first_region:int,first_id:int,first_berth:int) -> Dictionary:
 var g:={"contacts":[],"terrain":{},"keys_list":[],"berths":[],"ports":{},"fleet":{},"responders":[],
  "names":[],"origins":[],"centres":[],"tints":[],"gates":[],"rooms":{},"briefs":{},"markers":{}}
 for recipe:Dictionary in recipes:
  var region:int=first_region+g.names.size()
  var office:int=first_id+g.contacts.size()
  var berth:int=first_berth+g.berths.size()
  g.names.append(recipe.name);g.origins.append(recipe.origin);g.centres.append(recipe.center);g.tints.append(recipe.tint)
  g.gates.append(office);g.keys_list.append(recipe.key);g.berths.append(office);g.ports[office]=recipe.get("goods",[1,0])
  var workrooms:Array=recipe.get("workrooms",["SURVEY OPERATIONS","HYDROGRAPHY LAB"])
  g.rooms[berth]=[recipe.office.to_upper(),workrooms[0],workrooms[1],recipe.tint.darkened(0.36)]
  g.contacts.append({"name":recipe.office,"industry":recipe.get("industry",""),"kind":"station","sector":region,"site":berth,"p":Vector3.ZERO})
  var rotation:=TAU*sample(recipe.seed+"/axis")
  for i in recipe.islands.size():
   var spec:Dictionary=recipe.islands[i]
   var key:String=recipe.seed+"/"+spec.key
   var id:int=first_id+g.contacts.size()
   var angle:float=rotation+TAU*(i+0.35*(sample(key+"/angle")-0.5))/recipe.islands.size()
   var distance:=lerpf(16500,28000,sample(key+"/orbit"))
   var p:=Vector3(cos(angle)*distance,lerpf(-80,200,sample(key+"/height")),sin(angle)*distance).round()
   g.contacts.append({"name":spec.name,"kind":"island","district":spec.get("district",League.choose(key,spec.form,spec.goods[0])),"sector":region,"site":first_berth+g.berths.size(),"p":p})
   for flag in ["shipyard","centre"]:
    if spec.get(flag,false):g.contacts[-1][flag]=true
   var contour:Array=spec.get("contour",[lerpf(152,197,sample(key+"/radius")),TAU*sample(key+"/shore")])
   g.terrain[id]=[contour[0],contour[1],spec.form]
   g.ports[id]=spec.goods;g.keys_list.append(spec.key);g.berths.append(id)
   if not spec.has("instrument"):continue
   g.briefs[id]=[office]+spec.brief
   g.markers[id]={"type":spec.instrument,"key":"instrument-"+spec.key,"entry":["Technology",spec.marker,spec.brief[1]]}
  g.fleet[first_id+g.contacts.size()]=[office,2,72]
  g.contacts.append({"name":recipe.courier,"kind":"ship","role":"Surveyor","sector":region,"service":true,"p":Vector3.ZERO})
  g.responders.append(first_id+g.contacts.size())
  g.contacts.append({"name":recipe.lifeboat,"kind":"responder","role":"Rescue","sector":region,"service":true,"p":Vector3.ZERO})
 return g
