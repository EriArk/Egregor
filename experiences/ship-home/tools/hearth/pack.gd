# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## Keep the Lantern attribute layout and surface reduction, including on GLES.

func _save(asset: Resource, key: String) -> bool:
	var path := "res://ready/" + key + ".res"
	var uid := ("Egregore/hearth/01/" + key).sha256_text().left(15).hex_to_int()
	asset.resource_name = "Supper / " + key
	if asset is ArrayMesh:
		if asset.get_surface_count() != 1:
			return false
		asset.surface_set_name(0, "Hearth")
	return (ResourceSaver.save(asset, path, ResourceSaver.FLAG_COMPRESS) == OK
		and ResourceSaver.set_uid(path, uid) == OK)


func _initialize() -> void:
	var ok := true
	var done := 0
	for file in DirAccess.get_files_at("res://lit"):
		if file.ends_with(".bin"):
			ok = _asset(file.get_basename()) and ok
			done += 1
		elif file == "parquet.raw":
			ok = _image("parquet", Vector2i(288,320), Image.FORMAT_RGB8, false) and ok
			done += 1
		elif file == "wool.raw":
			ok = _image("wool", Vector2i(160,960), Image.FORMAT_RGB8, true) and ok
			done += 1
	for key: String in ["scripts/hearth/room.gd", "scripts/hearth/hull.gd", "shaders/hearth/amber.gdshader"]:
		var uid := ("Egregore/" + key).sha256_text().left(15).hex_to_int()
		var sidecar := FileAccess.open("res://" + key.get_file() + ".uid", FileAccess.WRITE)
		sidecar.store_line(ResourceUID.id_to_text(uid))
	print("Hearth native assets ", done, " complete ", ok)
	quit(int(not ok or done == 0))
