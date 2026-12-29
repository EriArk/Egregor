# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"


func _save(asset: Resource, key: String) -> bool:
	var uid := ("Egregore/Loft/v1/"+key).sha256_text().left(15).hex_to_int()
	asset.resource_name = "Skyharbour / "+key
	var dest := "res://ready/"+key+".res"
	return ResourceSaver.save(asset,dest,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(dest,uid)==OK


func _initialize() -> void:
	var ok := true
	for file in DirAccess.get_files_at("res://lit"):
		if file.ends_with(".bin"):
			ok = _asset(file.get_basename()) and ok
		elif file=="shade.raw":
			ok = _image("shade",Vector2i(208,144),Image.FORMAT_L8,true) and ok
	for file: String in ["gallery.gd","cast.gdshader","glass.gdshader","relief.gdshader"]:
		var id := ("Egregore/Loft/v1/"+file).sha256_text().left(15).hex_to_int()
		var mark := FileAccess.open("res://"+file+".uid",FileAccess.WRITE)
		mark.store_line(ResourceUID.id_to_text(id))
	print("Loft packing complete · ",ok)
	quit(0 if ok else 1)
