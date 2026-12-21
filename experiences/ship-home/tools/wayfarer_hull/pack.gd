# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://pack.gd"
## Use the same indexed, compressed LOD format as Lantern Station.

func _save(asset: Resource, key: String) -> bool:
	var path := "res://ready/" + key + ".res"
	var uid := ("Wayfarer/01/" + key).sha256_text().left(15).hex_to_int()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	asset.resource_name = "Wayfarer / " + key.get_file()
	if asset is ArrayMesh:
		for i in asset.get_surface_count():
			if asset.surface_get_name(i) != "Crystal":
				asset.surface_set_name(i, "Exterior")
	return (ResourceSaver.save(asset, path, ResourceSaver.FLAG_COMPRESS) == OK
			and ResourceSaver.set_uid(path, uid) == OK)

func _initialize() -> void:
	var source := FileAccess.open("res://boundary.raw", FileAccess.READ)
	var hull := ConcavePolygonShape3D.new()
	hull.backface_collision = true
	hull.set_faces(_read(source, TYPE_PACKED_VECTOR3_ARRAY, source.get_32(), 12))
	var ok := _save(hull, "wayfarer_hull/envelope")
	var pic := Image.create_from_data(1024, 2048, false, Image.FORMAT_RGBA8,
			FileAccess.get_file_as_bytes("res://lit/enamel.raw"))
	pic.generate_mipmaps()
	ok = _save(pic, "wayfarer_hull/enamel") and ok
	for file in DirAccess.get_files_at("res://lit/wayfarer_hull"):
		if file.ends_with(".bin"):
			ok = _asset("wayfarer_hull/" + file.get_basename()) and ok
	quit(0 if ok else 1)
