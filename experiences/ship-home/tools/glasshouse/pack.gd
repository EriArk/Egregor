# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## Convert the author-selected silhouette tiers to native index buffers.
const TIERS := [.0, .48, 1.57]

func _piece(key: String) -> bool:
	var stream := FileAccess.open("res://raw/" + key + ".bin", FileAccess.READ)
	if not stream:
		return false
	var xyz := PackedVector3Array()
	var directions := PackedVector3Array()
	var dye := PackedColorArray()
	var pivots := PackedVector2Array()
	var order := PackedInt32Array()
	var levels := {}
	var counts := []
	for threshold: float in TIERS:
		var base := xyz.size()
		var size := stream.get_32()
		var length := stream.get_32()
		xyz.append_array(_read(stream, TYPE_PACKED_VECTOR3_ARRAY, size, 12))
		directions.append_array(_read(stream, TYPE_PACKED_VECTOR3_ARRAY, size, 12))
		dye.append_array(_read(stream, TYPE_PACKED_COLOR_ARRAY, size, 16))
		pivots.append_array(_read(stream, TYPE_PACKED_VECTOR2_ARRAY, size, 8))
		var faces := stream.get_buffer(length * 4).to_int32_array()
		if stream.get_error() != OK or size == 0 or length == 0 or faces.size() != length:
			return false
		for i in faces.size():
			faces[i] += base
		counts.append(faces.size()/3)
		if threshold > 0.:
			levels[threshold] = faces
		else:
			order = faces
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = xyz
	data[Mesh.ARRAY_NORMAL] = directions
	data[Mesh.ARRAY_COLOR] = dye
	data[Mesh.ARRAY_TEX_UV] = pivots
	data[Mesh.ARRAY_INDEX] = order
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], levels, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	if out.get_surface_count() != 1 or counts[0] <= counts[1] or counts[1] <= counts[2]:
		push_error("Incomplete tiers " + key + str(counts))
		return false
	out.resource_name = "Sky garden / " + key
	out.surface_set_name(0,"Greenhouse" if not key.ends_with("_glass") else "Glazing")
	print(key," triangles ",counts," vertices ",xyz.size()," ",out.get_aabb())
	var path := "res://ready/" + key + ".res"
	var uid := ("Egregore/glasshouse/1/" + key).sha256_text().left(15).hex_to_int()
	return ResourceSaver.save(out,path,ResourceSaver.FLAG_COMPRESS) == OK and ResourceSaver.set_uid(path,uid) == OK


func _initialize() -> void:
	var done := 0
	for file in DirAccess.get_files_at("res://raw"):
		if file.ends_with(".bin"):
			if not _piece(file.get_basename()):
				quit(1)
				return
			done += 1
	quit(int(not done))
