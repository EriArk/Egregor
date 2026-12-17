# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
## Capture the lower sole before the jump clip is restarted. This is a
## short-lived world-space imprint, never a moving platform or a light.
const LIFE:=.44
var age:=0.
static var disc:ArrayMesh

static func sole(rig:Skeleton3D,fallback:Vector3)->Vector3:
 if not is_instance_valid(rig):return fallback
 var best:=Vector3.INF
 for side in ["L","R"]:
  var heel:=rig.find_bone("foot."+side)
  var toe:=rig.find_bone("toes."+side)
  if heel<0 or toe<0:continue
  var a:=rig.to_global(rig.get_bone_global_pose(heel).origin)
  var b:=rig.to_global(rig.get_bone_global_pose(toe).origin)
  var p:=a.lerp(b,.48)
  p.y=minf(a.y-.049,b.y-.026)
  if p.y<best.y:best=p
 return best if best.is_finite() else fallback

static func vertex(angle:float,r:float)->Vector3:
 return Vector3(r*cos(angle),0.,r*sin(angle))

static func stroke(draw:SurfaceTool,a:Vector3,b:Vector3,width:float)->void:
 var edge:=(b-a).cross(Vector3.UP).normalized()*width
 for p in [a+edge,b+edge,b-edge,b-edge,a-edge,a+edge]:draw.add_vertex(p)

static func geometry()->ArrayMesh:
 var draw:=SurfaceTool.new()
 draw.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in 96:
  var a:=TAU*i/96.
  var b:=TAU*(i+1)/96.
  draw.set_color(Color("75ffe6"))
  stroke(draw,vertex(a,.202),vertex(b,.202),.0034)
  if i%12<9:stroke(draw,vertex(a,.316),vertex(b,.316),.004)
  draw.set_color(Color("b4eaff"))
  if i%3==0:stroke(draw,vertex(a,.28),vertex(a,.3),.002)
  if i%12==0:
   var outer:=vertex(a,.274)
   var inner:=vertex(a,.174)
   for side in [-1.,1.]:
    var mid:=vertex(a+side*.123,.229)
    stroke(draw,outer,mid,.004);stroke(draw,mid,inner,.004)
   stroke(draw,inner,vertex(a+PI*.75,.174),.0022)
 draw.generate_normals()
 return draw.commit()

func ignite(at:Vector3)->void:
 if not disc:disc=geometry()
 name="AirSeal"
 mesh=disc
 top_level=true
 global_transform=Transform3D(Basis.IDENTITY,at)
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var ink:=StandardMaterial3D.new()
 ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 ink.cull_mode=BaseMaterial3D.CULL_DISABLED
 ink.vertex_color_use_as_albedo=true
 ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 ink.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
 material_override=ink
 _process(0.)

func _process(dt:float)->void:
 age+=dt
 if age>=LIFE:queue_free();return
 var t:=age/LIFE
 var opacity:=1.-smoothstep(.28,1.,t)
 material_override.albedo_color=Color(1.65,1.85,2.1,opacity)
 scale=Vector3.ONE*(.50+.50*smoothstep(0.,.22,t)+.3*t)
 rotation.y=-.55*(1.-t)*(1.-t)
