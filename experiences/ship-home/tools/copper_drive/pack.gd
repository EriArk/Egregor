# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## The collision schedule belongs to the walking surface, including slopes.
## It never depends on projection LODs, the gear angle or a cosmetic seed.

func _save(asset: Resource, key: String) -> bool:
	if key == "court":
		var deck: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://raw/court.json"))
		for field in ["floors","stops","blocks"]:
			if deck[field].is_empty():
				return false
			asset.set_meta(field,PackedFloat32Array(deck[field]))
	var uid := ("Egregore/CopperDrive/1/"+key).sha256_text().left(15).hex_to_int()
	asset.resource_name = "Copper Gardens / "+key
	var dest := "res://ready/"+key+".res"
	return ResourceSaver.save(asset,dest,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(dest,uid)==OK


func _initialize() -> void:
	var ok := true
	for file in DirAccess.get_files_at("res://lit"):
		if file.ends_with(".bin"):
			ok = _asset(file.get_basename()) and ok
		elif file=="contact.raw":
			ok = _image("contact",Vector2i(256,256),Image.FORMAT_RGBA8,true) and ok
	quit(int(not ok))
