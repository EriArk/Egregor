# SPDX-License-Identifier: GPL-3.0-or-later
extends TextureRect
## One frame per opening. Borrow immutable avatar resources, never the live skeleton or its controller.
const Costume=preload("arrival_look/costume.gd")
const FlightSet=preload("res://addons/avatar/items/pressure_outfit.gd")

func _uniform(walker,rig:Skeleton3D)->String:
 # Home owns the wardrobe. A training pack is temporary even when its
 # pressure mesh happens to be the same colour as the selected uniform.
 var home:Node=walker.get_parent()
 var fitting=home.get("fitting") if home else null
 if is_instance_valid(fitting) and fitting.get("walker")==walker:
  return fitting.equipped_set
 # Isolated walkers have no wardrobe station. Use only their actual kit.
 var suit:=rig.get_node_or_null(FlightSet.NODE)
 return suit.get_meta("kit","") if suit and not rig.has_node("CourtPack") else ""

func _copy(walker)->Node3D:
 var group:Node=walker.visual.find_child(Costume.GROUP,true,false)
 if not group:
  # Keep the existing SDK and personal costume path unchanged.
  return walker.visual.duplicate(0)
 var live:=group.get_parent() as Skeleton3D
 if not live or not walker.has_method("fitting_copy"):return null
 var uniform:=_uniform(walker,live)
 if uniform!="" and uniform not in FlightSet.IDS:return null
 var model:Node3D=walker.fitting_copy()
 if not is_instance_valid(model) or model==walker.visual or model.get_parent()!=null:return null
 # Only dress a frozen double. A raw duplicate's covered list can still
 # reference meshes on the live rig.
 var still:=model.find_child(Costume.GROUP,true,false)
 if not still or not still.has_meta(&"_arrival_still") or model.find_child(FlightSet.NODE,true,false) \
   or (uniform!="" and not FlightSet.dress(model,uniform)):
  model.free()
  return null
 model.process_mode=Node.PROCESS_MODE_DISABLED
 return model

func load_pilot(walker,profile:String)->bool:
 if profile.is_empty() or walker.avatar_owner!=profile or walker.visual_key.is_empty() or not is_instance_valid(walker.visual) or DisplayServer.get_name()=="headless":return false
 var actor:=_copy(walker)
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
