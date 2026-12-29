# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
const Traits = preload("res://scripts/pilot_traits/effects.gd")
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
 var glow:=ShaderMaterial.new()
 glow.shader=Shader.new()
 glow.shader.code="""
shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
void fragment(){
 float d=abs(UV.x*2.0-1.0);
 float core=exp(-d*d*155.0);
 float light=exp(-d*5.6);
 float fringe=exp(-d*d*5.5);
 ALBEDO=COLOR.rgb*(light*.82+fringe*.21)+vec3(.82,.96,1.0)*core;
 ALPHA=COLOR.a*(1.0-smoothstep(.65,1.0,d));
}"""
 material_override=glow
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mesh=strokes
 hide()

func streak(start:Vector3,finish:Vector3,radius:float,color:Color) -> void:
 color.a*=intensity
 var across:=(finish-start).cross(eye-start).normalized()
 if across.length_squared()<0.01:across=Vector3.RIGHT
 var edge:=across*radius
 for i in [0,1,2,0,2,3]:
  var sign_x:=1. if i>=2 else -1.
  strokes.surface_set_uv(Vector2(sign_x*.5+.5,0.))
  strokes.surface_set_color(color)
  strokes.surface_add_vertex((finish if i==1 or i==2 else start)+edge*sign_x)

func plasma(start:Vector3,end:Vector3,radius:float,tint:Color,power:=1.):
 streak(start,end,5.8*radius,Color(tint,power))

func refresh(a,dt:float,gain:float) -> void:
 a.light_gain=gain
 intensity=gain
 impact_life=maxf(0,impact_life-dt)
 var other=a.f.get_parent()
 var kite=other.fighter if other and "fighter" in other and other.fighter.active else null
 if other and "crew" in other and other.crew.wing.active:kite=other.crew.wing
 var wing_shot:bool=kite!=null and kite.flash_time>0.
 var volley:bool=a.raid.active(a) and a.raid.volley>0.
 visible=wing_shot or volley or impact_life>0 or a.pulse_time>0 or a.missile_time>0 or a.incoming>0 or a.flare_time>0
 if not visible:return
 var camera:=get_viewport().get_camera_3d()
 eye=a.f.to_local(camera.global_position) if camera else a.f.location+a.f.attitude*Vector3(0,1.2,-3.9)
 strokes.clear_surfaces()
 strokes.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 if wing_shot:
  for side in [-1.,1.]:
   var start:Vector3=kite.position+kite.basis.x*side*.94
   var goal:Vector3=kite.transform*(kite.flash.transform*Vector3.FORWARD)
   plasma(start,goal,.067 if kite.lance else .045,Color("18ffcc" if kite.lance else "af6bff"))
 if volley:
  var flight:float=a.raid.volley
  for i in 3:
   var t:float=1.-(flight-.18*(2-i))/.52
   if t<0. or t>1.:continue
   var start:Vector3=a.raid.source+a.raid.heading.x*(i-1.)*3.2
   var target:Vector3=a.raid.endpoint+a.raid.heading.x*(i-1.)*4.5
   var p:=start.lerp(target,t)
   plasma(start.lerp(target,maxf(0.,t-.18)),p,.16,Color("ff285c"))
   plasma(p-a.raid.heading.x*.39,p+a.raid.heading.x*.39,.12,Color("ff8096"))
 if impact_life>0:
  var ray:Vector3=impact_dir if not impact_dir.is_zero_approx() else -a.f.attitude.z
  var right:=ray.cross(Vector3.UP)
  if right.length_squared()<.01:right=ray.cross(Vector3.RIGHT)
  right=right.normalized()
  var up:=ray.cross(right)
  var centre:Vector3=a.f.location+ray*6.5
  var operator_book:=Traits.current(other)
  var radius:=Traits.value(operator_book,"space","impact_error",.22+(1.0-impact_life/.34)*2.1)
  var ink:=Color("ffa363") if hull_contact else Color("65d8ff")
  ink.a=Traits.afterimage(operator_book,impact_life,.34)
  for i in 16:
   var angle:=TAU*i/16
   var v:=right*cos(angle)+up*sin(angle)
   var end:=v*1.72 if hull_contact else right*cos(angle+TAU/16)+up*sin(angle+TAU/16)
   streak(centre+v*radius,centre+end*radius,.165,ink)
 if a.pulse_time>0:
  var t:float=1.0-a.pulse_time/a.burst_span
  if a.shot_group==a.Group.PULSE:
   var tip:Vector3=a.burst_from.lerp(a.burst_to,maxf(t,.003))
   for side in [-1.,1.]:
    var start:Vector3=a.burst_from+a.f.attitude.x*(side-1.)*1.7
    tip=start.lerp(a.burst_to,maxf(t,.003))
    plasma(start.lerp(a.burst_to,maxf(0,t-.13)),tip,.22,Color("9782ff"))
    plasma(start.lerp(a.burst_to,maxf(0,t-.036)),tip,.38,Color("addaff"))
  else:
   var end:Vector3=a.burst_to
   if a.hostile_id>=0 and a.tracking() and a.gimballed and a.burst_to.distance_to(a.position_of(a.hostile_id))<40.:end=a.position_of(a.hostile_id)
   for side in [-1.,1.]:
    var start:Vector3=a.muzzle()+a.f.attitude.x*(side-1.)*1.7-a.f.attitude.y*.48
    plasma(start,end,.022+.004*sin(t*46.),Color("13ffda"),1.-t*t)
 if a.missile_time>0:
  var t:float=1-a.missile_time/a.FLIGHT_TIME
  var goal:Vector3=a.position_of(a.hostile_id)
  var last:Vector3=goal
  for i in 10:
   var u:=maxf(0.,t-i*.025)
   var p:Vector3=a.missile_from.lerp(goal,u)+a.f.attitude*Vector3(6.*sin(u*5.),8.,0.)*sin(PI*u)
   if i>0 and last!=p:plasma(p,last,.32,Color("ff8c65"),1.-i*.095)
   last=p
 if a.incoming>0:
  var p:Vector3=a.incoming_point()
  var ray:Vector3=(a.incoming_from-a.f.location).normalized()
  plasma(p,p+ray*12.,.42,Color("ff234e"))
  plasma(p-a.f.attitude.x*1.4,p+a.f.attitude.x*1.4,.14,Color("ffa597"))
 if a.flare_time>0:
  for arm in [a.f.attitude.x,a.f.attitude.y]:
   var half:Vector3=arm*(1.0-a.flare_time/0.65)*8
   streak(a.flare_at-half,a.flare_at+half,0.38,Color("9efaff"))
 strokes.surface_end()
