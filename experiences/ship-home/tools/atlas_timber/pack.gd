# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Texture values are data, including the signed across-grain gradient.
func _initialize()->void:
 var args:=OS.get_cmdline_user_args()
 var path:=args[0]
 var skin:=args.size()>1 and args[1]=="cuticle"
 var size:=Vector2i(192,192) if skin else Vector2i(256,512)
 var pixels:=FileAccess.get_file_as_bytes("res://relief.rgb")
 if pixels.size()!=size.x*size.y*3 or FileAccess.file_exists(path):
  quit(2)
  return
 var field:=Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGB8,pixels)
 if field.generate_mipmaps()!=OK:
  quit(3)
  return
 var grain:=ImageTexture.create_from_image(field)
 grain.resource_name="Egregore / apple skin" if skin else "Egregore / grain and lenticels"
 var key:="cuticle" if skin else "bast"
 var uid:=("Egregore/Botany/"+key).sha256_text().left(15).hex_to_int()
 var saved:=ResourceSaver.save(grain,path,ResourceSaver.FLAG_COMPRESS)==OK
 quit(0 if saved and ResourceSaver.set_uid(path,uid)==OK else 4)
