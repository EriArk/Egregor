# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Exercise the deployed face meshes, appearance source, frame sharing,
## extreme dimensions, close-up turn and the circular boarding portraits.
const Citizen=preload("../chubriki/citizen.gd")
const Head=Citizen.Portrait
const Id=Citizen.Identity
const PORTRAIT_RADIUS:=.3375
var failures:Dictionary={}
var tests:=0
var reach:=0.
var largest:=0.
var shortest:=100.

func _initialize()->void:call_deferred("run")

func check(ok:bool,message:String)->void:
 tests+=1
 if not ok:failures[message]=true

static func surface(vertex:Vector3,u:float,profile:Vector4,joy:float)->Vector3:
 var center:float=-.042+.030*u
 var lift:float=profile.y+.008*(joy-.5)
 var rise:=center+(vertex.y-center)*profile.z+u*(lift+4.*profile.w*(1.-u))
 return Vector3(signf(vertex.x)*(.126+u*profile.x),rise,vertex.z)

func geometry()->void:
 for name:String in Head.FACES:
  var shape:ArrayMesh=Head.FACES[name]
  check(shape.get_surface_count()==1,"Both ears share one skin draw")
  var a:=shape.surface_get_arrays(0)
  var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
  var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
  var masks:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
  var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
  var tip:=[0,0]
  var cavity:=[0,0]
  var visible:=[0,0]
  var height:=Vector2(1.,-1.)
  var base:=0
  var sizes:=Head.EARS.duplicate()
  sizes.append(Vector4(.180,.024,1.17,.008))
  sizes.append(Vector4(.110,-.022,.77,-.011))
  for i in vertices.size():
   if masks[i].x<.5:continue
   var point:=vertices[i]
   var side:=int(point.x>0.)
   var u:=uv[i].x
   check(normals[i].is_normalized(),"Finite unit normals")
   if masks[i].y>.6:cavity[side]+=1
   if u>.999:
    tip[side]+=1
    height.x=minf(height.x,point.y)
    height.y=maxf(height.y,point.y)
   if u<.001:
    if point.length()<.148:base+=1
   elif u>.54 and point.z>.05 and normals[i].z>.35:visible[side]+=1
   for profile:Vector4 in sizes:
    var bent:=surface(point,u,profile,0.)
    check(shape.custom_aabb.has_point(bent),"Horizon fits conservative bounds")
    check(shape.custom_aabb.has_point(surface(point,u,profile,1.)),"Smile fits conservative bounds")
    if u>.999:check(absf(bent.y+.042)<.28*(absf(bent.x)-.042),"Outward, shallow pitch")
  check(base>8,"No detached pinna")
  check(mini(tip[0],tip[1])>=8 and height.y-height.x<.001,"Both tips narrow to a point")
  check(mini(cavity[0],cavity[1])>20 and mini(visible[0],visible[1])>8,"Inner fold on the front of each ear")

func fitting()->void:
 var variants:={}
 var profiles:={}
 for i in 2048:
  var id:="boarding/berth/"+str(i)
  var a:=Id.describe(id,"Casual_Female")
  var b:=Id.describe(id,"Casual_Female",Color("a38c71"),"traveller")
  var profile:=Head.ear_profile(a)
  check(profile==Head.ear_profile(b),"Jobs and uniforms do not reroll the resident")
  profiles[profile]=true
  variants[posmod(a.seed/101,Head.EARS.size())]=true
  largest=maxf(largest,profile.x)
  shortest=minf(shortest,profile.x)
 check(variants.size()==6 and profiles.size()>220 and largest-shortest>.058,"Different lengths and six silhouettes")
 for i in 84:
  var body:=Citizen.new()
  body.process_mode=Node.PROCESS_MODE_DISABLED
  root.add_child(body)
  body.build("boarding/berth/"+str(i),"OldClassy_Male" if i%7==0 else "Casual_Female",Color.TRANSPARENT,1.,"",true)
  body.rotation.y=.23
  body.player.pause()
  body.rig.force_update_all_bone_transforms()
  body.head.still(body.look.joy)
  var profile:=Head.ear_profile(body.look)
  var face:MeshInstance3D=body.head.get_node("Face")
  var style:ShaderMaterial=face.material_override
  check(style.get_shader_parameter("pinna")==profile and style.get_shader_parameter("skin")==body.look.skin,"Head selects its own profile and skin")
  for side:float in [-1.,1.]:
   var t:=Vector3(side*.266,-.012,-.007)
   var end:Vector3=body.head.to_global(surface(t,1.,profile,body.look.joy))
   var radius:=Vector2(end.x,end.y-.779).length()
   reach=maxf(reach,radius)
   check(radius<=PORTRAIT_RADIUS-.005,"Ear escapes the circular portrait")
  var count:=body.head.get_child_count()
  body.head.build(body.look)
  check(body.head.get_child_count()==count and body.head.get_node("Face").mesh==Head.FACES[body.look.face],"Rebuild keeps the one face surface")
  body.free()
 print("Profiles ",profiles.size()," lengths ",shortest," to ",largest," badge radius ",reach," / ",PORTRAIT_RADIUS)

func run()->void:
 geometry()
 fitting()
 print("Sideways ears ",tests," checks ",failures.keys())
 quit(int(not failures.is_empty()))

