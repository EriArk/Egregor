# SPDX-License-Identifier: GPL-3.0-or-later
extends "../frontier/pack.gd"
## The three parts of a travelling trade share one finish but pivot separately.

func _initialize() -> void:
	if not _mesh("boarder_perch"):
		quit(1)
		return
	for trade in ["botanist", "fitter", "cartographer", "baker", "courier", "astronomer"]:
		for piece in ["desk", "tool", "motion"]:
			if not _mesh("boarder_" + trade + "_" + piece):
				quit(1)
				return
	quit(0)
