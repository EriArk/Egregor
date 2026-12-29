# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## The three tiers share a surface. Only the first uses the small fittings.
const TIERS := [.0,.064,.213]


func piece(key: String) -> bool:
	var file := FileAccess.open("res://raw/"+key+".bin",FileAccess.READ)
	if not file:
		return false
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uv := PackedVector2Array()
	var near := PackedInt32Array()
	var lods := {}
	var sizes := []
	for threshold: float in TIERS:
		var offset := points.size()
		var n := file.get_32()
		var length := file.get_32()
		points.append_array(_read(file,TYPE_PACKED_VECTOR3_ARRAY,n,12))
		normals.append_array(_read(file,TYPE_PACKED_VECTOR3_ARRAY,n,12))
		colours.append_array(_read(file,TYPE_PACKED_COLOR_ARRAY,n,16))
		uv.append_array(_read(file,TYPE_PACKED_VECTOR2_ARRAY,n,8))
		var idx := file.get_buffer(length*4).to_int32_array()
		if file.get_error() != OK or not n or not length or length != idx.size():
			return false
		for j in length:
			idx[j] += offset
		sizes.append(length/3)
		if threshold == .0:
			near = idx
		else:
			lods[threshold] = idx
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = near
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	if mesh.get_surface_count() != 1 or sizes[0]<=sizes[1] or sizes[1]<=sizes[2]:
		return false
	mesh.surface_set_name(0,"Quay")
	mesh.resource_name = "Floating market / "+key
	var path := "res://ready/"+key+".res"
	var uid := ("Egregore/quay/1/"+key).sha256_text().left(15).hex_to_int()
	print(key," faces ",sizes," vertices ",points.size()," ",mesh.get_aabb())
	return ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(path,uid)==OK


func _initialize() -> void:
	var count := 0
	for name in DirAccess.get_files_at("res://raw"):
		if name.ends_with(".bin"):
			if not piece(name.get_basename()):
				push_error("Could not pack "+name)
				quit(1)
				return
			count += 1
	quit(int(count == 0))
