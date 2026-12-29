# SPDX-License-Identifier: GPL-3.0-or-later
extends "../frontier/pack.gd"
## Unique stems keep the Frontier packer's stable UIDs separate from shore art.

func _initialize() -> void:
	for job in ["botanist", "fitter", "cartographer", "baker", "courier", "astronomer"]:
		if not _mesh("rider_" + job):
			quit(1)
			return
	quit(0)
