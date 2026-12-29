# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## Compressed native ArrayMesh resources. One surface, no generated tangents.

func pack_piece(key: String) -> bool:
	var file := FileAccess.open("res://raw/"+key+".bin",FileAccess.READ)
	if not file:
		return false
	var n := file.get_32()
	var count := file.get_32()
	var geometry := []
	geometry.resize(Mesh.ARRAY_MAX)
	geometry[Mesh.ARRAY_VERTEX] = _read(file,TYPE_PACKED_VECTOR3_ARRAY,n,12)
	geometry[Mesh.ARRAY_NORMAL] = _read(file,TYPE_PACKED_VECTOR3_ARRAY,n,12)
	geometry[Mesh.ARRAY_COLOR] = _read(file,TYPE_PACKED_COLOR_ARRAY,n,16)
	geometry[Mesh.ARRAY_TEX_UV] = _read(file,TYPE_PACKED_VECTOR2_ARRAY,n,8)
	geometry[Mesh.ARRAY_TEX_UV2] = _read(file,TYPE_PACKED_VECTOR2_ARRAY,n,8)
	geometry[Mesh.ARRAY_INDEX] = file.get_buffer(count*4).to_int32_array()
	if not count or not n or file.get_error()!=OK or file.get_position()!=file.get_length():
		return false
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,geometry,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	if mesh.get_surface_count()!=1:
		return false
	mesh.surface_set_name(0,"Rain")
	mesh.resource_name = "Terrace / "+key
	var path := "res://ready/"+key+".res"
	var uid := ("Egregore/copper-garden/1/"+key).sha256_text().left(15).hex_to_int()
	print(key," ",mesh.get_aabb())
	return ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(path,uid)==OK


func _initialize() -> void:
	var count := 0
	for path in DirAccess.get_files_at("res://raw"):
		if path.ends_with(".bin"):
			if not pack_piece(path.get_basename()):
				push_error("Unable to pack "+path)
				quit(1)
				return
			count += 1
	quit(int(count==0))
