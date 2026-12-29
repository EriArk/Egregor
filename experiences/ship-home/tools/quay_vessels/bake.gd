# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run in a staged tree only. BOAT_BAKE is an existing output directory.
const Boat := preload("res://scripts/quay_vessels/boat.gd")
const Coach := preload("coach.gd")
const Wash := preload("wash.gd")
var dest := OS.get_environment("BOAT_BAKE")

func save(mesh: ArrayMesh, label: String) -> bool:
	var path := dest.path_join(label+".res")
	mesh.resource_name = "Quay_"+label
	print(label," near/far triangles ",mesh.surface_get_array_index_len(0)/3,
			"/",mesh.get_meta(&"reduced",0)," bounds ",mesh.get_aabb())
	var uid := ("Egregore/QuayVessels/01/"+label).sha256_text().left(15).hex_to_int()
	return ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(path,uid)==OK

# Both drawings share one surface. Manual index LOD keeps the pins, blades
# and window edges rigid even where they touch a differently animated part.
func body(id: int, ferry: bool) -> ArrayMesh:
	var fine := Coach.new()
	var far := Coach.new()
	fine.setup(id,ferry,false)
	far.setup(id,ferry,true)
	fine.vessel()
	far.vessel()
	var a := fine.skin
	var b := far.skin
	var lod := b.tri
	for i in lod.size(): lod[i] += a.pos.size()
	a.pos.append_array(b.pos)
	a.normals.append_array(b.normals)
	a.colors.append_array(b.colors)
	a.coats.append_array(b.coats)
	a.controls.append_array(b.controls)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = a.pos
	data[Mesh.ARRAY_NORMAL] = a.normals
	data[Mesh.ARRAY_COLOR] = a.colors
	data[Mesh.ARRAY_TEX_UV] = a.coats
	data[Mesh.ARRAY_TEX_UV2] = a.controls
	data[Mesh.ARRAY_INDEX] = a.tri
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{.091:lod})
	mesh.set_meta(&"reduced",lod.size()/3)
	return mesh

func _initialize() -> void:
	if dest.is_empty() or not DirAccess.dir_exists_absolute(dest):
		printerr("Supply an existing staged BOAT_BAKE directory")
		quit(1)
		return
	for id in Boat.FAMILIES.size():
		var key: String = Boat.FAMILIES[id]
		if not save(Wash.new().build(id),key+"_wash"):
			quit(1)
			return
		for ferry in [false,true]:
			if not save(body(id,ferry),key+("_ferry" if ferry else "_lighter")):
				quit(1)
				return
	quit()
