# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Only the trusted, locally generated streams in this scratch project.

func _read(file: FileAccess, kind: int, count: int, bytes: int) -> Variant:
	var data := PackedByteArray()
	data.resize(8)
	data.encode_u32(0, kind)
	data.encode_u32(4, count)
	data.append_array(file.get_buffer(count * bytes))
	return bytes_to_var(data)


func _bake(key: String) -> bool:
	var stream := FileAccess.open("res://raw/" + key + ".bin", FileAccess.READ)
	if not stream or stream.get_32() != 0x43484f31:
		return false
	var bones := stream.get_32()
	var count := stream.get_32()
	var counts := Vector3i(stream.get_32(), stream.get_32(), stream.get_32())
	if bones != 25 or count > 30000 or count < 1 or counts.x < counts.y or counts.y < counts.z:
		return false
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Conches / " + key
	mesh.set_meta("pivots", _read(stream, TYPE_PACKED_VECTOR3_ARRAY, bones, 12))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _read(stream, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
	arrays[Mesh.ARRAY_NORMAL] = _read(stream, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
	arrays[Mesh.ARRAY_TEX_UV] = _read(stream, TYPE_PACKED_VECTOR2_ARRAY, count, 8)
	arrays[Mesh.ARRAY_COLOR] = _read(stream, TYPE_PACKED_COLOR_ARRAY, count, 16)
	arrays[Mesh.ARRAY_BONES] = stream.get_buffer(count * 16).to_int32_array()
	arrays[Mesh.ARRAY_WEIGHTS] = stream.get_buffer(count * 16).to_float32_array()
	arrays[Mesh.ARRAY_INDEX] = stream.get_buffer(counts.x * 4).to_int32_array()
	var mid := stream.get_buffer(counts.y * 4).to_int32_array()
	var low := stream.get_buffer(counts.z * 4).to_int32_array()
	if stream.get_error() != OK or stream.get_position() != stream.get_length():
		return false
	for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		if not normal.is_normalized():
			printerr("Invalid normal ", key, " ", normal)
			return false
	# Leave positions in model space through the GL skinning pass. Normalized
	# per-axis vertex compression displaces the eye and feeler pivots on GLES.
	# The .res stream itself is still losslessly compressed below.
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {
		.0026: mid, .0071: low
	})
	if mesh.get_surface_count() != 1:
		return false
	mesh.set_meta("triangles", counts / 3)
	var path := "res://ready/" + key + ".res"
	var uid := ("Egregore/Conches/1/" + key).sha256_text().left(15).hex_to_int()
	print("CONCH ", key, " vertices ", count, " triangles ", counts / 3, " ", mesh.get_aabb())
	return ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) == OK and ResourceSaver.set_uid(path, uid) == OK


func _initialize() -> void:
	var failed := false
	for file in DirAccess.get_files_at("res://raw"):
		if file.ends_with(".bin") and not _bake(file.get_basename()):
			printerr("Failed to pack ", file)
			failed = true
	quit(int(failed))
