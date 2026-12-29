# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Copy this directory into an isolated staging project. Run headless
## --script res://tools/platform_island/forge.gd, then copy back only .res.
const Model := preload("model.gd")
const OUT := "res://assets/frontier/platform_island/"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for kind: String in Model.COLORS:
		var builder := Model.new(kind)
		var asset := builder.mesh()
		asset.set_meta("panel", Model.FACE)
		var code := ResourceSaver.save(asset, OUT + kind + ".res", ResourceSaver.FLAG_COMPRESS)
		if code != OK:
			push_error("Cannot write " + kind)
			quit(1)
			return
		print("Built ",kind," · ",builder.indices.size()/3," triangles · ",asset.get_aabb())
	quit()
