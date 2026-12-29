# SPDX-License-Identifier: GPL-3.0-or-later
extends "../frontier/pack.gd"
## Same stable resource UIDs, compressed attributes and silhouette check as the pier.
func _initialize() -> void:
	var count := 0
	for key in DirAccess.get_files_at("res://raw/"):
		if key.begins_with("telegraph_") and key.ends_with(".bin"):
			if not _mesh(key.get_basename()):
				quit(1)
				return
			count += 1
	print("SWITCHBOARD parts=", count)
	quit(int(count != 11))
