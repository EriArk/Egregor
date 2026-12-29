# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## --headless --script res://tools/shoallife/bake.gd -- OUTPUT_DIRECTORY
const Sculpt := preload("sculpt.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Supply a private, existing output directory")
		quit(1)
		return
	for id: String in Sculpt.TYPES:
		var mesh := Sculpt.new().make(id)
		var path := args[0].path_join(id+".res")
		var faces := mesh.surface_get_array_index_len(0)/3
		var extent := .0
		for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			extent = maxf(extent,Vector2(v.x,v.z).length())
		print("BAKE ",id," faces=",faces," extent=",extent)
		var uid := ("Shoallife/1/"+id).sha256_text().left(15).hex_to_int()
		if faces>300 or extent>.365 or ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK \
				or ResourceSaver.set_uid(path,uid)!=OK:
			push_error("Cannot save "+id)
			quit(1)
			return
	quit()
