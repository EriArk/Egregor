# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Pack a single opaque surface per section. The same painted metal, windows,
## shafts and animated carriers share a draw at each projection threshold.
const LEVELS := [0.,.55,2.21]


func _read(src: FileAccess, type: int, count: int, stride: int) -> Variant:
	var stream := PackedByteArray()
	stream.resize(8)
	stream.encode_u32(0,type)
	stream.encode_u32(4,count)
	stream.append_array(src.get_buffer(stride*count))
	return bytes_to_var(stream)


func _pack(key: String, folder: String, destination: String) -> bool:
	var file := FileAccess.open(folder.path_join(key+".bin"),FileAccess.READ)
	if not file: return false
	var pos := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var pivots := PackedVector2Array()
	var near := PackedInt32Array()
	var tiers := {}
	var counts := PackedInt32Array()
	for threshold: float in LEVELS:
		var base := pos.size()
		var size := file.get_32()
		var indices := file.get_32()
		pos.append_array(_read(file,TYPE_PACKED_VECTOR3_ARRAY,size,12))
		normals.append_array(_read(file,TYPE_PACKED_VECTOR3_ARRAY,size,12))
		colours.append_array(_read(file,TYPE_PACKED_COLOR_ARRAY,size,16))
		pivots.append_array(_read(file,TYPE_PACKED_VECTOR2_ARRAY,size,8))
		var faces := file.get_buffer(indices*4).to_int32_array()
		if file.get_error()!=OK or not size or not indices or faces.size()!=indices: return false
		for j in faces.size(): faces[j] += base
		counts.append(indices/3)
		if threshold==0.: near = faces
		else: tiers[threshold] = faces
	var extent: PackedVector3Array = _read(file,TYPE_PACKED_VECTOR3_ARRAY,2,12)
	if file.get_position()!=file.get_length() or extent.size()!=2: return false
	var swept := AABB(extent[0],extent[1]-extent[0]).grow(.09)
	if counts[0]<=counts[1] or counts[1]<=counts[2] or pos.size()>=65536:
		push_error("Invalid Keel levels "+key+" "+str(counts))
		return false
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = pivots
	arrays[Mesh.ARRAY_INDEX] = near
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],tiers,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	if mesh.get_surface_count()!=1: return false
	mesh.resource_name = "Keel / "+key
	mesh.resource_scene_unique_id = "Keel_"+key
	mesh.surface_set_name(0,"Foundry")
	mesh.set_meta(&"swept",swept)
	var path := destination.path_join(key+".res")
	var uid := ("Egregore/keel/1/"+key).sha256_text().left(15).hex_to_int()
	print("KEEL ",key," tris=",counts," vertices=",pos.size()," sweep=",swept)
	return (ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)==OK
		and ResourceSaver.set_uid(path,uid)==OK)


func _initialize() -> void:
	var inputs := OS.get_environment("KEEL_RAW")
	var destination := OS.get_environment("KEEL_BAKE")
	var keys := OS.get_cmdline_user_args()
	if inputs.is_empty() or destination.is_empty():
		quit(1)
		return
	if keys.is_empty():
		for file in DirAccess.get_files_at(inputs):
			if file.ends_with(".bin"): keys.append(file.get_basename())
	var ok := not keys.is_empty()
	for key in keys:
		if not key.is_valid_identifier() or not _pack(key,inputs,destination):
			push_error("Could not bake "+key)
			ok = false
			break
	quit(int(not ok))
