# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run with a private output directory, in a disposable staged project.
const Animals := preload("animals.gd")

func _initialize() -> void:
	var folder := OS.get_environment("THERMAL_BAKE")
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		push_error("THERMAL_BAKE must point to an existing output directory.")
		quit(1)
		return
	for key: String in Animals.COLOURS:
		for distant: bool in [false,true]:
			var model := Animals.new(key,distant)
			model.pen.index()
			var mesh := model.pen.commit()
			var label := key+("_far" if distant else "")
			mesh.resource_name = "Island thermals / "+label
			var path := folder.path_join(label+".res")
			var uid := ("Egregore/thermals/1/"+label).sha256_text().left(15).hex_to_int()
			if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS) != OK or ResourceSaver.set_uid(path,uid) != OK:
				push_error("Could not write "+label)
				quit(1)
				return
			print("THERMAL ",label," triangles=",mesh.surface_get_array_index_len(0)/3," bounds=",mesh.get_aabb())
	quit(0)
