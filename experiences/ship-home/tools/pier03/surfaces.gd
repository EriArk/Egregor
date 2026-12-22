# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Godot --headless --script tools/pier03/surfaces.gd -- /path/to/Pier03/world
## No import database or film directory is needed by a player.
const DATA:={
 "turf":["grass_path_2_diff_1k.jpg",1024,false],
 "loam":["grass_path_2_nor_gl_1k.jpg",1024,true],
 "granite":["mossy_rock_diff_2k.jpg",1024,false],
 "fault":["mossy_rock_nor_gl_2k.jpg",1024,true],
 "cumulus":["cumulus.png",4096,false],
 "ripples":["noise.png",768,false]}
func _initialize()->void:
 var args:=OS.get_cmdline_user_args()
 if args.size()!=1:quit(2);return
 var dest:=ProjectSettings.globalize_path("res://assets/pier03/coast")
 DirAccess.make_dir_recursive_absolute(dest)
 for key:String in DATA:
  var spec:Array=DATA[key]
  var src:=Image.load_from_file(args[0].path_join(spec[0]))
  if not src or src.is_empty():quit(3);return
  if src.get_width()>spec[1]:
   src.resize(spec[1],roundi(src.get_height()*float(spec[1])/src.get_width()),Image.INTERPOLATE_LANCZOS)
  src.generate_mipmaps(spec[2])
  var tex:=PortableCompressedTexture2D.new()
  tex.keep_compressed_buffer=true
  tex.create_from_image(src,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.94 if spec[2] else .90)
  var path:=dest.path_join(key+".res")
  if ResourceSaver.save(tex,path)!=OK:quit(4);return
  var verified:=load(path) as Texture2D
  if not verified or verified.get_size()!=Vector2(src.get_size()):quit(5);return
  print(key," ",verified.get_size())
 quit()
