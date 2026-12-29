# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## Standard Lantern projection LODs for the shelter. Keep the precise
## registration of each drive tooth, letter and hinge on the local dial.

func _save(asset: Resource, key: String) -> bool:
	asset.resource_name = "Station / "+key
	var path := "res://ready/"+key+".res"
	var uid := ("Egregore/platform_station/1/"+key).sha256_text().left(15).hex_to_int()
	return ResourceSaver.save(asset,path,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(path,uid)==OK


func _drive(key: String) -> bool:
	var src := FileAccess.open("res://lit/"+key+".bin",FileAccess.READ)
	if not src or src.get_32()!=0x4c414e54 or src.get_32()!=1 or src.get_32()!=0:
		return false
	var count := src.get_32()
	var indices := src.get_32()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
	data[Mesh.ARRAY_NORMAL] = _read(src, TYPE_PACKED_VECTOR3_ARRAY, count, 12)
	data[Mesh.ARRAY_TEX_UV] = _read(src, TYPE_PACKED_VECTOR2_ARRAY, count, 8)
	data[Mesh.ARRAY_COLOR] = _read(src, TYPE_PACKED_COLOR_ARRAY, count, 16)
	data[Mesh.ARRAY_TEX_UV2] = _read(src, TYPE_PACKED_VECTOR2_ARRAY, count, 8)
	data[Mesh.ARRAY_INDEX] = src.get_buffer(indices*4).to_int32_array()
	if not indices or not count or src.get_error()!=OK:
		return false
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mesh.surface_set_name(0,"Wheels and tickets")
	return mesh.get_surface_count()==1 and _save(mesh,key)


func _initialize() -> void:
	var ok := true
	for name in DirAccess.get_files_at("res://lit"):
		if not name.ends_with(".bin"):
			continue
		var key := name.get_basename()
		if key.ends_with("_drive"):
			ok = _drive(key) and ok
		else:
			ok = _asset(key) and ok
	quit(int(not ok))
