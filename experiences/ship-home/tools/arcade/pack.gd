# SPDX-License-Identifier: GPL-3.0-or-later
extends "lantern/pack.gd"
## Bake only in the isolated scratch project created by rebuild.sh.


func _id(key: String) -> int:
	return ("Egregore/Arcade/v1/"+key).sha256_text().left(15).hex_to_int()


func _save(asset: Resource, key: String) -> bool:
	asset.resource_name = "Arcade / "+key
	var path := "res://ready/"+key+".res"
	return ResourceSaver.save(asset,path,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(path,_id(key))==OK


func _cartoon(file: String) -> bool:
	var art := Image.new()
	var vector := FileAccess.get_file_as_string("res://raw/"+file)
	if art.load_svg_from_string(vector)!=OK or art.is_empty():
		return false
	art.convert(Image.FORMAT_RGB8)
	return art.generate_mipmaps()==OK and _save(art,file.get_basename())


func _initialize() -> void:
	var ok := _image("contacts",Vector2i(256,230),Image.FORMAT_L8,true)
	for file in DirAccess.get_files_at("res://lit"):
		if file.ends_with(".bin"):
			ok = _asset(file.get_basename()) and ok
	for file in DirAccess.get_files_at("res://raw"):
		if file.ends_with(".svg"):
			ok = _cartoon(file) and ok
	for file: String in ["hall.gd","mosaic.gdshader","arcade.gdshader"]:
		var mark := FileAccess.open("res://"+file+".uid",FileAccess.WRITE)
		mark.store_line(ResourceUID.id_to_text(_id(file)))
	print("Arcade packing complete · ",ok)
	quit(0 if ok else 1)
