# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Transient material overrides for an art test. Never modify the glTF mesh,
## the presenter, the inventory or the source materials shared by other actors.
const INK = preload("story.gdshader")
var changes := []
var materials := {}
var culled := Shader.new()
var floor_ink:=ShaderMaterial.new()
var env:Environment
var saved := {}
var sun: DirectionalLight3D
var shadows := false
var occlusion := 1.0
func _init() -> void:
 culled.code=INK.code.replace("cull_disabled","cull_back")

func stage(scene,walker,camera:Camera3D) -> void:
 env=scene.art.sky_environment
 if scene.outside:
  sun=scene.art.sun
  shadows=sun.shadow_enabled
  occlusion=sun.shadow_opacity
 for k in ["ssao_enabled","ssao_radius","ssao_intensity","ssao_power","ssao_light_affect","ssao_detail","ssao_sharpness"]:
  saved[k]=env.get(k)
 if walker.shadow.is_visible_in_tree() and walker.skeleton:
  var patch=walker.shadow
  floor_ink.shader=preload("soles.gdshader")
  var sk=walker.skeleton
  for side in ["L","R"]:
   var foot=sk.find_bone("foot."+side)
   var toes=sk.find_bone("toes."+side)
   if foot<0 or toes<0:continue
   var a:Vector3=patch.to_local(sk.to_global(sk.get_bone_global_pose(foot).origin))
   var b:Vector3=patch.to_local(sk.to_global(sk.get_bone_global_pose(toes).origin))
   floor_ink.set_shader_parameter("left_sole" if side=="L" else "right_sole",Vector4(a.x,a.z,b.x,b.z))
  var ray:Vector3=patch.global_basis.inverse()*scene.art.sun.global_basis.z
  if scene.outside:floor_ink.set_shader_parameter("sun",-Vector2(ray.x,ray.z)*.235)
  var plaza=scene.flight.market
  if scene.outside and is_instance_valid(plaza) and plaza.on_foot:
   var pt=plaza.to_local(patch.global_position)
   # The plaza pavement rises 24 mm above its walk collider. The existing
   # patch sits at 25 mm before floor snap, sometimes just under the tile.
   if absf(pt.y-.024)<.04:
    for area in plaza.paved_areas:
     if area.has_point(Vector2(pt.x,pt.z)):
      floor_ink.set_shader_parameter("pavement",.034-pt.y)
      break
  changes.append([patch,-1,patch.material_override,floor_ink])
 # The eyelid border and face share skin. Classify these surfaces by material
 # identity before filtering the painted eyes, even on the same mesh.
 var skin={}
 for part in walker.visual.find_children("*","MeshInstance3D",true,false):
  if part.name=="Trainer_Body" and part.mesh:
   for i in part.mesh.get_surface_count():skin[part.get_active_material(i)]=true
 for o in scene.find_children("*","GeometryInstance3D",true,false):
  if not (o is MeshInstance3D or o is MultiMeshInstance3D):continue
  if not o.is_visible_in_tree() or o.material_overlay or not (o.layers & camera.cull_mask):continue
  var actor=walker.visual.is_ancestor_of(o)
  var batch=o is MultiMeshInstance3D
  if batch and (not o.multimesh or not o.multimesh.mesh):continue
  var mesh=o.multimesh.mesh if batch else o.mesh
  if not mesh:continue
  if not actor and o.global_transform.origin.distance_to(camera.global_position)>48. and not batch:continue
  if (o.material_override or batch) and mesh.get_surface_count()!=1:continue
  for i in mesh.get_surface_count():
   var override=batch or o.material_override!=null
   var src=o.material_override if o.material_override else (mesh.surface_get_material(i) if batch else o.get_active_material(i))
   if not src is StandardMaterial3D:continue
   if src.transparency or src.emission_enabled or src.metallic>.1 or src.shading_mode!=BaseMaterial3D.SHADING_MODE_PER_PIXEL or src.next_pass or src.cull_mode==BaseMaterial3D.CULL_FRONT:continue
   if src.uv1_triplanar or src.albedo_texture and not actor or src.normal_enabled and not actor:continue
   if src.roughness<.50 or src.vertex_color_is_srgb and src.vertex_color_use_as_albedo:continue
   var kind=0
   if actor:
    if not skin.has(src) and (o.name.begins_with("eyes-") or o.name.begins_with("Face_")):continue
    kind=3 if o.name.begins_with("hair-") else (2 if skin.has(src) else 1)
   var id=[src,kind]
   if not materials.has(id):
    var m=ShaderMaterial.new()
    m.shader=INK if src.cull_mode==BaseMaterial3D.CULL_DISABLED else culled
    m.set_shader_parameter("role",kind)
    m.set_shader_parameter("dye",src.albedo_color)
    m.set_shader_parameter("painted",src.vertex_color_use_as_albedo)
    if src.albedo_texture:m.set_shader_parameter("paint",src.albedo_texture)
    if src.normal_enabled and src.normal_texture:
     m.set_shader_parameter("detail",src.normal_texture)
     m.set_shader_parameter("normal_strength",src.normal_scale)
    materials[id]=m
   var prev=o.material_override if override else o.get_surface_override_material(i)
   changes.append([o,-1 if override else i,prev,materials[id]])

# Negative restores the captured state. Zero isolates just the shadows.
func apply(strength:float) -> void:
 if sun:
  sun.shadow_enabled=true if strength>=0. else shadows
  sun.shadow_opacity=.72 if strength>=0. else occlusion
 if strength>=0.:
  for m in materials.values():m.set_shader_parameter("strength",strength)
  if RenderingServer.get_current_rendering_method()=="forward_plus":
   env.ssao_enabled=true
   env.ssao_radius=.48
   env.ssao_intensity=2.3
   env.ssao_detail=.73
   env.ssao_sharpness=.74
   env.ssao_power=1.53
   env.ssao_light_affect=.41
 else:
  for key in saved:env.set(key,saved[key])
 for ch in changes:
  if not is_instance_valid(ch[0]):continue
  var mat = ch[3] if strength>0. or (strength==0. and ch[3]==floor_ink) else ch[2]
  if ch[1]<0:ch[0].material_override=mat
  else:ch[0].set_surface_override_material(ch[1],mat)
