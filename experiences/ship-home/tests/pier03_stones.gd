# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Probe the packed outcrop surfaces in a rotated berth, without the terrain
## underneath them. Rays through clear routes must reach open space.
const Rocks:=preload("res://scripts/pier03/stones/rocks.gd")
const Plans:=preload("res://scripts/pier03/plan.gd")
const Coast:=preload("res://scripts/island_coast.gd")
const Garden:=preload("res://scripts/pier03/garden/garden.gd")
const Lanes:=Garden.Lanes
const Wharf:=preload("res://scripts/pier03/wharf/footprints.gd")
class Airspace:
 const WALK_LAYER:=8
 const orchard_weather:=preload("res://scripts/pier03/weather.gd")
 var hulls:Array[AABB]=[]
 func solid(center:Vector3,extent:Vector3)->void:
  hulls.append(AABB(center-.5*extent,extent).grow(3.1))

var f:=Airspace.new()
var shore:=Node3D.new()
var errors:=0
var queries:=0

func _initialize()->void:
 verify.call_deferred()

func check(ok:bool,why:String)->void:
 if ok:return
 errors+=1
 if errors<10:push_error(why)

func cast(p:Vector2)->Dictionary:
 var from:=shore.to_global(Vector3(p.x,52.,p.y))
 var to:=shore.to_global(Vector3(p.x,-8.,p.y))
 queries+=1
 return shore.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,f.WALK_LAYER))

func passable(p:Vector2)->void:
 check(cast(p).is_empty(),"Obstructed route at "+str(p))

func verify()->void:
 root.add_child(shore)
 shore.position=Vector3(30.,-3.902,-48.)
 shore.rotation.y=PI
 var center:=Vector3(30.,-5.352,-48.)
 var start:=Time.get_ticks_usec()
 Rocks.install(f,shore,center,{})
 var delay:=Time.get_ticks_usec()-start
 await physics_frame
 await physics_frame
 var masses:=shore.get_node("Outcrops")
 var ledges:=masses.get_node("Ledges") as StaticBody3D
 var skin:ConcavePolygonShape3D=ledges.get_child(0).shape
 check(ledges.collision_layer==f.WALK_LAYER and ledges.collision_mask==0,"Walking layer")
 var visible:=0
 var triangles:=0
 for node in masses.get_children():
  if node is MeshInstance3D:
   visible+=1
   triangles+=node.mesh.surface_get_array_index_len(0)/3
   check(node.material_override is ShaderMaterial and node.mesh.get_surface_count()==1,"Batched stone shader")
 check(visible>0 and visible<40 and triangles<220000,"Bounded mesh cost")
 check(not f.hulls.is_empty(),"Register the high shelves for flight")
 var lane:=AABB(center+Vector3(-40.,-10.,0.),Vector3(20.,60.,154.))
 for obstacle in f.hulls:check(not lane.intersects(obstacle),"Keep landing approach clear "+str(obstacle))
 for i in 57:
  var t:=i/56.
  var p:=Coast.PAD_FROM_CENTER+Vector2(-17.*t-4.*sin(PI*t),-56.*t)
  for offset in [-3.,0.,3.]:passable(p+Vector2(offset,0.))
 for base:Vector3 in [Vector3.ZERO,Coast.MEADOW_PAD,Coast.SURVEY_FLAT]:
  var p:=Coast.PAD_FROM_CENTER+Vector2(base.x,base.z)
  for i in 36:passable(p+Vector2.from_angle(i*TAU/36.)*8.8)
 for end:Vector2 in Garden.TRIPODS:passable(end)
 for entry in [Lanes.BENCHES,Lanes.BEDS,Lanes.LIGHTS]:
  for p:Vector3 in entry:passable(Vector2(p.x,p.y))
 for p:Vector4 in Lanes.PAVILIONS:passable(Vector2(p.x,p.z))
 for i in range(1,Plans.lanes.size()):
  var a:=Plans.lanes[i-1]
  var b:=Plans.lanes[i]
  var steps:=ceili(a.distance_to(b)*3.)
  for step in steps:
   var pt:=a.lerp(b,float(step)/steps)
   passable(Vector2(pt.x,pt.z))
 var mother:=Plans.LOCAL*Garden.MAIN_FOOT
 passable(Vector2(mother.x,mother.z))
 for line:Array in Garden.ROWS.values():
  for plant:Vector3 in line:
   var foot:=Vector2(plant.x,plant.z)
   passable(foot)
   for j in 8:passable(foot+Vector2.from_angle(j*TAU/8.)*1.2)
 for i in range(-54,6):
  for j in range(-82,17):
   var at:=Vector3(i*.25,0,j*.25)
   if not Wharf.on_deck(at):continue
   var p:=Plans.LOCAL*at
   passable(Vector2(p.x,p.z))
 var survey:=Coast.new(true)
 # Test the actual seeded grove in addition to the named design points.
 # No inherited orchard tree may perch on an unsupported face.
 var town:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/island-settlements-v1.json")).orchard
 town.waterfront=Plans.WATERFRONT.duplicate()
 for cooperative in 2:
  if cooperative:town.waterfront.append(Plans.WORKSHOP)
  var trees:=preload("res://scripts/egregore_flight.gd").grove_layout(survey,center,94.,0.,true,"ridge",town,Rect2())
  for tree:Transform3D in trees:
   var base:=tree.origin-center
   var foot:=Vector2(base.x,base.z)
   var y:=survey.shore_height(foot,94.,0.,"ridge")
   passable(foot)
   for i in 8:
    var bearing:=Vector2.from_angle(i*TAU/8.)
    passable(foot+bearing*1.4)
    var support:=survey.shore_height(foot+bearing*.58,94.,0.,"ridge")
    check(absf(y-support)<.61,"Unsupported roots at "+str(foot))
 var ledge_probes:=[Vector2(-36.6,68.36),Vector2(11.,-13.)]
 for peak:Vector3 in Plans.SPURS:ledge_probes.append(Vector2(peak.x,peak.y))
 for p:Vector2 in ledge_probes:
  var hit:=cast(p)
  check(not hit.is_empty() and hit.collider==ledges and hit.normal.y>.10 and shore.to_local(hit.position).y>survey.shore_height(p,94.,0.,"ridge"),"Physical stone at "+str(p))
 print("Stones ",visible," batches · ",triangles," close · ",skin.get_faces().size()/3," collision · ",f.hulls.size()," hulls · ",queries," rays · ",delay," µs")
 shore.free()
 if not errors:print("PASS: ledges, paths, fruit rows, pier, survey and flight approach")
 quit(int(errors!=0))
