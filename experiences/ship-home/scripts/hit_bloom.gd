# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A travelling shield wave and an expanding spray share one short-lived burst.
## No scene-wide bloom or screen copy, including on the compatibility renderer.
static var ripple:Shader
static var halo:Shader
static var dome:SphereMesh
static var billboard:QuadMesh
var age:=0.
var axis:=Vector3.ZERO
var plate:=false
var strength:=1.
var wave:ShaderMaterial
var light:ShaderMaterial
var sparks:=ImmediateMesh.new()
var follow:WeakRef
var intensity:=1.
var origin:=Vector3.ZERO

static func prepare():
 if ripple:return
 dome=SphereMesh.new();dome.radius=1.;dome.height=2.;dome.radial_segments=32;dome.rings=16
 billboard=QuadMesh.new();billboard.size=Vector2.ONE
 ripple=Shader.new()
 ripple.code="""
shader_type spatial;
render_mode unshaded,blend_add,cull_back,depth_draw_never;
uniform float clock;
uniform float gain;
uniform vec3 entry;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
 vec3 n=normalize(local);
 float d=length(n-entry);
 float edge=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.4);
 float front=clock*2.35;
 float ring=exp(-abs(d-front)*21.0);
 float glow=exp(-abs(d-front)*4.5);
 float echo=exp(-abs(d-front+0.25)*33.0);
 float patch=exp(-d*2.5);
 float grid=pow(abs(sin(n.y*45.0)*sin(atan(n.x,n.z)*28.0)),14.0);
 ALBEDO=vec3(.045,.40,1.)*(.07+edge*.85+glow*.68+patch*.8)+vec3(.18,.98,1.)*(ring+.35*echo+grid*glow*.52);
 ALPHA=(1.0-smoothstep(.2,1.0,clock))*gain;
}"""
 halo=Shader.new()
 halo.code="""
shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
uniform float clock;
uniform float gain;
uniform vec3 tint;
void vertex(){
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
 VERTEX.xy*=22.0+clock*20.0;
}
void fragment(){
 vec2 p=(UV-.5)*2.0;
 float r=length(p);
 float core=exp(-r*19.0);
 float corona=exp(-r*4.9)*.85;
 float flare=exp(-abs(p.y)*82.0-abs(p.x)*3.0);
 ALBEDO=tint*(corona+flare)+vec3(1.0)*core*2.3;
 ALPHA=pow(1.0-clock,2.0)*gain*(1.0-smoothstep(.6,1.0,r));
}"""

func part(shape:Mesh,mat:Material)->MeshInstance3D:
 var node:=MeshInstance3D.new()
 node.mesh=shape;node.material_override=mat;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node);return node

func ignite(body:Node3D,start:Vector3,end:Vector3,kind:int,shielded:bool,gain:float):
 prepare()
 plate=not shielded;axis=end.direction_to(start);intensity=gain
 position=end
 if body and body.visible and body.position.distance_to(end)<8.:
  follow=weakref(body)
 strength=[1.,.9,1.55,.64,.76][kind]
 if shielded:
  wave=ShaderMaterial.new();wave.shader=ripple
  wave.set_shader_parameter("entry",axis);wave.set_shader_parameter("gain",intensity)
  part(dome,wave).scale=Vector3(8.6,6.1,8.6)
 light=ShaderMaterial.new();light.shader=halo
 var tint:=Color("ff6527") if plate else Color("5bcaff")
 light.set_shader_parameter("tint",Vector3(tint.r,tint.g,tint.b))
 light.set_shader_parameter("gain",strength*intensity)
 origin=axis*(2.6 if plate else 6.3)
 part(billboard,light).position=origin
 if plate:
  var dust:=StandardMaterial3D.new()
  dust.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  dust.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;dust.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
  dust.vertex_color_use_as_albedo=true;dust.cull_mode=BaseMaterial3D.CULL_DISABLED
  part(sparks,dust)
 _process(0.)

func _process(dt:float):
 age+=dt
 var t:=minf(1.,age/(.47 if plate else .62))
 if t>=1.:queue_free();return
 if follow and follow.get_ref():position=follow.get_ref().position
 light.set_shader_parameter("clock",t)
 if wave:wave.set_shader_parameter("clock",t)
 if not plate:return
 sparks.clear_surfaces()
 sparks.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 var right:=axis.cross(Vector3.UP if absf(axis.y)<.94 else Vector3.RIGHT).normalized()
 var up:=right.cross(axis)
 for i in 23:
  var angle:=i*2.4
  var dir:=right*cos(angle)+up*sin(angle)
  var drift:=(axis*(.2+.52*cos(i*1.33))+dir)*strength*(5.+float(i*13%11))
  var tip:=origin+drift*(1.-pow(1.-t,2.4))
  var base:=tip-drift*(.19-.13*t)
  var edge:=axis.cross(dir)*(.18-.15*t)
  for v in [base-edge,base+edge,tip]:
   var ink:=Color("ff6124") if v!=tip else Color("fffad6")
   ink.a=(1.-t)*intensity
   sparks.surface_set_color(ink);sparks.surface_add_vertex(v)
 sparks.surface_end()
