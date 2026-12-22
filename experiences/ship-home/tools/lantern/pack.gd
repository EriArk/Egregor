# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Offline only. Store the art as native meshes with projection-selected LODs.
## Input streams are local files from foundry.py, after light baking.

func _read(src: FileAccess, type: int, count: int, stride: int) -> Variant:
	var stream := PackedByteArray()
	stream.resize(8)
	stream.encode_u32(0, type)
	stream.encode_u32(4, count)
	stream.append_array(src.get_buffer(count * stride))
	return bytes_to_var(stream)

func _save(asset: Resource, key: String) -> bool:
	var path := "res://ready/" + key + ".res"
	var uid := ("Lantern/01/" + key).sha256_text().left(15).hex_to_int()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return (ResourceSaver.save(asset, path, ResourceSaver.FLAG_COMPRESS) == OK
		and ResourceSaver.set_uid(path, uid) == OK)

func _asset(key: String) -> bool:
	var src := FileAccess.open("res://lit/" + key + ".bin", FileAccess.READ)
	if not src or src.get_32() != 0x4c414e54:
		return false
	var im := ImporterMesh.new()
	for slot in src.get_32():
		var glass := src.get_32() == 9
		var count := src.get_32()
		var indices := src.get_32()
		var geometry := []
		geometry.resize(Mesh.ARRAY_MAX)
		geometry[Mesh.ARRAY_VERTEX] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
		geometry[Mesh.ARRAY_NORMAL] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
		geometry[Mesh.ARRAY_TEX_UV] = _read(src, TYPE_PACKED_VECTOR2_ARRAY, count, 8)
		geometry[Mesh.ARRAY_COLOR] = _read(src, TYPE_PACKED_COLOR_ARRAY, count, 16)
		geometry[Mesh.ARRAY_TEX_UV2] = _read(src, TYPE_PACKED_VECTOR2_ARRAY, count, 8)
		geometry[Mesh.ARRAY_INDEX] = src.get_buffer(indices * 4).to_int32_array()
		if not indices or not count or src.get_error() != OK:
			return false
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, geometry, [], {}, null, "Crystal" if glass else "Terminal")
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Lantern / " + key
	im.generate_lods(55.0, 30.0, [])
	for i in im.get_surface_count():
		var surface := im.get_surface_arrays(i)
		var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
		var lod := {}
		var counts := [indices.size() / 3]
		for j in mini(7, im.get_surface_lod_count(i)):
			var reduced := im.get_surface_lod_indices(i, j)
			if reduced.size() * 6 < indices.size():
				break
			var first := .024 if key.begins_with("outer/") or key.begins_with("west/") else .013
			lod[first * pow(2.20, j)] = reduced
			indices = reduced
			counts.append(reduced.size() / 3)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface, [], lod, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.surface_set_name(i, im.get_surface_name(i))
		print(key, " ", im.get_surface_name(i), " ", counts)
	return _save(mesh, key)

func _image(key: String, size: Vector2i, format: Image.Format, mips: bool) -> bool:
	var raw := FileAccess.get_file_as_bytes("res://lit/"+key+".raw")
	var pic := Image.create_from_data(size.x, size.y, false, format, raw)
	if not pic or pic.is_empty():
		return false
	if mips:
		pic.generate_mipmaps()
	return _save(pic, key)

func _initialize() -> void:
	var ok := _image("contacts", Vector2i(2048, 2048), Image.FORMAT_RG8, false)
	ok = ok and _image("radiance", Vector2i(512, 1792), Image.FORMAT_RGB8, true)
	for folder in DirAccess.get_directories_at("res://lit"):
		for file in DirAccess.get_files_at("res://lit/" + folder):
			if file.ends_with(".bin"):
				ok = _asset(folder + "/" + file.get_basename()) and ok
	quit(0 if ok else 1)
