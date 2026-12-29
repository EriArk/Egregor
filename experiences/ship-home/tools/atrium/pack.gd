# SPDX-License-Identifier: GPL-3.0-or-later
extends "../lantern/pack.gd"
## Same forge streams, LOD thresholds and compressed vertex layout as Lantern.

func _save(asset: Resource, key: String) -> bool:
	asset.resource_name = "Atrium / " + key
	var path := "res://ready/" + key + ".res"
	var uid := ("Atrium/01/" + key).sha256_text().left(15).hex_to_int()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return (ResourceSaver.save(asset, path, ResourceSaver.FLAG_COMPRESS) == OK
		and ResourceSaver.set_uid(path, uid) == OK)


func _initialize() -> void:
	var ok := _image("contacts", Vector2i(512,512), Image.FORMAT_RGBA8, false)
	for name in ["prism", "cinder", "sounding"]:
		ok = _image(name, Vector2i(384,192), Image.FORMAT_RGB8, true) and ok
	for folder in DirAccess.get_directories_at("res://lit"):
		for file in DirAccess.get_files_at("res://lit/" + folder):
			if file.ends_with(".bin"):
				ok = _asset(folder + "/" + file.get_basename()) and ok
	quit(0 if ok else 1)
