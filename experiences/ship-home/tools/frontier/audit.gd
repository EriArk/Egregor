# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Godot 4.7.2 offline asset check. Reproject the actual stored triangle
## indices, including the last level selected under low pixel density.
const Coverage=preload("silhouette.gd")
const ROOTS:=["frontier","districts","pad","settlers","shorelife","tram","atrium","anchorages","village"]
var failures:=0
var batches:=0
var meshes:=0

func audit(path:String,mesh:ArrayMesh,part:int)->void:
 var pairs:Array=mesh.get("_surfaces")[part].get("lods",[])
 if pairs.is_empty():return
 var buffers:=mesh.surface_get_arrays(part)
 var xyz:PackedVector3Array=buffers[Mesh.ARRAY_VERTEX]
 var levels:Array[PackedInt32Array]=[buffers[Mesh.ARRAY_INDEX]]
 for i in range(1,pairs.size(),2):
  var raw:PackedByteArray=pairs[i]
  if xyz.size()>65535:levels.append(raw.to_int32_array())
  else:
   var ids:=PackedInt32Array()
   ids.resize(raw.size()/2)
   for k in ids.size():ids[k]=raw.decode_u16(2*k)
   levels.append(ids)
 var extent:=mesh.get_aabb()
 var scores:=Coverage.measure(xyz,extent,levels)
 var short_name:=path.trim_prefix("res://assets/").trim_suffix(".res")
 print(short_name," #",part," coverage ",scores)
 batches+=levels.size()-1
 # A two-point tolerance covers compressed vertex attributes.
 for score:Vector3i in scores:
  if not Coverage.acceptable(score,65):failures+=1

func _initialize()->void:
 for group in ROOTS:
  var folder:String="res://assets/"+group+"/"
  for file in DirAccess.get_files_at(folder):
   if not file.ends_with(".res"):continue
   var mesh=load(folder+file)
   if not mesh is ArrayMesh:continue
   meshes+=1
   for part in mesh.get_surface_count():audit(folder+file,mesh,part)
 print("FRONTIER LOD ",meshes," meshes ",batches," reduced index sets ",failures," lost silhouettes")
 quit(1 if failures or meshes<100 or batches<100 else 0)
