# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## Preserve each axle during reduction. Welding unrelated moving groups at
## a shared pin would pull triangles apart when the jib left the ship.

const STEPS := [.016, .038, .091, .219, .525]


func _piece(key: String) -> bool:
	var src := FileAccess.open("res://raw/"+key+".bin", FileAccess.READ)
	if not src or src.get_32() != 0x334b4344:
		return false
	var count := src.get_32()
	if count != (16 if key == "derrick" else 1):
		return false
	var xyz := PackedVector3Array()
	var normal := PackedVector3Array()
	var ink := PackedColorArray()
	var uv := PackedVector2Array()
	var drive := PackedVector2Array()
	var levels: Array[PackedInt32Array] = []
	for n in STEPS.size() + 1:
		levels.append(PackedInt32Array())
	for group in count:
		if src.get_32() != group:
			return false
		var size := src.get_32()
		var indices := src.get_32()
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, size, 12)
		data[Mesh.ARRAY_NORMAL] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, size, 12)
		data[Mesh.ARRAY_TEX_UV] = _read(src, TYPE_PACKED_VECTOR2_ARRAY, size, 8)
		data[Mesh.ARRAY_COLOR] = _read(src, TYPE_PACKED_COLOR_ARRAY, size, 16)
		data[Mesh.ARRAY_INDEX] = src.get_buffer(indices*4).to_int32_array()
		if not indices or src.get_error() != OK:
			return false
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, data)
		# Keep both rope tangents and the pointer even on the far tier.
		if indices > 600 and group != 4:
			im.generate_lods(55., 30., [])
		var part := im.get_surface_arrays(0)
		var base := xyz.size()
		xyz.append_array(part[Mesh.ARRAY_VERTEX])
		normal.append_array(part[Mesh.ARRAY_NORMAL])
		ink.append_array(part[Mesh.ARRAY_COLOR])
		uv.append_array(part[Mesh.ARRAY_TEX_UV])
		for i in range(base, xyz.size()):
			drive.append(Vector2(group, uv[i].x if group == 4 else 0.))
		var order: PackedInt32Array = part[Mesh.ARRAY_INDEX]
		for n in levels.size():
			if n > 0 and n <= im.get_surface_lod_count(0):
				var reduced := im.get_surface_lod_indices(0, n-1)
				if reduced.size() >= maxi(84, order.size() / 5):
					order = reduced
			var shifted := order.duplicate()
			for i in shifted.size():
				shifted[i] += base
			levels[n].append_array(shifted)
	if src.get_position() != src.get_length():
		return false
	var combined := []
	combined.resize(Mesh.ARRAY_MAX)
	combined[Mesh.ARRAY_VERTEX] = xyz
	combined[Mesh.ARRAY_NORMAL] = normal
	combined[Mesh.ARRAY_COLOR] = ink
	combined[Mesh.ARRAY_TEX_UV] = uv
	combined[Mesh.ARRAY_TEX_UV2] = drive
	combined[Mesh.ARRAY_INDEX] = levels[0]
	var lod := {}
	var totals := [levels[0].size() / 3]
	for i in STEPS.size():
		if levels[i+1].size() < levels[i].size():
			lod[STEPS[i]] = levels[i+1]
			totals.append(levels[i+1].size() / 3)
	var result := ArrayMesh.new()
	result.resource_name = "Cargo winch / "+key
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, combined, [], lod, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	var dest := "res://ready/"+key+".res"
	var uid := ("Egregore/cargowinch/1/"+key).sha256_text().left(15).hex_to_int()
	print(key, " vertices=", xyz.size(), " triangles=", totals, " bounds=", result.get_aabb())
	return result.get_surface_count() == 1 and ResourceSaver.save(result, dest, ResourceSaver.FLAG_COMPRESS) == OK and ResourceSaver.set_uid(dest,uid) == OK


func _initialize() -> void:
	var ok := true
	for file in DirAccess.get_files_at("res://raw"):
		if file.ends_with(".bin"):
			ok = _piece(file.get_basename()) and ok
	quit(int(not ok))
