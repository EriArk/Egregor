# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Trusted local Pier 03 streams. Bundle one household per native resource.
const PARTS := ["hob", "pantry", "table", "cover", "feast", "fruit", "leaves", "berry"]


func _read(file: FileAccess, kind: int, count: int, bytes: int) -> Variant:
	var data := PackedByteArray()
	data.resize(8)
	data.encode_u32(0, kind)
	data.encode_u32(4, count)
	data.append_array(file.get_buffer(count * bytes))
	return bytes_to_var(data)


func _model(id: String) -> ArrayMesh:
	var src := FileAccess.open("res://raw/"+id+".bin", FileAccess.READ)
	if not src or src.get_32()!=0x334b4344 or src.get_32()!=1 or src.get_32()!=0:
		return null
	var count := src.get_32()
	var indices := src.get_32()
	if count <= 0 or count > 100000 or indices <= 0:
		return null
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
	data[Mesh.ARRAY_NORMAL] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
	data[Mesh.ARRAY_TEX_UV] = _read(src, TYPE_PACKED_VECTOR2_ARRAY, count, 8)
	data[Mesh.ARRAY_COLOR] = _read(src, TYPE_PACKED_COLOR_ARRAY, count, 16)
	data[Mesh.ARRAY_INDEX] = src.get_buffer(4*indices).to_int32_array()
	if src.get_error() != OK or src.get_position() != src.get_length():
		return null
	var levels := {}
	var counts := PackedInt32Array([indices/3])
	if indices > 6000:
		var importer := ImporterMesh.new()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, data)
		importer.generate_lods(58., 28., [])
		for level in mini(3, importer.get_surface_lod_count(0)):
			var reduced := importer.get_surface_lod_indices(0, level)
			if reduced.size()*6 < indices or reduced.size() > counts[-1]*3:
				break
			levels[.00385*pow(2.38,level)] = reduced
			counts.append(reduced.size()/3)
		data = importer.get_surface_arrays(0)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], levels,
		Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	if mesh.get_surface_count()!=1:
		return null
	mesh.resource_name = "Kettle / "+id
	mesh.resource_scene_unique_id = "Kettle_"+id
	mesh.set_meta("triangles", counts)
	print("WARE ",id," ",count," vertices ",counts," triangles ",mesh.get_aabb())
	return mesh


func _bundle(key: String) -> bool:
	var parts := {}
	for part: String in PARTS:
		var shape := _model(key+"_"+part)
		if not shape:
			printerr("Missing geometry ", key, " ", part)
			return false
		parts[part] = shape
	var asset := Resource.new()
	asset.resource_name = "Place at the table / "+key
	asset.set_meta("parts", parts)
	var path := "res://ready/"+key+".res"
	var uid := ("Egregore/Kettle/1/"+key).sha256_text().left(15).hex_to_int()
	if ResourceSaver.save(asset, path, ResourceSaver.FLAG_COMPRESS) != OK:
		return false
	if ResourceSaver.set_uid(path,uid) != OK:
		return false
	var check := ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	return check and check.get_meta("parts",{}).size() == PARTS.size()


func _initialize() -> void:
	var packed := 0
	for file in DirAccess.get_files_at("res://raw"):
		if file.ends_with("_hob.bin"):
			if not _bundle(file.trim_suffix("_hob.bin")):
				quit(1)
				return
			packed += 1
	print("KETTLE made ", packed, " households")
	quit(int(packed == 0))
