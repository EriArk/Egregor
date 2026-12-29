# SPDX-License-Identifier: GPL-3.0-or-later
extends "../lantern/pack.gd"
## Use Lantern's native ArrayMesh layout, surface grouping and LOD thresholds.
var reduced := {}


# A whole outpost occupies about 220 m. Preserve legible, connected spars at
# cruise distances. Both resolutions share a single native mesh and draw.
func _skyline(mesh: ArrayMesh, key: String) -> ArrayMesh:
	var data := mesh.surface_get_arrays(0)
	var small: Array = reduced[key.get_file()]
	var offset: int = data[Mesh.ARRAY_VERTEX].size()
	var far_order: PackedInt32Array = small[Mesh.ARRAY_INDEX]
	for i in far_order.size():far_order[i]+=offset
	for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR]:
		var channel = data[slot]
		channel.append_array(small[slot])
		data[slot]=channel
	for slot in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_TANGENT]:data[slot]=null
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{.57:far_order},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	result.surface_set_name(0,"Horizon")
	print(key," skyline ",[data[Mesh.ARRAY_INDEX].size()/3,far_order.size()/3])
	return result



# Retain the plan of every deck tile at all distances. Remove only the
# rolled edges after they become subpixel, keeping the seams and the datum.
func _plates(mesh: ArrayMesh, key: String) -> ArrayMesh:
	var data := mesh.surface_get_arrays(0)
	var xyz: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var flat := PackedInt32Array()
	for i in range(0,order.size(),3):
		if minf(xyz[order[i]].y,minf(xyz[order[i+1]].y,xyz[order[i+2]].y)) > -.001:
			flat.append_array(order.slice(i,i+3))
	assert(not flat.is_empty() and flat.size()<order.size())
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{.023:flat}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	result.surface_set_name(0,"Terminal")
	print(key," retained plating ",[order.size()/3,flat.size()/3])
	return result


func _save(asset: Resource, key: String) -> bool:
	if key.begins_with("cruise/"):
		reduced[key.get_file()]=(asset as ArrayMesh).surface_get_arrays(0)
		return true
	if key.begins_with("distant/"):
		asset=_skyline(asset,key)
	if key.ends_with("/plates"):
		asset=_plates(asset,key)
	asset.resource_name = "Anchorages / " + key
	var path := "res://ready/" + key + ".res"
	var uid := ("Anchorages/01/" + key).sha256_text().left(15).hex_to_int()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return (ResourceSaver.save(asset, path, ResourceSaver.FLAG_COMPRESS) == OK
		and ResourceSaver.set_uid(path, uid) == OK)

func _initialize() -> void:
	var ok := _image("contacts", Vector2i(320,640), Image.FORMAT_RG8, false)
	ok = ok and _image("radiance", Vector2i(256,512), Image.FORMAT_RGB8, true)
	ok = ok and _image("quay/contacts", Vector2i(320,448), Image.FORMAT_RG8, false)
	ok = ok and _image("quay/radiance", Vector2i(256,512), Image.FORMAT_RGB8, true)
	for name in DirAccess.get_files_at("res://lit/cruise"):
		if name.ends_with(".bin"):ok = _asset("cruise/"+name.get_basename()) and ok
	for folder in DirAccess.get_directories_at("res://lit"):
		if folder=="cruise":continue
		for file in DirAccess.get_files_at("res://lit/" + folder):
			if file.ends_with(".bin"):
				ok = _asset(folder + "/" + file.get_basename()) and ok
	quit(0 if ok else 1)
