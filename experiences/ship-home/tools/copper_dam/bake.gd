# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run from a staged project with --headless --script
## res://tools/copper_dam/bake.gd -- /existing/output/directory
const CUTTERS := [preload("terrace.gd"),preload("intake.gd"),
	preload("instruments.gd"),preload("torrent.gd"),preload("seep.gd")]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not DirAccess.dir_exists_absolute(args[0]):
		printerr("Expected an output directory")
		quit(2)
		return
	var total := 0
	for Cutter in CUTTERS:
		var count: int = Cutter.new().build(args[0])
		if count<=0:
			quit(1)
			return
		total += count
	if not preload("light.gd").new().build(args[0]):
		quit(1)
		return
	print("All dam modules including both tower and seep variants = ",total," triangles")
	quit()
