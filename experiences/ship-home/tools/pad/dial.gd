# SPDX-License-Identifier: GPL-3.0-or-later
extends "pack.gd"
## Run with a scratch copy of tools/frontier/pack.gd. All keys have a pad_
## prefix so the stable IDs are distinct from the neighbouring quay's.

func _initialize() -> void:
	var ok := true
	for tag: String in ["ink", "relief", "stamps"]:
		var stamp := tag == "stamps"
		var raw := FileAccess.get_file_as_bytes("res://raw/" + tag + ".raw")
		var height := 384 if stamp else 1024
		var format := Image.FORMAT_L8 if stamp else Image.FORMAT_RGBA8
		var image := Image.create_from_data(1024, height, false, format, raw)
		ok = ok and image != null and image.generate_mipmaps() == OK and _save(image, "pad_" + tag)
	for file in DirAccess.get_files_at("res://raw"):
		if file.ends_with(".bin"):
			ok = _mesh(file.get_basename()) and ok
	quit(0 if ok else 1)
