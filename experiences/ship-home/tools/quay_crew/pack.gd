# SPDX-License-Identifier: GPL-3.0-or-later
extends "../frontier/pack.gd"

func _initialize() -> void:
	if not _mesh("quay_crew_cradle"):
		quit(1)
		return
	for role: String in ["botanist", "fitter", "cartographer", "baker", "courier", "astronomer"]:
		var data := FileAccess.get_file_as_bytes("res://raw/" + role + ".rgb")
		var cloth := Image.create_from_data(200, 128, false, Image.FORMAT_RGB8, data)
		var key := "quay_crew_" + role
		if cloth == null or cloth.generate_mipmaps() != OK or not _save(cloth, key + "_cloth") or not _mesh(key):
			quit(1)
			return
	quit(0)
