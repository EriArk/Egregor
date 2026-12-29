# SPDX-License-Identifier: GPL-3.0-or-later
extends "../frontier/pack.gd"
## Same compressed batches and LOD policy as the landing deck.
func _initialize() -> void:
	for file in DirAccess.get_files_at("res://raw"):
		if file.ends_with(".bin") and not _mesh(file.get_basename()):
			quit(1)
			return
	quit(0)
