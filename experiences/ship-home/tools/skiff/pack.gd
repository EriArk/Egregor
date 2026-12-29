# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Convert the original Pier 03 vertex streams to one surface per casting.
func _array(src: FileAccess, code: int, count: int, stride: int) -> Variant:
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_u32(0,code)
	bytes.encode_u32(4,count)
	bytes.append_array(src.get_buffer(stride*count))
	return bytes_to_var(bytes)


# Keep the actual receiving pads at every viewing distance. The softer
# bevel behind each pad shares the same tag and must stay watertight.
func _keep_faces(level: PackedInt32Array, arrays: Array) -> PackedInt32Array:
	var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var merged := PackedInt32Array()
	for detail in [false,true]:
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if detail else level
		for i in range(0,indices.size(),3):
			var pad := (roundi(paint[indices[i]].a*255.)&15)==12
			if pad==detail:
				merged.append(indices[i])
				merged.append(indices[i+1])
				merged.append(indices[i+2])
	return merged


func _save(key: String) -> bool:
	var src := FileAccess.open("res://raw/"+key+".bin",FileAccess.READ)
	if not src or src.get_32()!=0x334b4344 or src.get_32()!=1 or src.get_32()!=0:
		return false
	var count := src.get_32()
	var indices := src.get_32()
	if count<=0 or count>=65536 or indices<=0:
		return false
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _array(src, TYPE_PACKED_VECTOR3_ARRAY,count,12)
	arrays[Mesh.ARRAY_NORMAL] = _array(src, TYPE_PACKED_VECTOR3_ARRAY,count,12)
	arrays[Mesh.ARRAY_TEX_UV] = _array(src, TYPE_PACKED_VECTOR2_ARRAY,count,8)
	arrays[Mesh.ARRAY_COLOR] = _array(src, TYPE_PACKED_COLOR_ARRAY,count,16)
	arrays[Mesh.ARRAY_INDEX] = src.get_buffer(4*indices).to_int32_array()
	if src.get_error()!=OK or src.get_position()!=src.get_length():
		return false
	var levels := {}
	var stats := PackedInt32Array([indices/3])
	if indices>3400 and not key.ends_with("_glass"):
		var importer := ImporterMesh.new()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays)
		importer.generate_lods(59.,28.,[])
		arrays = importer.get_surface_arrays(0)
		var target := .016 if key in ["cinder","prism","sounding","airlocks"] else .009
		for i in mini(4,importer.get_surface_lod_count(0)):
			var level := importer.get_surface_lod_indices(0,i)
			if key=="airlocks":
				level = _keep_faces(level,arrays)
			if level.size()*9<indices or level.size()>=stats[-1]*3:
				break
			levels[target*pow(2.43,i)] = level
			stats.append(level.size()/3)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],levels,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	if mesh.get_surface_count()!=1:
		return false
	mesh.resource_name = "Skyharbour / "+key
	mesh.set_meta("triangles",stats)
	var path := "res://ready/"+key+".res"
	var uid := ("Egregore/Skyharbour/Skiff/1/"+key).sha256_text().left(15).hex_to_int()
	if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK or ResourceSaver.set_uid(path,uid)!=OK:
		return false
	var check := ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if not check or check.get_surface_count()!=1:
		return false
	print("SKIFF ", key, " ",count," vertices ",stats," ",check.get_aabb())
	return true


func _initialize() -> void:
	var count := 0
	for file: String in DirAccess.get_files_at("res://raw"):
		if file.ends_with(".bin"):
			if not _save(file.trim_suffix(".bin")):
				printerr("Skiff pack failed ",file)
				quit(1)
				return
			count += 1
	print("SKIFF made ", count, " castings")
	quit(int(count==0))
