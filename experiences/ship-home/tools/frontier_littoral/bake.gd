# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Original miniature sculptures in metres. Bake on the staged project:
## --headless --script res://tools/frontier_littoral/bake.gd -- OUTPUT_DIR
const Sculpt := preload("sculpt.gd")
const Imprint := preload("imprint.gd")
const BIOMES := ["orchard","autumn","reed","fen","prism","ember","steppe"]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		printerr("Supply an existing staging directory")
		quit(1)
		return
	for biome in BIOMES:
		if args.size() == 1 or biome in args:
			if not _save(biome,args[0].path_join(biome+".res")):
				quit(1)
				return
	quit()

func _save(id: String, path: String) -> bool:
	var models: Array[Sculpt] = []
	var counts := PackedInt32Array()
	var width := 0
	var box := AABB()
	for i in 4:
		var model := Sculpt.new()
		model.make(id,i)
		for p in model.points:
			box = box.expand(p)
		width = maxi(width, model.points.size())
		counts.append(model.points.size()/3)
		models.append(model)
	print("  ",id," faces ",counts," box ",box)
	if width > 3*144 or counts.has(0):
		return false
	# One draw, four independent silhouettes. Two half-float rows per
	# form hold position and linear pigment. Unused faces have zero area.
	var pixels := Image.create(width,8,false,Image.FORMAT_RGBAH)
	pixels.fill(Color(0.,0.,0.,0.))
	for j in 4:
		var model := models[j]
		for i in model.points.size():
			var p := model.points[i]
			pixels.set_pixel(i,j*2,Color(p.x,p.y,p.z,0.))
			pixels.set_pixel(i,j*2+1,model.ink[i].srgb_to_linear())
	var contact := Imprint.bake(id,models)
	var table := ImageTexture.create_from_image(pixels)
	table.resource_scene_unique_id = "TideTable_"+id
	table.get_image().resource_scene_unique_id = "TidePixels_"+id
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	models[0].points.resize(width)
	data[Mesh.ARRAY_VERTEX] = models[0].points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.resource_name = "Littoral_"+id
	mesh.resource_scene_unique_id = "Littoral_"+id
	mesh.custom_aabb = box.grow(.07)
	mesh.set_meta(&"forms",table)
	mesh.set_meta(&"contact",contact)
	mesh.set_meta(&"side",Imprint.SIDE)
	var uid := ("Littoral/1/"+id).sha256_text().left(15).hex_to_int()
	return ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS) == OK and ResourceSaver.set_uid(path,uid) == OK
