# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
## One soft contact patch for outdoor play where the sun has no shadow map.
## Reuse the capsule contact. Only cast an extra ray during a jump.
var probe:=PhysicsRayQueryParameters3D.new()

func _init() -> void:
 hide()
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var gradient:=Gradient.new()
 gradient.offsets=PackedFloat32Array([0,.38,1])
 gradient.colors=PackedColorArray([Color(0,0,0,.32),Color(0,0,0,.19),Color(0,0,0,0)])
 var texture:=GradientTexture2D.new()
 texture.width=64;texture.height=64;texture.gradient=gradient
 texture.fill=GradientTexture2D.FILL_RADIAL
 texture.fill_from=Vector2(.5,.5);texture.fill_to=Vector2(1,.5)
 var mat:=StandardMaterial3D.new()
 mat.albedo_texture=texture;mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 var plane:=PlaneMesh.new();plane.size=Vector2(.86,.86);plane.material=mat
 mesh=plane

func follow(body:CharacterBody3D,radius:float) -> void:
 var normal:=Vector3.UP
 var at:=body.global_position
 var height:=0.0
 # A teleport or floor snap can leave a stale on-floor flag with no normal.
 if body.is_on_floor() and body.get_floor_normal().y>.001:
  normal=body.get_floor_normal().normalized()
  at.y-=radius*(1.0/maxf(normal.y,.65)-1.0)
 else:
  if probe.exclude.is_empty():probe.exclude=[body.get_rid()]
  probe.collision_mask=body.collision_mask
  probe.from=at+Vector3.UP*.05;probe.to=at+Vector3.DOWN*1.65
  var floor_hit:=body.get_world_3d().direct_space_state.intersect_ray(probe)
  if floor_hit.is_empty() or floor_hit.normal.y<.65:
   hide();return
  normal=floor_hit.normal;at=floor_hit.position
  height=clampf((body.global_position.y-at.y)/1.65,0,1)
 transparency=sqrt(height)
 global_transform=Transform3D(Basis(Quaternion(Vector3.UP,normal)),at+normal*.012)
 show()
