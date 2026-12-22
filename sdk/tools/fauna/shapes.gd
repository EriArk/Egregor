# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

func _initialize()->void:
 var dirs:=OS.get_cmdline_user_args()
 for part in ["head","body","ear"]:
  var f:=FileAccess.open(dirs[0].path_join(part+".bin"),FileAccess.READ)
  var n:=f.get_32()
  var triangles:=f.get_32()
  var arrays:=[]
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX]=f.get_buffer(12*n).to_vector3_array()
  arrays[Mesh.ARRAY_NORMAL]=f.get_buffer(12*n).to_vector3_array()
  arrays[Mesh.ARRAY_INDEX]=f.get_buffer(4*triangles).to_int32_array()
  var mesh:=ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  if ResourceSaver.save(mesh,dirs[1].path_join(part+".res"),ResourceSaver.FLAG_COMPRESS)!=OK:
   quit(1);return
 quit()
