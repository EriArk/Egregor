# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Pier=preload("res://scripts/pier03/plan.gd")
# Build from the orchard, willow and meadow sources via tools/pier03/rebuild.sh.
# Surface sources from the study, CC0 Poly Haven
# https://polyhaven.com/a/bark_willow by Dario Barresi and Dimitrios Savva.

func anchor_beds(arrays:Array)->void:
 var roots:=FileAccess.get_file_as_bytes("res://world/roots.xyz").to_vector3_array()
 for i in roots.size():
  var root:=roots[i]
  var reed:=root.y>0.
  var height:float
  for j in 100:
   var shore:=Pier.LOCAL*root
   height=Pier.ground(Vector2(shore.x,shore.z),0.)
   if height>(-.929 if reed else -.624):break
   root.z+=.04
  root.y=height-Pier.LOCAL.origin.y-(.126 if reed else .031)
  roots[i]=root
 var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
 var tags:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
 for i in vertices.size():
  vertices[i]+=roots[int(tags[i].y)]
  tags[i].y=0.
 arrays[Mesh.ARRAY_VERTEX]=vertices
 arrays[Mesh.ARRAY_TEX_UV2]=tags

func pack_image(image:Image,normal:=false)->Texture2D:
 image.generate_mipmaps(normal)
 var texture:=PortableCompressedTexture2D.new()
 texture.keep_compressed_buffer=true
 texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.96 if normal else .93)
 return texture

func _initialize() -> void:
 var args:=OS.get_cmdline_user_args()
 if args.size()!=2 or not FileAccess.file_exists("res://world/nursery.geo"):
  push_error("Generate the nursery with the Studio sources, then pass the world directory and destination file.")
  quit(1)
  return
 var kit:=Resource.new()
 var file:=FileAccess.open("res://world/nursery.geo",FileAccess.READ)
 while file.get_position()<file.get_length():
  var n:=file.get_32()
  var count:=file.get_32()
  var count_i:=file.get_32()
  var label:=file.get_buffer(n).get_string_from_ascii()
  var arrays:=[]
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX]=file.get_buffer(12*count).to_vector3_array()
  arrays[Mesh.ARRAY_NORMAL]=file.get_buffer(12*count).to_vector3_array()
  arrays[Mesh.ARRAY_COLOR]=file.get_buffer(16*count).to_color_array()
  arrays[Mesh.ARRAY_TEX_UV]=file.get_buffer(8*count).to_vector2_array()
  arrays[Mesh.ARRAY_TEX_UV2]=file.get_buffer(8*count).to_vector2_array()
  arrays[Mesh.ARRAY_INDEX]=file.get_buffer(4*count_i).to_int32_array()
  if label=="quayside":anchor_beds(arrays)
  var model:=ArrayMesh.new()
  model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  model.resource_name=label
  kit.set_meta(label,model)
 file.close()
 var atlas:=Image.create_from_data(512,512,false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes("res://world/sprays.rgba"))
 atlas.fix_alpha_edges()
 kit.set_meta(&"atlas",pack_image(atlas))
 for map:String in ["diff","nor_gl"]:
  var image:=Image.load_from_file(args[0]+"/bark_willow_"+map+"_2k.jpg")
  if not image or image.is_empty():
   push_error("Missing willow bark map "+map)
   quit(1)
   return
  image.resize(512,512,Image.INTERPOLATE_LANCZOS)
  kit.set_meta(map,pack_image(image,map=="nor_gl"))
 var status:=ResourceSaver.save(kit,args[1],ResourceSaver.FLAG_COMPRESS)
 if status==OK:status=ResourceSaver.set_uid(args[1],"Pier03/orchard/botany".sha256_text().left(15).hex_to_int())
 quit(status)
