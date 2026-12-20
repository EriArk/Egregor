# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Independent island test, no profile or services. Compare both paths that
## can construct cover, then follow the weather into the matching shaders.
const Garden=preload("res://scripts/pier03/garden/garden.gd")
const Climate=preload("res://scripts/island_biome.gd")
const Pier=Garden.Pier
const EXAMPLES:={
 "apple-0":Vector2(-45.6,44.3),"pear-0":Vector2(-28.5,31.1),"plum-0":Vector2(-19.,57.9),
 "currant-0":Vector2(-40.2,43.5),"blueberry-0":Vector2(-31.2,36.3)
}
var errors:=0

func check(result:bool,reason:String)->void:
 if not result:
  push_error(reason)
  errors+=1

func _initialize()->void:
 call_deferred("run")

func harvest(land,layout:Dictionary,trees:Array,center:Vector3,garden)->int:
 var inventory:={}
 for pose:Transform3D in trees:
  var foot:=pose.origin-center
  var p:=Vector2(foot.x,foot.z)
  inventory[p.snapped(Vector2.ONE*.01)]=Garden.tree_kind(p)
 var tracked:=0
 for cell:Dictionary in garden.bushes.values():
  for kind:String in cell:
   for pose:Transform3D in cell[kind]:
    var p:=Vector2(pose.origin.x,pose.origin.z)
    inventory[p.snapped(Vector2.ONE*.01)]=kind
    tracked+=1
 var samples:={}
 var sites:=Garden.fruit_sites(land,layout,Rect2())
 for site:Dictionary in sites:
  var p:=Vector2(site.at.x,site.at.z)
  check(not samples.has(site.id),"Unique harvest site "+site.id)
  check(not Garden.Lanes.reserved(p),"Free path to "+site.id)
  check(inventory.get(p.snapped(Vector2.ONE*.01),"")==site.kind,"Matching fruit at "+site.id)
  if site.kind in Garden.BERRIES:tracked-=1
  samples[site.id]=p
 for id:String in EXAMPLES:
  check(samples.get(id)==EXAMPLES[id],"Sample retained "+id)
 check(tracked==0,"Every berry bush is available for gathering")
 return sites.size()

func run()->void:
 var scene:=Node3D.new()
 root.add_child(scene)
 var land:=Garden.Coast.new()
 var layout:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/island-settlements-v1.json")).orchard
 var habitat:=Climate.new("orchard","ridge")
 var center:=Vector3(30.,-3.9,-48.)
 var crown:=land.build(scene,center,94.,64.,0.,"ridge")
 var shore:=crown.get_parent() as Node3D
 habitat.bind(crown.mesh,null)
 var trees:Array[Transform3D]=[]
 # The original layout runs first. A trunk at a new terrace has to leave
 # the plan before it can acquire a collision shape or a picking action.
 for v:Vector4 in Garden.Lanes.PAVILIONS:
  trees.append(Transform3D(Basis.IDENTITY,center+Vector3(v.x,v.y,v.z)))
 var t:=Time.get_ticks_usec()
 Garden.plant(trees,land,center,layout,Rect2())
 var planted:=Time.get_ticks_usec()-t
 var mothers:=0
 for pose:Transform3D in trees:
  if Garden.is_mother(pose,center):
   mothers+=1
   continue
  var at:=pose.origin-center
  var p:=Vector2(at.x,at.z)
  check(Garden._free_site(p,layout,Rect2(),.15),"Planting overlaps a protected site")
  check(absf(land.shore_height(p,94.,0.,"ridge")-at.y)<.11,"Grounded trunk")
 check(mothers==1 and trees.size()>80,"One mother apple and varied hillside groups")
 var a:=Garden.new()
 var b:=Garden.new()
 t=Time.get_ticks_usec()
 a.seed_beds(crown,layout,Rect2(),true)
 land.bake_canopy(crown,trees,94.,layout)
 a.collect(true)
 var seeded:=Time.get_ticks_usec()-t
 b.seed_beds(crown,layout,Rect2(),false)
 check(hash(a.beds)==hash(b.beds) and hash(a.bushes)==hash(b.bushes),"Identical rows after streaming")
 var sites:=harvest(land,layout,trees,center,a)
 var count:={}
 for cell:Dictionary in a.beds.values():
  for kind:StringName in cell:
   count[kind]=int(count.get(kind,0))+cell[kind].size()
   for pose:Transform3D in cell[kind]:
    var point:=Vector2(pose.origin.x,pose.origin.z)
    check(point.distance_to(Garden.Plan.PAD)>9.74,"Apron stays clear")
    check(not Garden.WALK.has_point(point),"Boardwalk stays clear")
    check(not Garden.WORKSHOP.has_point(point),"Workshop stays clear")
    check(not Garden.Lanes.reserved(point),"Benches, paths and pavilions stay clear")
    if Garden.CAMP.has_point(point):check(kind==&"tuft" and not Garden._equipment(point),"Visible footprints")
 check(count.size()>=3 and int(count.get(&"grass",0))>2400,"Groundcover reaches the whole island")
 for species:StringName in Garden.BLOOMS:
  check(int(count.get(species,0))>200,"A substantial meadow of "+species)
 t=Time.get_ticks_usec()
 a.mount(shore,trees,habitat)
 var mounted:=Time.get_ticks_usec()-t
 var grove:=shore.get_node("AppleGrove")
 check(grove.get_node("mother").custom_aabb==grove.get_node("mother_far").custom_aabb,"Shared bough outline")
 var highest:=0.
 for id:StringName in [&"mother",&"mother_far",&"mother_shoots"]:
  var frame:AABB=a.library.get_meta(id).get_aabb()
  check(frame.end.y<=Garden.MOTHER_HEIGHT,"Crown clears the departure corridor")
  highest=maxf(highest,frame.end.y)
 check(highest>Garden.MOTHER_HEIGHT-.02,"Flight bounds fit the tree")
 for kind:String in Garden.BERRIES:
  var bush:=grove.get_node(kind) as MultiMeshInstance3D
  check(not bush.is_in_group("ground_cover"),"Berry bush visible at minimum ground cover")
  check(bush.custom_aabb==grove.get_node(kind+"_far").custom_aabb,"Matching shrub at distance")
 var clock:=1935.
 habitat.shade(habitat.lighting(clock),1.)
 check(habitat.foliage.get_shader_parameter("airflow")==habitat.sward.get_shader_parameter("airflow"),"Shared wind")
 check(habitat.foliage.get_shader_parameter("light_filter")==habitat.sward.get_shader_parameter("light_filter"),"Shared light")
 print("GARDEN trees=",trees.size()," sites=",sites," top=",highest," batches=",grove.get_child_count()," cover=",count,
  " μs plant=",planted," seed and shade=",seeded," upload=",mounted)
 scene.free()
 quit(mini(errors,1))
