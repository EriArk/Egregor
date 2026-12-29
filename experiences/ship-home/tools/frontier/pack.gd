# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Convert trusted local forge streams to a single draw per moving component.
## Run outside the game. No editor scan, import sidecars or external resources.

func _read(file: FileAccess, kind: int, count: int, bytes: int) -> Variant:
	var data := PackedByteArray()
	data.resize(8)
	data.encode_u32(0, kind)
	data.encode_u32(4, count)
	data.append_array(file.get_buffer(count * bytes))
	return bytes_to_var(data)

func _save(piece: Resource, key: String) -> bool:
	var path := "res://ready/" + key + ".res"
	var uid := ("Frontier/01/" + key).sha256_text().left(15).hex_to_int()
	return ResourceSaver.save(piece, path, ResourceSaver.FLAG_COMPRESS) == OK and ResourceSaver.set_uid(path, uid) == OK

func _mesh(key: String) -> bool:
	var stream := FileAccess.open("res://raw/" + key + ".bin", FileAccess.READ)
	if not stream or stream.get_32() != 0x334b4344 or stream.get_32() != 1 or stream.get_32() != 0:
		return false
	var count := stream.get_32()
	var indices := stream.get_32()
	var geometry := []
	geometry.resize(Mesh.ARRAY_MAX)
	geometry[Mesh.ARRAY_VERTEX] = _read(stream, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
	geometry[Mesh.ARRAY_NORMAL] = _read(stream, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
	geometry[Mesh.ARRAY_TEX_UV] = _read(stream, TYPE_PACKED_VECTOR2_ARRAY, count, 8)
	geometry[Mesh.ARRAY_COLOR] = _read(stream, TYPE_PACKED_COLOR_ARRAY, count, 16)
	geometry[Mesh.ARRAY_INDEX] = stream.get_buffer(indices * 4).to_int32_array()
	if stream.get_error() != OK or not indices or stream.get_position() != stream.get_length():
		return false
	var source := ImporterMesh.new()
	source.add_surface(Mesh.PRIMITIVE_TRIANGLES, geometry)
	source.generate_lods(55., 30., [])
	var levels := {}
	var counts := [indices / 3]
	for i in mini(5, source.get_surface_lod_count(0)):
		var reduced := source.get_surface_lod_indices(0, i)
		if reduced.size() * 5 < indices:
			break
		levels[.012 * pow(2.35, i)] = reduced
		indices = reduced.size()
		counts.append(indices / 3)
	var baked := source.get_surface_arrays(0)
	preload("silhouette.gd").trim(baked[Mesh.ARRAY_VERTEX], baked[Mesh.ARRAY_INDEX], levels)
	counts.resize(levels.size()+1)
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Frontier / " + key
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, baked, [], levels, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	print(key, " triangles ", counts, " ", mesh.get_aabb())
	return _save(mesh, key)

func _initialize() -> void:
	var mask := FileAccess.get_file_as_bytes("res://raw/shade.raw")
	var image := Image.create_from_data(440, 360, false, Image.FORMAT_RGB8, mask)
	var ok := image != null and _save(image, "shade")
	for file in DirAccess.get_files_at("res://raw"):
		if file.ends_with(".bin"):
			ok = _mesh(file.get_basename()) and ok
	quit(0 if ok else 1)
