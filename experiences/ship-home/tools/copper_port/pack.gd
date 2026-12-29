# SPDX-License-Identifier: GPL-3.0-or-later
extends "../frontier/pack.gd"

func _initialize() -> void:
	for key: String in ["mosaic", "estuary"]:
		var data := FileAccess.get_file_as_bytes("res://raw/" + key + ".rgb")
		var dim := Vector2i(1024, 1024) if key == "mosaic" else Vector2i(768, 384)
		var sheet := Image.create_from_data(dim.x, dim.y, false, Image.FORMAT_RGB8, data)
		if sheet == null or sheet.generate_mipmaps() != OK or not _save(sheet, "copper_port_" + key):
			quit(1)
			return
	for file in DirAccess.get_files_at("res://raw"):
		if file.ends_with(".bin") and not _mesh(file.get_basename()):
			quit(1)
			return
	quit(0)
