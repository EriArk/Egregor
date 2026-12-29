# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## The original entrance, compass window and three pendants are disconnected
## islands in the mill stock. Keep their own UV2 lamp spill and visibility
## as well as the geometry. The new recesses replace the plaster around them.

func _save(asset: Resource, key: String) -> bool:
	asset.resource_name = "Workshop / "+key
	var path := "res://ready/"+key+".res"
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var uid := ("Egregore/roofcraft/1/"+key).sha256_text().left(15).hex_to_int()
	return ResourceSaver.save(asset,path,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(path,uid)==OK


func _keep(p: Vector3, ceiling: bool) -> bool:
	if ceiling:
		return (absf(p.z+1.51)<.254 and absf(p.x)<1.38) or (absf(p.z-1.164)<.376 and absf(p.x)<.38)
	return p.z>0. or (absf(p.x)<1.19 and p.y>.9 and p.y<3.27 and p.z< -3.84)


func _fixtures() -> bool:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uv := PackedVector2Array()
	var energy := PackedVector2Array()
	var indices := PackedInt32Array()
	for label in ["endcaps","ceiling"]:
		var part := load("res://stock/"+label+".res") as ArrayMesh
		for surface in part.get_surface_count():
			var src := part.surface_get_arrays(surface)
			var points: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
			var faces: PackedInt32Array = src[Mesh.ARRAY_INDEX]
			var remap := {}
			for i in range(0,faces.size(),3):
				var inside := true
				for j in 3:
					if not _keep(points[faces[i+j]],label=="ceiling"):
						inside = false
						break
				if not inside:
					continue
				for j in 3:
					var k := faces[i+j]
					if not remap.has(k):
						remap[k] = positions.size()
						positions.append(points[k])
						normals.append(src[Mesh.ARRAY_NORMAL][k])
						colours.append(src[Mesh.ARRAY_COLOR][k])
						uv.append(src[Mesh.ARRAY_TEX_UV][k])
						energy.append(src[Mesh.ARRAY_TEX_UV2][k])
					indices.append(remap[k])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = positions
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = energy
	data[Mesh.ARRAY_COLOR] = colours
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	print("fixtures/mill ",indices.size()/3," triangles")
	return indices.size()>9000 and mesh.get_surface_count()==1 and _save(mesh,"fixtures/mill")


func _initialize() -> void:
	var ok := _fixtures()
	for dir in DirAccess.get_directories_at("res://lit"):
		for file in DirAccess.get_files_at("res://lit/"+dir):
			if file.ends_with(".bin"):
				ok = _asset(dir+"/"+file.get_basename()) and ok
	quit(int(not ok))
