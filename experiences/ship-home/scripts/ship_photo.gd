# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
var camera:Camera3D
var original:Camera3D
var start:Vector3
var direction:=Vector2.ZERO
var rendering:=false
var generation:=0
var had_3d:=false
var pan:=Vector2.ZERO
var companion:=preload("companion_photo.gd").new()

const Lang=preload("game_language.gd")

func text(value:String)->String:
 return Lang.t(value,"photo")

func localize(controls:Control,shared_hint:Label):
 for control in controls.get_children():
  if control is Button or control is Label:
   control.text=text(control.text)
   # The shared footer outlives this page.
   if control==shared_hint:prior_footer=control.get_theme_font("font") if control.has_theme_font_override("font") else null
   control.add_theme_font_override("font",Lang.font_for(Lang.current()))
 footer=shared_hint

var footer:Label
var prior_footer:Font

func enter(ship) -> void:
 original=ship.get_viewport().get_camera_3d()
 if not original:return
 camera=Camera3D.new();ship.add_child(camera)
 camera.global_transform=original.global_transform;start=camera.global_position
 camera.fov=original.fov;camera.near=original.near;camera.far=original.far
 camera.cull_mask=original.cull_mask;camera.current=true
 direction=Vector2(camera.rotation.y,camera.rotation.x);pan=Vector2.ZERO
 had_3d=not ship.get_viewport().disable_3d
 ship.get_viewport().disable_3d=false
 companion.enter(ship)

func leave(ship) -> void:
 companion.leave(ship)
 if is_instance_valid(footer):
  if prior_footer:footer.add_theme_font_override("font",prior_footer)
  else:footer.remove_theme_font_override("font")
 footer=null;prior_footer=null
 if not is_instance_valid(camera):return
 generation+=1;rendering=false
 if is_instance_valid(original):original.current=true
 camera.queue_free();camera=null;original=null
 ship.get_viewport().disable_3d=not had_3d

func move(ship,dt:float) -> void:
 if not is_instance_valid(camera) or rendering:return
 var look:Vector2=(Vector2.ZERO if preload("menu_pointer.gd").steering() else ship.walker.sticks.look_stick())+pan
 pan=Vector2.ZERO
 direction.x-=look.x*dt*1.7;direction.y=clampf(direction.y-look.y*dt*1.5,-1.45,1.45)
 camera.rotation=Vector3(direction.y,direction.x,0)
 var stick:Vector2=ship.walker.sticks.move_stick()
 var vertical:=Input.get_axis("pilot_thrust","pilot_fire")+Input.get_axis("fly_down","fly_up")
 var pos:=camera.global_position
 var target:=pos+(camera.global_basis*Vector3(stick.x,0,stick.y)+Vector3.UP*vertical)*dt*2.0
 target=start+(target-start).limit_length(3.0 if not ship.outside else 7.0)
 if pos.is_equal_approx(target):return
 var ray:=PhysicsRayQueryParameters3D.create(pos,target+(target-pos).normalized()*0.18,3|ship.flight.WALK_LAYER|ship.Exterior.HULL_COLLISION,[ship.walker.get_rid()])
 ray.hit_from_inside=true
 if ship.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():camera.global_position=target

func capture(ship,ui:Control) -> String:
 if rendering or not is_instance_valid(camera):return ""
 rendering=true
 var ticket:=generation
 var owner:String=ship.profile
 ui.hide()
 await RenderingServer.frame_post_draw
 if ticket!=generation or not is_instance_valid(camera):return ""
 var image:Image=ship.get_viewport().get_texture().get_image()
 ui.show()
 if image==null or image.is_empty():
  rendering=false;return "Could not read the camera frame"
 var folder:=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
 var name:="Ship Home "+Time.get_datetime_string_from_system().replace(":","-")+" "+str(Time.get_ticks_usec())+".jpg"
 var original_saved:=not folder.is_empty() and DirAccess.make_dir_recursive_absolute(folder)==OK and image.save_jpg(folder.path_join(name),0.92)==OK
 var album_saved:=false
 if ship.avatar_client.photos_supported and owner==ship.avatar_client.profile_id and not owner.is_empty():
  var jpeg:=album_jpeg(image)
  if not jpeg.is_empty():album_saved=await ship.avatar_client.store_photo(owner,jpeg)
 if ticket!=generation:return ""
 rendering=false
 if album_saved and original_saved:return "Saved to Screens and Pictures"
 if album_saved:return "Saved to Screens · Could not write the Pictures original"
 if original_saved:return "Saved to Pictures · Screens save unconfirmed"
 return "Could not save the photo to Screens or Pictures"

# Keep each SDK message below its 64 KiB limit after base64 encoding.
func album_jpeg(image:Image) -> PackedByteArray:
 var scale_factor:=minf(1.0,minf(960.0/image.get_width(),540.0/image.get_height()))
 image.resize(maxi(1,roundi(image.get_width()*scale_factor)),maxi(1,roundi(image.get_height()*scale_factor)),Image.INTERPOLATE_BILINEAR)
 for quality in [0.85,0.72,0.60,0.48]:
  var jpeg:=image.save_jpg_to_buffer(quality)
  if jpeg.size()<=45000:return jpeg
  image.resize(maxi(1,image.get_width()*4/5),maxi(1,image.get_height()*4/5),Image.INTERPOLATE_BILINEAR)
 return PackedByteArray()
