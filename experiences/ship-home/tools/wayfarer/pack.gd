# SPDX-License-Identifier: GPL-3.0-or-later
extends "../lantern/pack.gd"

func _crop(label:String, size:Vector2i, format:Image.Format, rect:Rect2i) -> bool:
 var source:=FileAccess.get_file_as_bytes("res://lit/"+label+".raw")
 var atlas:=Image.create_from_data(size.x,size.y,false,format,source)
 if not atlas or atlas.is_empty():return false
 var room:=atlas.get_region(rect)
 room.generate_mipmaps()
 return _save(room,"wayfarer/"+label)

func _initialize() -> void:
 var ok:=true
 for file in DirAccess.get_files_at("res://lit/wayfarer"):
  if file=="lighting.bin":
   # Camera #3 looks out from (0,1.47,1.7). Deck bounds in the shared
   # atlas are ±7 metres in both axes, at 48 texels per metre.
   ok=_crop("radiance",Vector2i(512,1792),Image.FORMAT_RGB8,Rect2i(0,512,512,256)) and ok
   ok=_crop("contacts",Vector2i(2048,2048),Image.FORMAT_RG8,Rect2i(912,144,672,672)) and ok
  elif file.ends_with(".bin"):
   ok=_asset("wayfarer/"+file.get_basename()) and ok
 quit(0 if ok else 1)
