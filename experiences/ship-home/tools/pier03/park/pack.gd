# SPDX-License-Identifier: GPL-3.0-or-later
## Tool-only assembly of the three authored levels and their material tags.
extends SceneTree

func _read(src: FileAccess, type: int, count: int, stride: int) -> Variant:
	var stream := PackedByteArray()
	stream.resize(8)
	stream.encode_u32(0, type)
	stream.encode_u32(4, count)
	stream.append_array(src.get_buffer(count * stride))
	return bytes_to_var(stream)

# Only two levels of the silhouette need to reach the repeated shadow passes.
# Exclude colour, UVs and normals, and share all coincident points at seams.
func _silhouette(surface: Array, levels: Dictionary, first: float) -> ArrayMesh:
	var shadow := ArrayMesh.new()
	var attributes := []
	attributes.resize(Mesh.ARRAY_MAX)
	var index := {}
	var points := PackedVector3Array()
	var source: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var reduced := {}
	for step: float in levels:
		var triangles := PackedInt32Array()
		for offset in levels[step]:
			var p := source[offset]
			if not index.has(p):
				index[p] = points.size()
				points.append(p)
			triangles.append(index[p])
		if step == first:
			attributes[Mesh.ARRAY_INDEX] = triangles
		else:
			reduced[step * .64] = triangles
	attributes[Mesh.ARRAY_VERTEX] = points
	shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, attributes, [], reduced)
	return shadow

func _bake() -> bool:
	var src := FileAccess.open("res://park.bin", FileAccess.READ)
	var manifest := FileAccess.open("res://levels.txt", FileAccess.READ)
	if not src or not manifest or src.get_32() != 0x334b4344:
		return false
	for id in src.get_32():
		if src.get_32() != id:
			return false
		var entry := manifest.get_line().split(" ")
		var label := entry[0]
		var count := src.get_32()
		var indices := src.get_32()
		var geometry := []
		geometry.resize(Mesh.ARRAY_MAX)
		geometry[Mesh.ARRAY_VERTEX] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
		geometry[Mesh.ARRAY_NORMAL] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
		geometry[Mesh.ARRAY_TEX_UV] = _read(src, TYPE_PACKED_VECTOR2_ARRAY, count, 8)
		geometry[Mesh.ARRAY_COLOR] = _read(src, TYPE_PACKED_COLOR_ARRAY, count, 16)
		var counts := [int(entry[1]), int(entry[2]), int(entry[3])]
		if counts[0] + counts[1] + counts[2] != indices:
			return false
		geometry[Mesh.ARRAY_INDEX] = src.get_buffer(counts[0] * 4).to_int32_array()
		var first := .009
		if label in ["linen", "cupola"]:
			first = .017
		var levels := {}
		levels[first] = src.get_buffer(counts[1] * 4).to_int32_array()
		levels[first * 3.6] = src.get_buffer(counts[2] * 4).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.resource_name = "Echo Orchard / " + label
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, geometry, [], levels, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.shadow_mesh = _silhouette(geometry, levels, first)
		var path := "res://" + label + ".res"
		var uid := ("Pier03/park/" + label).sha256_text().left(15).hex_to_int()
		if (mesh.get_surface_count() != 1
			or ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) != OK
			or ResourceSaver.set_uid(path, uid) != OK):
			return false
	return true

func _initialize() -> void:
	quit(0 if _bake() else 1)
