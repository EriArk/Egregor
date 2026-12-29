# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## Keep the physical liner independent of rendering tiers. A mesh carries
## the stops that belong to it, even when the address changes its socket.


func _save(asset: Resource, key: String) -> bool:
	if asset is ArrayMesh:
		var path := "res://raw/"+key+".json"
		var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not plan.has("blocks"):
			return false
		for field in ["blocks","lamps"]:
			if not plan[field].is_empty():
				asset.set_meta(field,PackedFloat32Array(plan[field]))
		if plan.has("pivot"):
			asset.set_meta("pivot",float(plan.pivot))
		if not plan.liner.is_empty():
			var visor := ConcavePolygonShape3D.new()
			visor.backface_collision = true
			var points := PackedVector3Array()
			var coords := PackedFloat32Array(plan.liner)
			for i in range(0,coords.size(),3):
				points.push_back(Vector3(coords[i],coords[i+1],coords[i+2]))
			visor.set_faces(points)
			asset.set_meta("liner",visor)
	asset.resource_name = "Winter garden / "+key
	var dest := "res://ready/"+key+".res"
	var uid := ("Egregore/Conservatory/v1/"+key).sha256_text().left(15).hex_to_int()
	return (ResourceSaver.save(asset,dest,ResourceSaver.FLAG_COMPRESS)==OK
		and ResourceSaver.set_uid(dest,uid)==OK)


func _shades(sources: PackedStringArray) -> bool:
	# The eight-cell atlas adds one sampler to the floor. Store its
	# actual index so the source names can remain the socket keys.
	if sources.size()!=7:
		return false
	var img := Image.create_empty(512,256,false,Image.FORMAT_RG8)
	img.fill(Color.WHITE)
	var beds := PackedStringArray()
	sources.sort()
	for i in sources.size():
		var data := FileAccess.get_file_as_bytes("res://lit/"+sources[i])
		if data.size()!=128*128*2:
			return false
		var tile := Image.create_from_data(128,128,false,Image.FORMAT_RG8,data)
		img.blit_rect(tile,Rect2i(0,0,128,128),Vector2i(i%4,i/4)*128)
		beds.append(sources[i].trim_prefix("bed_").trim_suffix("_shade.raw"))
	img.set_meta("beds",beds)
	img.generate_mipmaps()
	return _save(img,"specimens")


func _initialize() -> void:
	var ok := true
	var tiles := PackedStringArray()
	for stream in DirAccess.get_files_at("res://lit"):
		if stream.ends_with(".bin"):
			ok = _asset(stream.get_basename()) and ok
		elif stream.ends_with("_shade.raw"):
			tiles.append(stream)
		elif stream.ends_with("_sky.raw"):
			ok = _image(stream.get_basename(),Vector2i(256,128),Image.FORMAT_RGB8,true) and ok
		elif stream.ends_with("_light.raw"):
			ok = _image(stream.get_basename(),Vector2i(384,256),Image.FORMAT_RGBA8,false) and ok
	if not tiles.is_empty():
		ok = _shades(tiles) and ok
	quit(int(not ok))
