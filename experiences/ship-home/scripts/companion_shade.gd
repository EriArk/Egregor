# SPDX-License-Identifier: GPL-3.0-or-later
extends MultiMeshInstance3D
## Soft occlusion confined to the known support plane. The approach is
## independent of the shadow-map setting and never touches a deck material.
const MASK:="""
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
void fragment() {
 vec2 p=UV*2.-1.;
 float weight=max(1.-dot(p,p),0.);
 ALBEDO=vec3(.006,.004,.009);
 ALPHA=COLOR.a*weight*weight;
}
"""

# Photo mode can temporarily move the paused pilot's companion off the
# deck. Restore contact shadows only when her original support returns.
var anchor:=Vector3.INF

func _notification(what:int):
 if what==NOTIFICATION_TRANSFORM_CHANGED and is_inside_tree():
  visible=anchor.is_finite() and global_position.distance_squared_to(anchor)<.0004

func build():
 set_notify_transform(true)
 name="Contact"
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 gi_mode=GeometryInstance3D.GI_MODE_DISABLED
 var mesh:=PlaneMesh.new()
 mesh.size=Vector2.ONE*2.
 var mat:=ShaderMaterial.new()
 mat.shader=Shader.new();mat.shader.code=MASK
 mesh.material=mat
 multimesh=MultiMesh.new()
 multimesh.transform_format=MultiMesh.TRANSFORM_3D
 multimesh.use_colors=true
 multimesh.mesh=mesh
 multimesh.instance_count=5
 custom_aabb=AABB(Vector3(-3.,-2.,-3.),Vector3(6.,2.3,6.))

func track(rig,head:Vector3,lift:float):
 var density:=1.-smoothstep(.11,.887,lift)
 if density<=.0:
  anchor=Vector3.INF
  hide()
  return
 if is_inside_tree():anchor=global_position
 if not visible:show()
 var align:=Basis(Quaternion(Vector3.UP,rig.slope))
 var perch:bool=rig.deck!=rig.FREE
 for i in 5:
  var p:Vector3=head if i==4 else rig.tips[i]
  var floor_y:float=rig.plane(p)
  var h:=maxf(.0,p.y-floor_y)
  var influence:=density*(1.-smoothstep(.015,.51,h)) if i<4 else density
  var radius:=.246+h*.37
  if i==4:radius=1.194 if perch else 1.558
  var shade:float=.69 if i<4 else .38+(1.5-h)*.19
  var height:=.014
  if perch:
   # The nest cushion has a shallow crown.
   height=.025 if rig.deck==rig.NEST else .008
   if i==4:height+=.019
  p.y=floor_y+height
  multimesh.set_instance_transform(i,Transform3D(align.scaled_local(Vector3(radius,1.,radius)),p))
  multimesh.set_instance_color(i,Color(1,1,1,influence*shade))
