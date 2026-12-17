# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One palette per imported pilot or scenery builder. Never modify SDK resources
## or retain a pilot's textures after a costume change.
const SOLID=preload("res://shaders/story_solid.gdshader")
const TWO_SIDED=preload("res://shaders/story_cloth.gdshader")
enum { SCENERY, FABRIC, SKIN, HAIR }
var palette:Dictionary={}

func finish(src:Material,role:=SCENERY) -> Material:
 if not src is StandardMaterial3D:return src
 if src.transparency or src.emission_enabled or src.metallic>.1 or src.roughness<.50:return src
 if src.shading_mode!=BaseMaterial3D.SHADING_MODE_PER_PIXEL or src.next_pass or src.cull_mode==BaseMaterial3D.CULL_FRONT:return src
 if src.uv1_triplanar or (src.vertex_color_is_srgb and src.vertex_color_use_as_albedo):return src
 if role==SCENERY and (src.albedo_texture or src.normal_enabled):return src
 # Streamed scenery may outlive many visits. Share its plain colours by
 # value, without retaining the source resources from unloaded sectors.
 var key:=[src.albedo_color,src.cull_mode,src.vertex_color_use_as_albedo] if role==SCENERY else [src,role]
 if palette.has(key):return palette[key]
 var mat:=ShaderMaterial.new()
 mat.shader=TWO_SIDED if src.cull_mode==BaseMaterial3D.CULL_DISABLED else SOLID
 mat.set_shader_parameter("role",role)
 mat.set_shader_parameter("dye",src.albedo_color)
 mat.set_shader_parameter("painted",src.vertex_color_use_as_albedo)
 if src.albedo_texture:mat.set_shader_parameter("paint",src.albedo_texture)
 if src.normal_enabled and src.normal_texture:
  mat.set_shader_parameter("detail",src.normal_texture)
  mat.set_shader_parameter("normal_strength",src.normal_scale)
 palette[key]=mat
 return mat

func pilot(model:Node3D) -> void:
 var parts:=model.find_children("*","MeshInstance3D",true,false)
 # Skin extends onto the eyelid mesh. Match by material identity so the
 # transition gets the face ramp while irises, mouth and expressions keep paint.
 var skin:={}
 for part:MeshInstance3D in parts:
  if part.name=="Trainer_Body" and part.mesh:
   for i in part.mesh.get_surface_count():skin[part.get_active_material(i)]=true
 for part:MeshInstance3D in parts:
  if not part.mesh or part.material_overlay or part.material_override:continue
  for i in part.mesh.get_surface_count():
   var src:=part.get_active_material(i)
   var role:=FABRIC
   if skin.has(src):role=SKIN
   elif part.name.begins_with("eyes-") or part.name.begins_with("Face_"):continue
   elif part.name.begins_with("hair-"):role=HAIR
   var mat:=finish(src,role)
   if mat!=src:part.set_surface_override_material(i,mat)

func props(node:MultiMeshInstance3D) -> void:
 if node.material_overlay or not node.multimesh:return
 var mesh:=node.multimesh.mesh
 if not mesh or mesh.get_surface_count()!=1:return
 var src:=node.material_override if node.material_override else mesh.surface_get_material(0)
 var mat:=finish(src)
 if mat!=src:node.material_override=mat
