# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Public long-range echoes. No private discoveries, flight contact indices,
## rewards or berth reservations. Only resolve a region when it is inspected.
const Atlas:=preload("atlas_catalog.gd")
const Seed:=preload("region_generator.gd")
const Island:=preload("island_plan.gd")
const Biome:=preload("island_biome.gd")
const League:=preload("island_confederation.gd")
const Clusters:=preload("regional_clusters.gd")
const Machine:=preload("relic_machine.gd")
const Ark:=preload("ruin_ark.gd")
const Dig:=preload("cluster_fields.gd")
const VERSION:="egregore/atlas-v2/sounding-v1/"
const LANDFORMS:={"spurs":"Twin spurs","delta":"River delta","ridge":"Ridge","summit":"Summit",
 "mesa":"Mesa","rift":"Split cliffs","caldera":"Caldera","crown":"Terraced basin"}
const STRUCTURES:={"orrery":"Orrery","archive":"Inverted archive","canopy":"Conservatory","reef":"Reef vault"}
const STYLES:=["orrery","archive","canopy","reef"]
const LABELS:=["A","B","C","D","E","F"]
const CLEARANCE:=8400.
var id:int
var strength:float
var settled:bool
var echoes:Array[Dictionary]=[]

# Resolve the same ID for save validation without generating land, towns
# or puzzle graphs for thousands of already visited regions at login.
static func echo_count(chart:Atlas,region:int)->int:
 if region<0 or region>=chart.positions.size() or chart.ports.has(region):return 0
 return 3+floori(Seed.sample(VERSION+str(region)+"/count")*3.)+int(chart.zones[region]>=0 or snappedf(chart.distortion[region],.001)>.68)

static func kind_at(chart:Atlas,region:int,slot:int)->String:
 if slot<0 or slot>=echo_count(chart,region):return ""
 if slot==0:
  if chart.zones[region]>=0:return "station"
  if chart.signatures[region]!=Atlas.Signature.QUIET:
   return "tear" if chart.signatures[region]==Atlas.Signature.RIFT else "knot"
 var key:String=VERSION+str(region)+"/"+LABELS[slot]
 var field:=snappedf(chart.distortion[region],.001)
 return "island" if slot==1 or (slot!=2 and Seed.sample(key+"/nature")>.31+field*.47) else "relic"

func _init(chart:Atlas,region:int) -> void:
 id=region
 if id<0 or id>=chart.positions.size() or chart.ports.has(id):return
 var base:=VERSION+str(id)
 settled=chart.zones[id]>=0
 strength=snappedf(chart.distortion[id],.001)
 var kind:=chart.signatures[id]
 for i in echo_count(chart,id):
  var key:String=base+"/"+LABELS[i]
  var e:={"key":key,"p":_locate(base,key,i),"turn":Seed.sample(key+"/turn")*TAU,
   "tilt":(Seed.sample(key+"/tilt")-.5)*strength*strength*1.85}
  var category:=kind_at(chart,id,i)
  if category=="station":
   e.merge({"kind":"station","label":"Port","tint":chart.colour(id),"tilt":0.},true)
  elif category in ["tear","knot"]:
   var tear:=kind==Atlas.Signature.RIFT
   e.merge({"kind":"tear" if tear else "knot","label":Atlas.SIGNATURES[kind],
    "tint":Color("ff87bb" if tear else "89bfff"),"folds":3+roundi(4.*strength)})
  elif category=="island":
   _island(e)
  else:
   _ruin(e)
  echoes.append(e)

func _locate(base:String,key:String,i:int) -> Vector3:
 if i==0:return Vector3.ZERO
 var phase:=Seed.sample(base+"/rotation")*TAU
 # Stable angular slots give each formation an approach even after a
 # failed placement attempt. Heights fan out in highly distorted regions.
 for attempt in 13:
  var path:=key+"/position/"+str(attempt)
  var a:=phase+TAU*(i-1)/5.+(Seed.sample(path+"/angle")-.5)*1.05
  var r:=lerpf(11900.,27900.,Seed.sample(path+"/orbit"))
  if attempt==12:
   a=phase+TAU*(i-1)/5.
   r=23500.
  var p:=Vector3(r*cos(a),(Seed.sample(key+"/lift")-.5)*(1950.+strength*strength*22100.),r*sin(a)).round()
  var valid:=true
  for other in echoes:
   var q:Vector3=other.p
   if Vector2(q.x-p.x,q.z-p.z).length()<CLEARANCE:valid=false;break
  if valid:return p
 return Vector3.INF

func _present(field:String,value:String) -> bool:
 for other in echoes:
  if other.get(field,"")==value:return true
 return false

func _island(e:Dictionary) -> void:
 var key:String=e.key
 var land:=Island.candidate(key)
 if Seed.sample(key+"/terraces")<.32*strength*strength:
  land.form="crown";land.radius=465.
 if _present("label",LANDFORMS[land.form]):
  var start:=floori(Seed.sample(key+"/secondary")*Island.FORMS.size())
  for i in Island.FORMS.size():
   var other:String=Island.FORMS[(start+i)%Island.FORMS.size()]
   if not _present("label",LANDFORMS[other]):
    land.form=other;land.radius=Island.candidate(key).radius;break
 var habitat:=Biome.describe(key,land.form)
 var palette:Dictionary=Biome.PALETTES[habitat.biome]
 var title:String=LANDFORMS[land.form]
 var data:={"kind":"island","label":title,"land":land,"habitat":habitat,"tint":Color(palette.leaf)}
 if settled:
  var district:=League.choose(key,land.form,land.export)
  data.district=district
  data.tilt=0.
 e.merge(data,true)

func _ruin(e:Dictionary) -> void:
 var key:String=e.key
 var start:=floori(Seed.sample(key+"/structure")*STYLES.size())
 var style:String=STYLES[start]
 for i in STYLES.size():
  style=STYLES[(start+i)%STYLES.size()]
  if not _present("style",style):break
 var tiers:=clampi(2+floori(3.*strength+Seed.sample(key+"/tiers")*2.),2,6)
 if not _present("style","excavation") and (Seed.sample(key+"/layers")<.53-.42*strength or _present("style",style)):
  var purpose:=floori(Seed.sample(key+"/purpose")*Clusters.PURPOSES.size())
  e.merge({"kind":"relic","style":"excavation","label":Clusters.PURPOSES[purpose][0],
   "stream":key+"/dig","age":3+floori(Seed.sample(key+"/age")*9.),"decks":1,"purpose":purpose,
   "biome":Clusters.MATERIALS[floori(Seed.sample(key+"/material")*Clusters.MATERIALS.size())],
   "mirror":Seed.sample(key+"/law")<.5,"tint":Color("f6cb84")})
 else:
  e.merge({"kind":"relic","style":style,"label":STRUCTURES[style],"decks":tiers,
   "tint":Color("bb9cfa") if style in ["archive","orrery"] else Color("73daca")})

# Use the live generators' traversable graph for the projection. Local node
# positions and activation order are never copied into the flight catalogue.
static func topology(e:Dictionary) -> Machine:
 var trail:Machine
 match e.style:
  "excavation":trail=Dig.new()
  "reef","canopy":trail=Ark.new()
  _:trail=Machine.new()
 trail.generate(e)
 return trail
