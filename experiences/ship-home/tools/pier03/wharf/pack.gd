# SPDX-License-Identifier: GPL-3.0-or-later
# Tool-only conversion of the modelling streams into native GPU buffers.
extends SceneTree

const MATERIALS := ["Cedar", "Bronze", "Enamel", "Sailcloth", "Opal glass", "Orchard", "Hawser", "Stoneware", "Kiln-fired clay"]
const GROUPS := ["deck", "approach", "gate", "nursery", "cart", "promenade", "packing"]
# The projection threshold in the game selects these index sets independently
# for each surface. Do not collapse the valance or drop the small lanterns.
const STEPS := [4, 5, 3, 2, 2, 3, 5, 4, 4]
const FIRST := [0.024, 0.005, 0.008, 0.012, 0.009, 0.007, 0.006, 0.006, 0.008]
var shadow_positions := PackedVector3Array()
var shadow_indices := PackedInt32Array()

func _read(src: FileAccess, type: int, count: int, stride: int) -> Variant:
	var stream := PackedByteArray()
	stream.resize(8)
	stream.encode_u32(0, type)
	stream.encode_u32(4, count)
	stream.append_array(src.get_buffer(count * stride))
	return bytes_to_var(stream)

func _save(resource: Resource, label: String) -> bool:
	var path := "res://" + label + ".res"
	# Derive stable inventory IDs without touching the project's UID cache.
	var uid := ("Pier03/wharf/" + label).sha256_text().left(15).hex_to_int()
	return (ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS) == OK
		and ResourceSaver.set_uid(path, uid) == OK)

func _shadows(vertices: PackedVector3Array, indices: PackedInt32Array) -> void:
	var shared := {}
	for offset in indices:
		if not shared.has(offset):
			shared[offset] = shadow_positions.size()
			shadow_positions.append(vertices[offset])
		shadow_indices.append(shared[offset])

func _pack(importer: ImporterMesh, label: String) -> bool:
	var sail := []
	if label in ["nursery", "packing"]:
		for i in importer.get_surface_count():
			if importer.get_surface_name(i) == "Sailcloth":
				sail = importer.get_surface_arrays(i)
	importer.generate_lods(55.0, 30.0, [])
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Echo Orchard / " + label
	for i in importer.get_surface_count():
		var title := importer.get_surface_name(i)
		var k := MATERIALS.find(title)
		var woven := k == 3 and not sail.is_empty()
		var surface := sail if woven else importer.get_surface_arrays(i)
		var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
		var shadow := indices
		var levels := {}
		var counts := [indices.size() / 3]
		var steps := 2 if woven else mini(STEPS[k], importer.get_surface_lod_count(i))
		for j in steps:
			var reduced: PackedInt32Array
			if woven:
				var path := "res://%s%d.bin" % [label, 2 << j]
				reduced = FileAccess.get_file_as_bytes(path).to_int32_array()
			else:
				reduced = importer.get_surface_lod_indices(i, j)
			# Very large jumps remove disconnected hardware and plant pots.
			if reduced.size() * 5 < indices.size():
				break
			levels[FIRST[k] * pow(2.25, j)] = reduced
			indices = reduced
			counts.append(reduced.size() / 3)
			if j < 4:
				shadow = reduced
		print(label, " / ", title, "  ", counts)
		_shadows(surface[Mesh.ARRAY_VERTEX], shadow)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface, [], levels, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.surface_set_name(i, title)
	return mesh.get_surface_count() == importer.get_surface_count() and _save(mesh, label)

func _bake() -> bool:
	var src := FileAccess.open("res://pier.bin", FileAccess.READ)
	if not src or src.get_32() != 0x334b4344:
		return false
	var groups: Array[ImporterMesh] = []
	for i in GROUPS.size():
		groups.append(ImporterMesh.new())
	for surface in src.get_32():
		var id := src.get_32()
		var count := src.get_32()
		var indices := src.get_32()
		var geometry := []
		geometry.resize(Mesh.ARRAY_MAX)
		geometry[Mesh.ARRAY_VERTEX] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
		geometry[Mesh.ARRAY_NORMAL] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
		geometry[Mesh.ARRAY_TEX_UV] = _read(src, TYPE_PACKED_VECTOR2_ARRAY, count, 8)
		geometry[Mesh.ARRAY_COLOR] = _read(src, TYPE_PACKED_COLOR_ARRAY, count, 16)
		geometry[Mesh.ARRAY_INDEX] = src.get_buffer(indices * 4).to_int32_array()
		var importer: ImporterMesh = groups[id / MATERIALS.size()]
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, geometry, [], {}, null, MATERIALS[id % MATERIALS.size()])
	for i in GROUPS.size():
		if not _pack(groups[i], GROUPS[i]):
			return false
		if i in [4, 6]:
			if not _caster("shade" if i == 4 else "awning"):
				return false
			shadow_positions.clear()
			shadow_indices.clear()
	var packed := src.get_buffer(src.get_length() - src.get_position())
	var contacts := packed.decompress(2048 * 2048, FileAccess.COMPRESSION_DEFLATE)
	var grain := FileAccess.get_file_as_bytes("res://grain.bin")
	if contacts.size() != 2048 * 2048 or grain.size() != 1024 * 1024 * 4:
		return false
	var atlas := Image.create_from_data(2048, 2048, false, Image.FORMAT_R8, contacts)
	var wood := Image.create_from_data(1024, 1024, false, Image.FORMAT_RGBA8, grain)
	wood.generate_mipmaps()
	return _save(wood, "grain") and _save(atlas, "contacts")

func _caster(label: String) -> bool:
	var shade := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = shadow_positions
	arrays[Mesh.ARRAY_INDEX] = shadow_indices
	shade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	print("Shadow triangles ", shadow_indices.size() / 3)
	return _save(shade, label)

func _initialize() -> void:
	quit(0 if _bake() else 1)
