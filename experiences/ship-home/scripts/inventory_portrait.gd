# SPDX-License-Identifier: GPL-3.0-or-later
extends TextureRect
## One frame per opening. Borrow immutable avatar resources, never the live skeleton or its controller.

func load_pilot(walker,profile:String)->bool:
 if profile.is_empty() or walker.avatar_owner!=profile or walker.visual_key.is_empty() or not is_instance_valid(walker.visual) or DisplayServer.get_name()=="headless":return false
 var actor:Node3D=walker.visual.duplicate(0)
 if not actor:return false
 actor.transform=Transform3D(Basis(Vector3.UP,-.37),Vector3.ZERO)
 actor.show()
 for rig:Skeleton3D in actor.find_children("*","Skeleton3D",true,false):
  rig.reset_bone_poses()
 for socket in actor.find_children("*","BoneAttachment3D",true,false):
  if socket.get_child_count() and socket.get_child(0).scene_file_path.begins_with("res://addons/avatar/items/"):socket.free()
 var view:=SubViewport.new()
 view.transparent_bg=true;view.own_world_3d=true;view.msaa_3d=Viewport.MSAA_4X
 view.size=Vector2i(410,590);view.render_target_update_mode=SubViewport.UPDATE_ONCE
 add_child(view);view.add_child(actor)
 var camera:=Camera3D.new();view.add_child(camera);camera.fov=32;camera.position=Vector3(0,.54,2.08)
 for spec in [[Vector3(-25,-30,5),1.34],[Vector3(-18,152,10),1.0],[Vector3(10,40,0),.46]]:
  var light:=DirectionalLight3D.new()
  light.rotation_degrees=spec[0];light.light_energy=spec[1];view.add_child(light)
 texture=view.get_texture();expand_mode=EXPAND_IGNORE_SIZE;stretch_mode=STRETCH_KEEP_ASPECT_CENTERED
 mouse_filter=MOUSE_FILTER_IGNORE
 position=Vector2(836,94);size=Vector2(346,495)
 return true
