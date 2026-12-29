# SPDX-License-Identifier: GPL-3.0-or-later
extends "../lantern/pack.gd"
## Use Lantern’s packed vertex formats and projection-selected LODs.

func _save(asset: Resource, key: String) -> bool:
	if key.begins_with("work/"):
		var data := FileAccess.get_file_as_bytes("res://lit/bench-"+key.get_file()+".raw")
		var wear := Image.create_from_data(256,160,false,Image.FORMAT_L8,data)
		if not wear or wear.is_empty():
			return false
		wear.resource_scene_unique_id = "Image_worktop"
		asset.set_meta("contacts", wear)
	if key.begins_with("drive/"):
		var pivots: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pivots.json"))
		var p: Array = pivots[key.get_file()]
		asset.set_meta("pivot", Vector3(p[0],p[1],p[2]))
	asset.resource_scene_unique_id = "Mill_" + key.replace("/","_")
	asset.resource_name = "Windmill / " + key
	var path := "res://ready/" + key + ".res"
	var uid := ("Egregore/windmill/01/" + key).sha256_text().left(15).hex_to_int()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	# Keep attribute compression. Re-inflating the resource file itself in
	# 4 KiB pages on the main thread costs more than reading the packed mesh.
	return (ResourceSaver.save(asset, path) == OK
		and ResourceSaver.set_uid(path, uid) == OK)


func _initialize() -> void:
	var ok := _image("floor", Vector2i(320,320), Image.FORMAT_RGBA8, false)
	for folder in DirAccess.get_directories_at("res://lit"):
		for file in DirAccess.get_files_at("res://lit/" + folder):
			if file.ends_with(".bin"):
				ok = _asset(folder + "/" + file.get_basename()) and ok
	quit(0 if ok else 1)
