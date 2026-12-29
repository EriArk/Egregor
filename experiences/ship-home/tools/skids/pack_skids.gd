# SPDX-License-Identifier: GPL-3.0-or-later
extends "../frontier/pack.gd"
## Keep the survey writer and its own path in the disposable bake project.

# The one-piece post already is the last level of detail. Preserve its
# entire contact profile even when projected to a handful of pixels.
func _save(piece: Resource, key: String) -> bool:
	if key == "skid_distant":
		var post := ArrayMesh.new()
		post.resource_name = piece.resource_name
		var data := (piece as ArrayMesh).surface_get_arrays(0)
		post.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		return super._save(post, key)
	return super._save(piece, key)


func _initialize() -> void:
	var ok := true
	for file in DirAccess.get_files_at("res://raw"):
		if file.ends_with(".bin"):
			ok = _mesh(file.get_basename()) and ok
	quit(0 if ok else 1)
