# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Offline only. Read one indexed surface in the pier forge layout.

func _read(file: FileAccess, type: int, n: int, stride: int) -> Variant:
	var stream := PackedByteArray()
	stream.resize(8)
	stream.encode_u32(0,type)
	stream.encode_u32(4,n)
	stream.append_array(file.get_buffer(n*stride))
	return bytes_to_var(stream)


func _save(key: String) -> bool:
	var file := FileAccess.open("res://raw/"+key+".bin", FileAccess.READ)
	if not file or file.get_32()!=1:
		return false
	var n := file.get_32()
	var indices := file.get_32()
	if n==0 or file.get_length()!=12+48*n+indices*4:
		return false
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = _read(file,TYPE_PACKED_VECTOR3_ARRAY,n,12)
	surface[Mesh.ARRAY_NORMAL] = _read(file,TYPE_PACKED_VECTOR3_ARRAY,n,12)
	surface[Mesh.ARRAY_TEX_UV] = _read(file,TYPE_PACKED_VECTOR2_ARRAY,n,8)
	surface[Mesh.ARRAY_COLOR] = _read(file,TYPE_PACKED_COLOR_ARRAY,n,16)
	surface[Mesh.ARRAY_INDEX] = file.get_buffer(indices*4).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Wrack / "+key
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	var path := "res://ready/"+key+".res"
	var uid := ("Egregore/wrack/1/"+key).sha256_text().left(15).hex_to_int()
	return mesh.get_surface_count()==1 and ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)==OK \
			and ResourceSaver.set_uid(path,uid)==OK


func _initialize() -> void:
	var count := 0
	for name in DirAccess.get_files_at("res://raw"):
		if name.ends_with(".bin") and _save(name.get_basename()):
			count += 1
	print("Wrack · ",count," single-surface models")
	quit(int(count!=14))
