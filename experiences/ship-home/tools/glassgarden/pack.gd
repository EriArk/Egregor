# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Load the trusted wharf streams into a native, indexed surface per part.
func _stream(src: FileAccess, kind: int, size: int, stride: int) -> Variant:
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_u32(0,kind)
	bytes.encode_u32(4,size)
	bytes.append_array(src.get_buffer(stride*size))
	return bytes_to_var(bytes)


func _pack(key: String) -> bool:
	var src := FileAccess.open("res://raw/"+key+".bin",FileAccess.READ)
	if not src or src.get_32()!=0x334b4344 or src.get_32()!=1 or src.get_32()!=0:
		return false
	var size := src.get_32()
	var count := src.get_32()
	if size<=0 or size>=65536 or count<=0:
		return false
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _stream(src,TYPE_PACKED_VECTOR3_ARRAY,size,12)
	data[Mesh.ARRAY_NORMAL] = _stream(src,TYPE_PACKED_VECTOR3_ARRAY,size,12)
	data[Mesh.ARRAY_TEX_UV] = _stream(src,TYPE_PACKED_VECTOR2_ARRAY,size,8)
	data[Mesh.ARRAY_COLOR] = _stream(src,TYPE_PACKED_COLOR_ARRAY,size,16)
	data[Mesh.ARRAY_INDEX] = src.get_buffer(4*count).to_int32_array()
	if src.get_error()!=OK or src.get_position()!=src.get_length():
		return false
	# The movable glass and the tiny seedlings retain their rolled edges.
	var lods := {}
	var triangles := PackedInt32Array([count/3])
	if count>5400 and not key.ends_with("_glass"):
		var importer := ImporterMesh.new()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,data)
		importer.generate_lods(59.,28.,[])
		var length := .00393 if key=="engine" or key=="bench" else .00276
		for i in mini(3,importer.get_surface_lod_count(0)):
			var idx := importer.get_surface_lod_indices(0,i)
			if idx.size()*5<count or idx.size()>=triangles[-1]*3:
				break
			lods[length*pow(2.46,i)] = idx
			triangles.append(idx.size()/3)
		data = importer.get_surface_arrays(0)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],lods,
		Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	if mesh.get_surface_count()!=1:
		return false
	mesh.resource_name = "Glassgarden / "+key
	mesh.set_meta("triangles",triangles)
	var path := "res://ready/"+key+".res"
	var uid := ("Egregore/FirstShift/Glassgarden/1/"+key).sha256_text().left(15).hex_to_int()
	if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK or ResourceSaver.set_uid(path,uid)!=OK:
		return false
	var check := ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if not check or check.get_surface_count()!=1:
		return false
	print("GLASSGARDEN ",key," ",size," verts ",triangles," ",check.get_aabb())
	return true


func _initialize() -> void:
	var count := 0
	for file: String in DirAccess.get_files_at("res://raw"):
		if file.ends_with(".bin"):
			if not _pack(file.trim_suffix(".bin")):
				printerr("Bad garden mesh ",file)
				quit(1)
				return
			count += 1
	print("GLASSGARDEN made ",count," native castings")
	quit(int(count==0))
