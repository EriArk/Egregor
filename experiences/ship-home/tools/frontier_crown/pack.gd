# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## One opaque draw, three authored index sets. The two outer tiers retain the
## same shafts and openings, even viewed edge-on from the passenger line.
const LEVELS := [0., .68, 2.65]


func _pack(key: String) -> bool:
	var file := FileAccess.open("res://raw/"+key+".bin", FileAccess.READ)
	if not file:
		return false
	var pos := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var shafts := PackedVector2Array()
	var order := PackedInt32Array()
	var tiers := {}
	var counts := []
	for threshold: float in LEVELS:
		var base := pos.size()
		var size := file.get_32()
		var indices := file.get_32()
		pos.append_array(_read(file, TYPE_PACKED_VECTOR3_ARRAY, size, 12))
		normals.append_array(_read(file, TYPE_PACKED_VECTOR3_ARRAY, size, 12))
		colours.append_array(_read(file, TYPE_PACKED_COLOR_ARRAY, size, 16))
		shafts.append_array(_read(file, TYPE_PACKED_VECTOR2_ARRAY, size, 8))
		var faces := file.get_buffer(indices*4).to_int32_array()
		if file.get_error()!=OK or not size or not indices or faces.size()!=indices:
			return false
		for j in faces.size():
			faces[j] += base
		counts.append(indices/3)
		if threshold == 0.:
			order = faces
		else:
			tiers[threshold] = faces
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = pos
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colours
	data[Mesh.ARRAY_TEX_UV] = shafts
	data[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],tiers,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	if mesh.get_surface_count()!=1 or counts[0]<=counts[1] or counts[1]<=counts[2]:
		push_error("Invalid tiers "+key+str(counts))
		return false
	mesh.resource_name = "Crown / " + key
	mesh.surface_set_name(0, "Lantern")
	print(key," triangles=",counts," vertices=",pos.size()," ",mesh.get_aabb())
	var path := "res://ready/" + key + ".res"
	var uid := ("Egregore/crown/1/"+key).sha256_text().left(15).hex_to_int()
	return ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(path,uid)==OK


func _initialize() -> void:
	var ok := false
	for path in DirAccess.get_files_at("res://raw"):
		if path.ends_with(".bin"):
			ok = _pack(path.get_basename())
			if not ok:
				break
	quit(int(not ok))
