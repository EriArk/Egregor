# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Drift contact positions are the clear holding points, not the centres of mass.
## IDs of earlier berths and contracts stay fixed when a new formation is added.
const YardParts=preload("res://scripts/yard_catalog.gd")
const Seed=preload("region_generator.gd")
const Space=preload("regional_clusters.gd")
const VERSION="drift-v1/"
const STEP=Vector3(10,6,10)
const ENTRY=Vector3(0,0,-34)
const DIRECTIONS=[Vector3i.BACK,Vector3i.FORWARD,Vector3i.LEFT,Vector3i.RIGHT,Vector3i.UP,Vector3i.DOWN]
const ROOMS=["Exchange","Coolant","Observatory","Relay","Stores"]
const PREFIX=["Garnet","Rime","Oriel","Morrow","Indigo","Pale","Kestrel","Mica"]

static func build(chart:Array,names:Array,salt:="",first_sector:=0) -> Array:
 var result:=[]
 var reserved:=chart.duplicate()
 for region in range(first_sector,names.size()):
  var root:=VERSION+str(names[region])+"/"+salt
  var anchors:=Space.anchors(chart,region,root)
  # Newly settled regions can have a working gate and inhabited islands
  # before any ruin is catalogued. Use a distinct island as the third fix.
  if anchors.is_empty():anchors=Space.anchors(chart,region,root,"island")
  if anchors.is_empty():continue
  for slot in 4:
   var key:=root+"/"+str(slot)
   var p:=Space.place(reserved,region,anchors,key)
   if not p.is_finite():continue
   var belt:=slot%2==0
   var title:String=PREFIX[(int(Seed.sample(root)*PREFIX.size())+slot*3)%PREFIX.size()]
   var row:={"kind":"belt" if belt else "wreck","sector":region,"p":p,"drift":key,
    "name":title+(" Belt" if belt else " Hulk"),"role":"Asteroid field" if belt else "Derelict"}
   var plan:=generate(key,belt)
   if not validate(plan):continue
   row.plan=plan
   result.append(row);reserved.append(row)
 return result

static func generate(key:String,belt:bool) -> Dictionary:
 var out:={"key":key,"rocks":[],"rooms":{},"route":{},"nodes":[],"tint":Color.from_hsv(Seed.sample(key+"/color"),.46,.89)}
 if belt:asteroids(out)
 else:freighter(out)
 distribute(out,belt)
 return out

# Roll materials only after geometry and contract reserves are fixed. Two
# complementary fields of each type cover all three materials in each region.
static func distribute(plan:Dictionary,belt:bool) -> void:
 var slot:=int(str(plan.key).get_file())
 var sector:String=str(plan.key).get_slice("/",1)
 var first:=mini(2,int(Seed.sample(sector+"/industry")*3))
 var pool:Array=YardParts.VEINS if belt else YardParts.SALVAGE
 var choices:=[pool[first],pool[(first+1+int(slot>=2))%3]]
 var candidates:Array=[]
 var seen:={}
 for node in plan.nodes:
  if not seen.has(node.sku):
   seen[node.sku]=true
   continue
  if node!=plan.nodes.back():candidates.append(node)
 # A four-room wreck still needs both new parts. Keep the last
 # cache in its original role unless it is the only spare location.
 if candidates.size()<2 and candidates.size()+seen.size()<plan.nodes.size():candidates.append(plan.nodes.back())
 var rng:=RandomNumberGenerator.new()
 rng.seed=(plan.key+"/lodes").sha256_text().left(12).hex_to_int()
 for i in range(candidates.size()-1,0,-1):
  var j:=rng.randi_range(0,i)
  var swap:Dictionary=candidates[i]
  candidates[i]=candidates[j];candidates[j]=swap
 var types:=PackedStringArray()
 for i in mini(candidates.size(),maxi(2,plan.nodes.size()/2)):
  var node:Dictionary=candidates[i]
  node.sku=choices[i%2]
  if belt:node.title="Mineral vein"
  if node.sku not in types:types.append(node.sku)
 plan.resources=types
 plan.seams=" / ".join(types).capitalize()


