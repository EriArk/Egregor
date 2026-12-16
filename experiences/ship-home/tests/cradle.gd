# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run headless for geometry, or with a renderer for the two sky quality paths.
const Field:=preload("res://scripts/field_sky.gd")
const R:=Field.R
var errors:Array[String]=[]

func check(ok:bool,why:String) -> void:
 if not ok:errors.append(why)

func _initialize() -> void:
 run.call_deferred()

func run() -> void:
 var art=preload("res://scripts/interior.gd").new()
 var scene:=Node3D.new()
 root.add_child(scene)
 art.build_sky(scene)
 var sky:ShaderMaterial=art.sky_environment.sky.sky_material
 var field:=Field.new()
 var camera:=Camera3D.new()
 camera.far=2400.
 scene.add_child(camera)
 camera.current=true
 var graphics:=DisplayServer.get_name()!="headless"
 for i in R.CENTRES.size():
  var start:Vector3=R.ORIGINS[i]
  var first:=field.update(art,i,start)
  check(first.is_equal_approx(-R.CENTRES[i].normalized()),"Origin bearing %d"%i)
  check(field.radius>0. and field.scatter==0.,"Clear starting point %d"%i)
  var at:=field.cloud
  var src:=field.update(art,i,at)
  var eye:Vector3=R.CENTRES[i]+(at-start)*R.MAP_SCALE
  check(src.is_equal_approx(-eye.normalized()) and not src.is_equal_approx(first),"In-lane bearing %d"%i)
  check(is_equal_approx(field.scatter,1.),"Inside the bank %d"%i)
  if graphics:
   var dots:PackedVector4Array=sky.get_shader_parameter("cluster_positions")
   check(dots.size()==3,"Cluster uniforms %d"%i)
   for j in mini(dots.size(),field.neighbours.size()):
    var marker:=dots[j]
    var real:Vector3=R.CENTRES[field.neighbours[j]]-eye
    check(Vector3(marker.x,marker.y,marker.z).is_equal_approx(real.normalized()),"Atlas neighbour %d/%d"%[i,j])
  field.update(art,i,at+Vector3.UP*field.radius*1.1)
  check(field.scatter==0.,"Beyond bank %d"%i)
  check(field.update(art,i,start).is_equal_approx(first),"Return bearing %d"%i)
  if not graphics:continue
  art.field_stars.hide() # No chance alignment of a star with a dark centre.
  camera.basis=Basis.looking_at(first,Vector3.UP)
  for simple in [false,true]:
   sky.set_shader_parameter("simple_field",simple)
   await process_frame
   await RenderingServer.frame_post_draw
   var frame:=root.get_texture().get_image()
   var middle:=frame.get_size()/2
   var luma:=frame.get_pixelv(middle).get_luminance()
   print("CORE ",i," basic=",simple," Y=",luma)
   check(luma>.6,"Unlit heart %d/%s"%[i,simple])
 print("CRADLE: ","PASS" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
