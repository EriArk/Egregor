# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Original models, authored in metres. In a staged game with the avatar
## SDK copy tools/overlook, then use Godot 4.7.2 --headless --script
## res://tools/overlook/bake.gd -- /absolute/output/directory [biome ...].
## Copy only the resulting compressed .res files into assets/overlook.
const Plants := preload("plants.gd")
const Stones := preload("stones.gd")
const Flight := preload("flight.gd")
const HABITATS := ["orchard","autumn","fen","reed","prism","steppe","ember"]
var failed := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Supply an existing output directory after --")
		quit(1)
		return
	for family: String in HABITATS:
		if args.size()>1 and family not in args:
			continue
		var organic := family in ["orchard","autumn","fen","reed"]
		for part: String in ["bank", "edge", "flight"]:
			var model = Flight.new() if part=="flight" else (Plants.new() if organic else Stones.new())
			if part=="flight":
				model.call(family)
			else:
				model.call(family,part=="edge")
			var label := family+"_"+part
			var shape: ArrayMesh = model.mesh()
			shape.resource_name = label
			shape.resource_scene_unique_id = "Overlook_"+label
			var path := args[0].path_join(label+".res")
			var uid := ("Overlook/01/"+label).sha256_text().left(15).hex_to_int()
			if (ResourceSaver.save(shape,path,ResourceSaver.FLAG_COMPRESS) != OK
					or ResourceSaver.set_uid(path,uid) != OK):
				push_error("Cannot write "+path)
				failed = true
			print(label, " triangles=",shape.surface_get_array_index_len(0)/3," bounds=",shape.get_aabb())
	quit(int(failed))