static func asteroids(plan:Dictionary) -> void:
 var key:String=plan.key
 var tilt:=Basis(Vector3.FORWARD,Seed.sample(key+"/tilt")*1.2-.6)
 var offset:=Seed.sample(key+"/bearing")*TAU
 var arc:=.56+Seed.sample(key+"/arc")*.34
 # Interleaving arms leave a clear vertical path for the autopilot.
 for i in 84:
  var stream:=key+"/rock/"+str(i)
  var angle:=offset+i*2.39996323
  var radius:=23.+77.*Seed.sample(stream+"/radius")
  var pos:=tilt*Vector3(radius*sin(angle),Seed.sample(stream+"/y")*25.-12.,radius*arc*cos(angle))
  var r:=1.8+4.9*pow(Seed.sample(stream+"/mass"),2)
  if Vector2(pos.x,pos.z).length()<r+17.:continue
  var clear:=true
  for rock in plan.rocks:
   if pos.distance_to(rock.at)<r+rock.radius+3.8:clear=false;break
  if not clear:continue
  var sku:="ice" if Seed.sample(stream+"/ice")<.38 else "bauxite"
  var rock:={"at":pos,"radius":r,"sku":sku,"key":stream,"title":"Ice vein" if sku=="ice" else "Bauxite vein"}
  plan.rocks.append(rock)
  if i%3!=0:plan.nodes.append(rock)

static func freighter(plan:Dictionary) -> void:
 var key:String=plan.key
 var depth:=4+int(Seed.sample(key+"/length")*3.)
 var decks:=2+int(Seed.sample(key+"/decks")*2.)
 plan.decks=decks
 var lift:=1+int(Seed.sample(key+"/shaft")*(depth-2))
 var rooms:Dictionary=plan.rooms
 for y in decks:
  var length:=depth-int(y>0 and Seed.sample(key+"/short/"+str(y))<.6)
  for i in length:
   var cell:=Vector3i(0,y,-i)
   var stream:=key+"/"+str(cell)
   rooms[cell]="Airlock" if cell==Vector3i.ZERO else ("Shaft" if i==lift else "Gallery")
   for side in [-1,1]:
    var branch:=stream+"/"+str(side)
    if Seed.sample(branch)>.57 and i!=length-1:continue
    var wing:=cell+Vector3i(side,0,0)
    var purpose:=int(Seed.sample(branch+"/role")*ROOMS.size())
    rooms[wing]=ROOMS[purpose]
    var pos:=ENTRY+Vector3(wing)*STEP+Vector3(2.55*side,-.3,0)
    var sku:="magnetite" if purpose%2==0 else "spares"
    plan.nodes.append({"at":pos,"radius":.48,"sku":sku,"key":branch,"plating":true,"title":rooms[wing]+" cache"})
 # Record a shortest path out, using the exact openings cut by the builder.
 var list:=[Vector3i.ZERO]
 plan.route[Vector3i.ZERO]=Vector3i.ZERO
 for cell:Vector3i in list:
  for d:Vector3i in DIRECTIONS:
   if linked(rooms,cell,d) and not plan.route.has(cell+d):
    plan.route[cell+d]=cell;list.append(cell+d)

static func linked(rooms:Dictionary,cell:Vector3i,d:Vector3i) -> bool:
 if not rooms.has(cell+d):return false
 if d.y!=0:return rooms[cell]=="Shaft" and rooms[cell+d]=="Shaft"
 return d.z==0 or cell.x==0

static func validate(plan:Dictionary) -> bool:
 if plan.nodes.is_empty():return false
 var ids:={}
 for spot in plan.nodes:
  if ids.has(spot.key) or spot.at.length()+spot.radius>112.:return false
  ids[spot.key]=true
 if not plan.rocks.is_empty():return plan.rocks.size()>=16
 if not plan.rooms.has(Vector3i.ZERO):return false
 for room in plan.rooms:
  var cell:Vector3i=room
  var seen:={}
  while cell!=Vector3i.ZERO:
   if seen.has(cell) or not plan.route.has(cell):return false
   seen[cell]=true
   var d:Vector3i=plan.route[cell]-cell
   if d not in DIRECTIONS or not linked(plan.rooms,cell,d):return false
   cell+=d
 return true
