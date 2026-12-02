# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
## Arcade tracers in sector coordinates. The same endpoints drive damage and light.
var intensity:=1.0
var impact_life:=0.0
var impact_dir:=Vector3.FORWARD
var hull_contact:=false
func on_impact(direction:Vector3,hull_hit:bool) -> void:
 if impact_life>.12 and hull_hit==hull_contact:return
 impact_life=.34
 impact_dir=direction
 hull_contact=hull_hit

var strokes:=ImmediateMesh.new()
var eye:=Vector3.ZERO
func _ready() -> void:
 var glow:=StandardMaterial3D.new()
 glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 glow.vertex_color_use_as_albedo=true
 glow.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 glow.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
 glow.cull_mode=BaseMaterial3D.CULL_DISABLED
 material_override=glow
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mesh=strokes
 hide()

func streak(start:Vector3,finish:Vector3,radius:float,color:Color) -> void:
 color.a*=intensity
 var across:=(finish-start).cross(eye-start).normalized()
 if across.length_squared()<0.01:across=Vector3.RIGHT
 var edge:=across*radius
 for pt in [start-edge,finish-edge,finish+edge,start-edge,finish+edge,start+edge]:
  strokes.surface_set_color(color);strokes.surface_add_vertex(pt)

func refresh(a,dt:float,gain:float) -> void:
 intensity=gain
 impact_life=maxf(0,impact_life-dt)
 visible=impact_life>0 or a.pulse_time>0 or a.missile_time>0 or a.incoming>0 or a.flare_time>0
 if not visible:return
 eye=a.f.location+a.f.attitude*Vector3(0,1.2,-3.9)
 strokes.clear_surfaces()
 strokes.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 if impact_life>0:
  var ray:Vector3=impact_dir if not impact_dir.is_zero_approx() else -a.f.attitude.z
  var right:=ray.cross(Vector3.UP)
  if right.length_squared()<.01:right=ray.cross(Vector3.RIGHT)
  right=right.normalized()
  var up:=ray.cross(right)
  var centre:Vector3=a.f.location+ray*6.5
  var radius:=.22+(1.0-impact_life/.34)*2.1
  var ink:=Color("ffa363") if hull_contact else Color("65d8ff")
  ink.a=impact_life/.34
  for i in 16:
   var angle:=TAU*i/16
   var v:=right*cos(angle)+up*sin(angle)
   var end:=v*1.72 if hull_contact else right*cos(angle+TAU/16)+up*sin(angle+TAU/16)
   streak(centre+v*radius,centre+end*radius,.036,ink)
 if a.pulse_time>0:
  var t:float=1.0-a.pulse_time/a.burst_span
  if a.shot_group==a.Group.PULSE:
   var tip:Vector3=a.burst_from.lerp(a.burst_to,maxf(t,.003))
   streak(a.burst_from.lerp(a.burst_to,maxf(0,t-.14)),tip,.52,Color("ff924454"))
   streak(a.burst_from.lerp(a.burst_to,maxf(0,t-.05)),tip,.18,Color("fff2cd"))
  else:
   streak(a.burst_from,a.burst_to,0.047,Color("50decf39"))
   streak(a.burst_from,a.burst_to,0.014,Color("a4fff4"))
 if a.missile_time>0:
  var t:float=1-a.missile_time/a.FLIGHT_TIME
  var goal:Vector3=a.position_of(a.hostile_id)
  streak(a.missile_from.lerp(goal,maxf(0,t-0.09)),a.missile_from.lerp(goal,maxf(t,0.003)),0.82,Color("e599616e"))
  streak(a.missile_from.lerp(goal,maxf(0,t-.021)),a.missile_from.lerp(goal,maxf(t,.003)),.32,Color("ffe8bd"))
 if a.incoming>0:
  var p:Vector3=a.incoming_point()
  streak(p,p+(a.incoming_from-a.f.location).normalized()*8,0.68,Color("ff817d"))
 if a.flare_time>0:
  for arm in [a.f.attitude.x,a.f.attitude.y]:
   var half:Vector3=arm*(1.0-a.flare_time/0.65)*8
   streak(a.flare_at-half,a.flare_at+half,0.38,Color("9efaff"))
 strokes.surface_end()
