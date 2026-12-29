# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## Preserve the tiny working parts at gallery scale. One opaque draw per piece.

func _save(asset: Resource, key: String) -> bool:
	var uid := ("Egregore/Bakehouse/1/"+key).sha256_text().left(15).hex_to_int()
	asset.resource_name = "Bakehouse / "+key
	var dest := "res://ready/"+key+".res"
	return ResourceSaver.save(asset,dest,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(dest,uid)==OK


func _asset(key: String) -> bool:
	var file := FileAccess.open("res://lit/"+key+".bin",FileAccess.READ)
	if not file or file.get_32()!=0x4c414e54 or file.get_32()!=1 or file.get_32()!=0: return false
	var count := file.get_32()
	var indices := file.get_32()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _read(file,TYPE_PACKED_VECTOR3_ARRAY,count,12)
	arrays[Mesh.ARRAY_NORMAL] = _read(file,TYPE_PACKED_VECTOR3_ARRAY,count,12)
	arrays[Mesh.ARRAY_TEX_UV] = _read(file,TYPE_PACKED_VECTOR2_ARRAY,count,8)
	arrays[Mesh.ARRAY_COLOR] = _read(file,TYPE_PACKED_COLOR_ARRAY,count,16)
	arrays[Mesh.ARRAY_TEX_UV2] = _read(file,TYPE_PACKED_VECTOR2_ARRAY,count,8)
	arrays[Mesh.ARRAY_INDEX] = file.get_buffer(indices*4).to_int32_array()
	if not indices or not count or file.get_error()!=OK or file.get_position()!=file.get_length(): return false
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return mesh.get_surface_count()==1 and _save(mesh,key)


func _initialize() -> void:
	var ok := _image("brush",Vector2i(128,128),Image.FORMAT_RG8,true)
	for file in DirAccess.get_files_at("res://lit"):
		if file.ends_with(".bin"): ok = _asset(file.get_basename()) and ok
	print("Bakehouse packing complete · ",ok)
	quit(0 if ok else 1)
