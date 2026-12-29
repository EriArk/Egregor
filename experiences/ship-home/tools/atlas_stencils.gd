# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Cutout stencils shared by orchard branches, weeping crowns and meadow fans.
## The stem grows from bottom centre. The red channel carries the leaf folds.
static var atlas:ImageTexture
static var grass:ImageTexture

static func texture() -> ImageTexture:
 if atlas:return atlas
 var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="384" height="384" viewBox="0 0 256 256">'
 svg+='<path d="M128 256 Q112 159 134 40 M124 148 L44 77 M123 185 L208 112 M124 111 L176 60 M124 210 L62 156" fill="none" stroke="#777777" stroke-width="5"/>'
 # Length, handedness and roll vary independently along each stem.
 for fork in [[134,57,-2,.83],[66,92,-47,.96],[193,123,52,.94],[165,79,36,.8],[78,166,-54,.99],[134,191,26,.81]]:
  svg+='<g transform="translate(%s %s) rotate(%s) scale(%s)">'%fork
  svg+='<path d="M0 95 Q-6 39 1 0" stroke="#959595" stroke-width="3" fill="none"/>'
  for j in 7:
   var sign_x:=-1. if j%2 else 1.
   var angle:=sign_x*(36.+5.*j+11.*sin(fork[0]+j)) if j else 0.
   var ht:=.87+.18*sin(j*7.3+fork[1])
   var lum:=int(173.+43.*sin(fork[0]*2.+j*2.4))
   svg+='<g transform="translate(-2 %s) rotate(%s) scale(%s %s)">'%[j*10,angle,sign_x,ht]
   svg+='<path d="M0 4 Q-21 -19 4 -52 Q24 -14 0 4Z" fill="#%02x8080"/>'%lum
   svg+='<path d="M0 4 Q8 -29 4 -52 Q24 -14 0 4Z" fill="#%02x8080"/></g>'%(lum+38)
  svg+='</g>'
 atlas=raster(svg)
 return atlas

static func blades() -> ImageTexture:
 if not grass:
  grass=raster('''<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 128 128">
  <path fill="#868686" d="M54 128 Q37 60 4 43 Q30 46 65 128 M69 128 Q93 33 113 30 Q93 49 78 128 M35 128 Q33 92 6 87 Q36 86 48 128"/>
  <path fill="#cbcbcb" d="M51 128 Q42 58 23 14 Q44 40 62 128 M91 128 Q92 82 128 61 Q104 78 101 128 M66 128 Q59 33 74 1 Q65 51 77 128"/>
  <path fill="#fff" d="M78 128 Q48 58 53 27 Q60 70 89 128 M26 128 Q20 74 31 68 Q26 91 38 128 M64 128 Q76 79 88 65 Q75 92 75 128"/>''')
 return grass

static func raster(svg:String) -> ImageTexture:
 var stencil:=Image.new()
 var result:=stencil.load_svg_from_string(svg+'</svg>')
 assert(result==OK)
 stencil.fix_alpha_edges()
 stencil.generate_mipmaps()
 return ImageTexture.create_from_image(stencil)
# Rasterise at build time so first sight of an island needs no SVG parser.
# Run from an isolated Godot project with "-- --write" to rebuild.
func _initialize()->void:
 var store:=OS.get_cmdline_user_args().has("--write")
 var error:=0
 for key in ["twig","blades"]:
  var path:="res://assets/islands/atlas_"+str(key)+".res"
  var mask:=texture() if key=="twig" else blades()
  if store and ResourceSaver.save(mask,path,ResourceSaver.FLAG_COMPRESS)!=OK:
   push_error("Cannot save "+path);error+=1;continue
  var loaded:=ResourceLoader.load(path,"ImageTexture",ResourceLoader.CACHE_MODE_IGNORE) as ImageTexture
  if loaded==null or loaded.get_size()!=mask.get_size():
   push_error("Wrong size "+path);error+=1;continue
  if loaded.get_image().get_data()!=mask.get_image().get_data():
   push_error("Pixel or mip drift "+path);error+=1
  print("Atlas stencil ",key," ",mask.get_size()," ",FileAccess.open(path,FileAccess.READ).get_length())
 quit(error)
