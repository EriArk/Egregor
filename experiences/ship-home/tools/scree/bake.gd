# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Profiles := preload("profiles.gd")

func _initialize() -> void:
	var folder := OS.get_environment("SCREE_BAKE")
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		push_error("SCREE_BAKE must name an existing output directory in the staged project")
		quit(1)
		return
	var selection := OS.get_cmdline_user_args()
	for key: String in Profiles.KEYS:
		if selection and not key in selection: continue
		for alt in [false,true]:
			var mesh := Profiles.new().model(key,alt)
			var label := key+("_b" if alt else "_a")
			var path := folder.path_join(label+".res")
			var uid := ("Egregore/scree/1/"+label).sha256_text().left(15).hex_to_int()
			if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK or ResourceSaver.set_uid(path,uid)!=OK:
				push_error("Could not write "+label)
				quit(1)
				return
			print("SCREE ",label," faces ",mesh.surface_get_array_index_len(0)/3," far ",mesh.get_meta(&"far_faces"),
					" extent ",snappedf(mesh.get_meta(&"reach"),.01)," top ",snappedf(mesh.get_aabb().end.y,.01))
	quit(0)
