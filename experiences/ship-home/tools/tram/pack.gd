# SPDX-License-Identifier: GPL-3.0-or-later
extends "../frontier/pack.gd"
## Use the same compressed surfaces, vertex finish byte and projection LODs
## as the quay. Keys are prefixed so the shared UID scheme stays unique.
func _initialize() -> void:
	for key in ["tram_body", "tram_glass", "tram_coil", "tram_mast"]:
		if not _mesh(key):
			quit(1)
			return
	quit(0)
