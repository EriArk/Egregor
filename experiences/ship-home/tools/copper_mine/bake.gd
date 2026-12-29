# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Generate only in a prepared stage. The kit, not an exported script class,
## is used to author the finished parts. Each pivot is its own local origin.
const Smith := preload("smith.gd")
const YARDS := {
	preload("apron.gd"):["apron","portal","tackle"],
	preload("headgear.gd"):["head","bonnet","gable","lantern","wheel","run","cage","hoist",
			"return_line","counterweight","cart"],
	preload("pump.gd"):["staff","buoy","notch","engine","wheelcase","link","piston",
			"needle","column","pipes","fall"],
	preload("facework.gd"):["landing","survey","stewards"]}
var dest := OS.get_environment("MINE_BAKE")

func write(kit: Smith, key: String) -> bool:
	var a := kit.skin
	if a.pos.is_empty() or a.tri.is_empty() or not kit.windows.tri.is_empty(): return false
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = a.pos
	data[Mesh.ARRAY_NORMAL] = a.normals
	data[Mesh.ARRAY_COLOR] = a.colors
	data[Mesh.ARRAY_TEX_UV] = a.coats
	data[Mesh.ARRAY_TEX_UV2] = a.controls
	data[Mesh.ARRAY_INDEX] = a.tri
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.resource_name = "Mine_"+key
	var path := dest.path_join(key+".res")
	print(key," ",a.tri.size()/3," triangles ",mesh.get_aabb())
	var uid := ("Egregore/CopperMine/01/"+key).sha256_text().left(15).hex_to_int()
	return ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(path,uid)==OK

func _initialize() -> void:
	if dest.is_empty() or not DirAccess.dir_exists_absolute(dest):
		printerr("Supply MINE_BAKE pointing to an existing output directory")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var n := 0
	for shop: GDScript in YARDS:
		for id: String in YARDS[shop]:
			if not args.is_empty() and id not in args: continue
			var kit: Smith = shop.new()
			kit.call(id)
			if not write(kit,id):
				push_error("Did not bake "+id)
				quit(1)
				return
			n += 1
	print("MINE BAKE parts=",n)
	quit(int(n==0 or (not args.is_empty() and n!=args.size())))
