# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
## One surface per moving avatar. Store short world-space tracks so the
## wake follows turns, without a screen overlay or extra network messages.
const TAIL:=.19
const LIMIT:=32
var surface:=ImmediateMesh.new()
var history:Array[Vector3]=[]
var ages:Array[float]=[]
var bits:Array[Vector4]=[]
var velocities:Array[Vector3]=[]
var jumping:=false
var since_step:=0.
var side:=1.
var rng:=RandomNumberGenerator.new()
var cam:Basis
var clock:=0.

func _init():
 hide()
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var mat:=ShaderMaterial.new()
 mat.shader=preload("res://shaders/stride_wake.gdshader")
 material_override=mat
 mesh=surface

func clear():
 if visible:surface.clear_surfaces();hide()
 history.clear();ages.clear();bits.clear();velocities.clear()
 jumping=false;since_step=0.

func puff(at:Vector3,velocity:Vector3,leap:bool,outdoors:bool):
 var count:=16 if leap else 4
 var across:=velocity.cross(Vector3.UP).normalized()
 side=-side
 for i in count:
  if bits.size()>=LIMIT:break
  var spark:=i%3==0 if leap else i==3
  if not outdoors and not spark:continue
  var dir:=Vector3.FORWARD.rotated(Vector3.UP,rng.randf_range(-PI,PI))
  var source:=at+Vector3.UP*.055+across*side*.08+dir*.04
  var v:=dir*rng.randf_range(.28,1.1)+Vector3.UP*rng.randf_range(.2,.58)-velocity*.044
  if spark:v*=2.6
  elif leap:v*=1.6
  bits.append(Vector4(source.x,source.y,source.z,-.25 if spark else .38))
  velocities.append(v)

func vertex(point:Vector3,uv:Vector2,color:Color):
 surface.surface_set_color(color);surface.surface_set_uv(uv)
 surface.surface_add_vertex(point)

func quad(a:Vector3,b:Vector3,x:Vector3,y:Vector3,ca:Color,cb:Color,span:float):
 vertex(a-x,Vector2(0,.5-span),ca);vertex(a+x,Vector2(1,.5-span),ca);vertex(b-y,Vector2(0,.5+span),cb)
 vertex(b-y,Vector2(0,.5+span),cb);vertex(a+x,Vector2(1,.5-span),ca);vertex(b+y,Vector2(1,.5+span),cb)

func streak(index:int,at:Vector3,axis:Vector3):
 var along:=axis.cross(Vector3.UP).normalized()
 var left:=1. if index%2 else -1.
 var n:=Vector3.ZERO
 var width:=Vector3.ZERO
 var color:=Color("a8efff")
 var duration:=TAIL*(1. if jumping else .72)-.013*index
 var base:=.86 if index<2 else .53
 for i in history.size():
  var t:=minf(ages[i]/duration,1.)
  var dir:=axis if i==0 else (history[i-1]-history[i]).normalized()
  if dir.is_zero_approx():dir=axis
  var normal:=dir.cross(cam.z)
  if normal.length_squared()<.04:normal=cam.y
  else:normal=normal.normalized()
  if normal.dot(width)<0:normal=-normal
  var wave:=sin(t*3.8+index*2.-clock*8.)
  var offset:=along*left*(.194+.061*t+.018*wave)+Vector3.UP*(base+.035*wave-.095*t)
  if jumping:offset=Vector3.UP*.62+(offset-Vector3.UP*.62).rotated(axis,clock*7.-t*2.)*1.26
  var point:=history[i]-at+offset-dir*.05
  var band:=normal*(.033 if jumping else .023)*(1.-.8*t)
  var tint:=Color("bcf6ff",sin(PI*t)*(.67 if jumping else .45))
  if i>0:quad(n,point,width,band,color,tint,0.)
  n=point;width=band;color=tint
  if t>=1. and i>0:break

func step(dt:float,at:Vector3,velocity:Vector3,gait:String,ground:bool,outdoors:bool):
 var leap:=gait=="bullet_jump" and not ground
 var dash:=gait=="sprint" and ground
 var burst:=gait in ["wall_kick","air_dash"] and not ground
 var powered:bool=(dash or leap or burst) and velocity.length_squared()>12.
 if not visible and not powered:return
 var camera:=get_viewport().get_camera_3d()
 if not camera or camera.global_position.distance_squared_to(at)>42.*42.:
  clear();return
 if not history.is_empty() and history[0].distance_squared_to(at)>4.:clear()
 cam=camera.global_basis
 clock=fmod(clock+dt,TAU)
 if leap and not jumping:
  history.clear();ages.clear()
  puff(at-velocity*dt,velocity,true,outdoors)
 if ground and jumping and not leap:
  history.clear();ages.clear()
  puff(at,velocity,false,outdoors)
 jumping=leap
 if dash:
  since_step-=dt
  if since_step<=0:
   puff(at,velocity,false,outdoors);since_step=.21
 else:since_step=0.
 for i in ages.size():ages[i]+=dt
 while not ages.is_empty() and (ages.back()>TAIL or history.size()>=14):
  ages.pop_back();history.pop_back()
 if powered:
  history.push_front(at);ages.push_front(0.)
 surface.clear_surfaces()
 if not history.is_empty() and ages[0]>=TAIL*(1. if jumping else .72):
  history.clear();ages.clear()
 if (history.size()<2 or history.front()==history.back()) and bits.is_empty():
  if not powered:clear()
  else:show()
  return
 show();global_transform=Transform3D(Basis.IDENTITY,at)
 surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 var axis:Vector3=velocity.normalized() if powered else (history.front()-history.back()).normalized() if history.size()>1 else Vector3.ZERO
 if not axis.is_zero_approx() and history.size()>1:
  for i in 4:streak(i,at,axis)
 for i in range(bits.size()-1,-1,-1):
  var bit:=bits[i]
  var spark:=bit.w<0
  var life:=absf(bit.w)
  var v:=velocities[i]
  var point:=Vector3(bit.x,bit.y,bit.z)+v*dt
  var c:=point-at
  var t:=life/(.25 if spark else .38)
  var color:=Color("ffd682",t*.92) if spark else Color("dec9a9",.37*t)
  var x:=cam.x*(.065+.125*(1.-t))
  var y:=cam.y*x.length()
  if spark:
   y=v*.021;x=v.cross(cam.z).normalized()*.018
   velocities[i].y-=dt*5.
  quad(c-y,c+y,x,x,color,color,.5)
  if life<=dt:
   bits.remove_at(i);velocities.remove_at(i)
  else:bits[i]=Vector4(point.x,point.y,point.z,(life-dt)*signf(bit.w))
 surface.surface_end()
