# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Full sets share the airlock's tailoring, skinned to the existing SDK rig.
## Keep the underlying account outfit intact. The ship owns these two kits.
const Kit=preload("pressure_suit.gd")
const IDS:=["eva-dawn","eva-tide"]
const NODE:="FlightOutfit"
static var patterns:={}

static func worn(key:String) -> String:
 if key.length()!=64 or not key.is_valid_hex_number(false):return ""
 var cfg:=ConfigFile.new()
 if cfg.load("user://flight-kit-"+key+".cfg")!=OK:return ""
 var id=cfg.get_value("outfit","set","")
 return id if id in IDS else ""

static func save(key:String,id:String) -> bool:
 if key.length()!=64 or not key.is_valid_hex_number(false) or (id!="" and id not in IDS):return false
 var cfg:=ConfigFile.new()
 cfg.set_value("outfit","set",id)
 return cfg.save("user://flight-kit-"+key+".cfg")==OK

static func dress(model:Node3D,id:String) -> bool:
 if not is_instance_valid(model):return false
 var rigs:=model.find_children("*","Skeleton3D",true,false)
 if rigs.is_empty():return false
 var rig:Skeleton3D=rigs[0]
 var current:=rig.get_node_or_null(NODE) as MeshInstance3D
 if current and current.get_meta("kit")==id:return true
 if current:
  for item in current.get_meta("covered"):
   if is_instance_valid(item):item.show()
  current.free()
 if id=="":return true
 if id not in IDS or rig.get_bone_count()!=54:return false
 var key:=id+":"+rig.get_concatenated_bone_names()
 if not patterns.has(key):
  for bone in ["head","pelvis","spine","chest","upper_arm.L","forearm.L","hand.L","upper_arm.R","forearm.R","hand.R","thigh.L","shin.L","foot.L","thigh.R","shin.R","foot.R"]:
   if rig.find_bone(bone)<0:return false
  patterns[key]=_tailor(rig,IDS.find(id))
 var covered:Array[MeshInstance3D]=[]
 for part in model.get_child(0).find_children("*","MeshInstance3D",true,false):
  if not part.visible:continue
  var parent:Node=part.get_parent()
  while parent!=model and not parent is BoneAttachment3D:parent=parent.get_parent()
  if parent==model:
   covered.append(part);part.hide()
 var set_mesh:=MeshInstance3D.new()
 set_mesh.name=NODE;set_mesh.mesh=patterns[key];set_mesh.skin=rig.create_skin_from_rest_transforms()
 set_mesh.set_meta("covered",covered);set_mesh.set_meta("kit",id)
 set_mesh.custom_aabb=AABB(Vector3(-.64,-.32,-.7),Vector3(1.28,1.55,1.4))
 rig.add_child(set_mesh);set_mesh.skeleton=NodePath("..")
 return true

# Fit the relaxed sleeves and legs to the A-pose before binding. Leave
# the helmet rigid and keep the jet assembly at the airlock for walking.
static func _tailor(rig:Skeleton3D,index:int) -> ArrayMesh:
 var suit:=Kit.new();suit.fit(index)
 var result:=ArrayMesh.new()
 var groups:={}
 for part:MeshInstance3D in suit.find_children("*","MeshInstance3D",true,false):
  if suit.pack.is_ancestor_of(part):continue
  var transform:=part.transform
  var joint:Node3D=part.get_parent()
  var limb:="body"
  var side:=0.
  while joint!=suit:
   if joint==suit.helmet:limb="head"
   if joint in suit.arms or joint in suit.legs:
    limb="arm" if joint in suit.arms else "leg"
    side=signf(joint.position.x)
    transform=Transform3D(Basis.IDENTITY,joint.position)*transform
   else:transform=joint.transform*transform
   joint=joint.get_parent()
  var material:Material=part.material_override
  if not groups.has(material):
   var group:=SurfaceTool.new();group.begin(Mesh.PRIMITIVE_TRIANGLES);group.set_material(material)
   groups[material]=group
  var st:SurfaceTool=groups[material]
  var arr=part.mesh.surface_get_arrays(0)
  var points:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
  var indices=arr[Mesh.ARRAY_INDEX]
  var suffix:=".L" if side>0 else ".R"
  var bones:Array
  match limb:
   "arm":bones=["upper_arm"+suffix,"forearm"+suffix,"hand"+suffix]
   "leg":bones=["thigh"+suffix,"shin"+suffix,"foot"+suffix]
   "head":bones=["head","head","head"]
   _:bones=["pelvis","spine","chest"]
  var ids:=PackedInt32Array([rig.find_bone(bones[0]),rig.find_bone(bones[1]),rig.find_bone(bones[2]),0])
  for k in (indices if indices!=null else range(points.size())):
   var v:=transform*points[k]
   var a:=1.;var c:=0.
   if limb=="arm":
    v.x+=side*(.015+(.525-v.y)*(.48 if v.y<.525 else .19))
    a=smoothstep(.496,.549,v.y);c=1.-smoothstep(.402,.45,v.y)
   elif limb=="leg":
    v.x+=side*(.003+.053*(.44-v.y)+.051*maxf(0.,.26-v.y))
    v.z-=.017*(1.-smoothstep(.065,.255,v.y))
    a=smoothstep(.231,.295,v.y);c=1.-smoothstep(.045,.101,v.y)
   elif limb=="body":
    a=1.-smoothstep(.45,.534,v.y);c=smoothstep(.534,.615,v.y)
   st.set_bones(ids);st.set_weights(PackedFloat32Array([a,1.-a-c,c,0.]))
   st.set_normal(transform.basis*normals[k])
   if arr[Mesh.ARRAY_COLOR]!=null:st.set_color(arr[Mesh.ARRAY_COLOR][k])
   st.add_vertex(v)
 for st:SurfaceTool in groups.values():
  st.index();st.commit(result)
 suit.free()
 return result
