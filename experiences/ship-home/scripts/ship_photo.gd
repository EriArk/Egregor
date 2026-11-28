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

func leave(ship) -> void:
 if not is_instance_valid(camera):return
 generation+=1;rendering=false
 if is_instance_valid(original):original.current=true
 camera.queue_free();camera=null;original=null
 ship.get_viewport().disable_3d=not had_3d

func move(ship,dt:float) -> void:
 if not is_instance_valid(camera) or rendering:return
 var look:=Input.get_vector("look_left","look_right","look_up","look_down")+pan
 pan=Vector2.ZERO
 direction.x-=look.x*dt*1.7;direction.y=clampf(direction.y-look.y*dt*1.5,-1.45,1.45)
 camera.rotation=Vector3(direction.y,direction.x,0)
 var stick:=Input.get_vector("walk_left","walk_right","walk_forward","walk_back")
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
 ui.hide()
 await RenderingServer.frame_post_draw
 if ticket!=generation or not is_instance_valid(camera):return ""
 var image:Image=ship.get_viewport().get_texture().get_image()
 ui.show();rendering=false
 if image==null or image.is_empty():return "Could not read the camera frame"
 var folder:=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
 if folder.is_empty() or DirAccess.make_dir_recursive_absolute(folder)!=OK:return "Pictures folder is unavailable"
 var name:="Ship Home "+Time.get_datetime_string_from_system().replace(":","-")+" "+str(Time.get_ticks_usec())+".jpg"
 if image.save_jpg(folder.path_join(name),0.92)!=OK:return "Could not write to Pictures"
 return "Saved to Pictures · "+name
