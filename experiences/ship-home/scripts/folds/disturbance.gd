# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two actual spatial silhouettes, using the chart's identity, fold count
## and colour. The surface below the gallery is a second, scaled view.
const Circuit=preload("circuit.gd")
const Ribbons=preload("ribbons.gd")
const FieldNoise=preload("res://scripts/field_noise.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
var plan:Circuit
var materials:Array[ShaderMaterial]=[]
var remote:Node3D
var below:Node3D
var energy:=0.
var focus:=0.
var target:=0.
var end:=0.

func _paint(shader:Shader)->ShaderMaterial:
 var m:=ShaderMaterial.new()
 m.shader=shader;m.set_shader_parameter("waves",FieldNoise.texture())
 materials.append(m)
 return m

func _part(parent:Node3D,mesh:ArrayMesh,label:String)->void:
 var item:=MeshInstance3D.new()
 item.name=label;item.mesh=mesh
 item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(item)

func build(parent:Node3D,survey:Circuit)->void:
 plan=survey
 var core:=Ribbons.new()
 var gauze:=Ribbons.new()
 if plan.torn:_tear(core,gauze)
 else:_knot(core,gauze)
 _orbits(gauze)
 _caustic(gauze)
 var hard:=_paint(preload("field.gdshader"))
 hard.set_shader_parameter("tear",plan.torn)
 var soft:=_paint(preload("veil.gdshader"))
 var surface:=core.resource(hard)
 var corona:=gauze.resource(soft)
 remote=Node3D.new();remote.name="Disturbance";remote.position=plan.field
 below=Node3D.new();below.name="Well";below.position=plan.CENTRE-Y*5.8
 for axis in [remote,below]:
  parent.add_child(axis)
  _part(axis,surface,"Heart")
  _part(axis,corona,"Light")
 below.scale=Vector3.ONE*(.124 if plan.torn else .181)
 below.rotation.x=PI*.5
 var sky:=Ribbons.new()
 for i in 193:
  var t:=i/192.
  var a:=TAU*t
  var foot:=Vector3(sin(a)*194.,-23.+19.*sin(a*3.+plan.phase),cos(a)*194.)
  var high:=foot+Vector3(13.*cos(a),118.+19.*sin(a*5.),11.*sin(a))
  sky.pair(foot-Y*25.,high,t,plan.tint.lerp(Color("8762ed"),.43+.37*cos(a*4.)))
 var horizon:=_paint(preload("veil.gdshader"))
 horizon.set_shader_parameter("curtain",true)
 _part(parent,sky.resource(horizon),"Curtain")

func _seam(t:float)->Vector3:
 var f:=sin(t*PI)
 var l:=t-.5
 var drift:=plan.phase
 var off:=(6.7+plan.tilt*2.)*sin((6.8+.19*plan.folds)*l+.48*sin(drift))
 off+=1.7*sin(22.*l+drift)+l*8.*plan.tilt
 off+=f*(.81*sin(58.*t+drift)+.41*sin(117.*t-.4)+.15*sin(215.*t))
 return Vector3(off,88.*l,4.5*sin(6.1*t+drift))

func _width(t:float,side:float)->float:
 var twist:=sin(17.*t+plan.phase)*side
 return .031+pow(maxf(0.,sin(t*PI)),.82)*(4.5+twist*1.6+sin(26.*t+side)*.61)

func _tear(core:Ribbons,light:Ribbons)->void:
 var cold:=Color("7660ff").lerp(Color("37cbff"),.5+.45*sin(plan.phase))
 var warm:=Color("ff966b").lerp(Color("fa67a2"),.34+.31*cos(plan.phase))
 var left:=PackedVector3Array()
 var right:=PackedVector3Array()
 for i in 145:
  var t:=i/144.
  var p:=_seam(t)
  left.append(p-X*_width(t,-1.))
  right.append(p+X*_width(t,1.))
  core.pair(left[i],right[i],t,cold.lerp(plan.tint,.5+.5*cos(t*9.)))
 for side:float in [-1.,1.]:
  var lip:=left if side<0. else right
  for k in plan.folds+2:
   var seed:=k*2.39+plan.phase
   var color:=cold.lerp(plan.tint,.5+.46*sin(seed))
   if k==0:color=warm
   for i in 145:
    var t:=i/144.
    var a:=sin(t*PI)
    var bulge:=a*(.81+.36*cos(t*17.+seed))
    var distance:=float(k)*bulge*(2.04+.87*sin(k+2.))
    var p:=lip[i]+X*side*distance
    p+=Vector3(-.8*a,1.03*sin(11.*t+seed),2.9*cos(t*11.+seed))*minf(1.,k)-Z*1.12
    var half_width:float=(4.5 if k==0 else (1.28 if k%2 else 5.1))*(.19+.81*a)
    var spread:=(X+Y*.23*sin(29.*t+seed))*half_width
    var gain:=.92 if k==0 else (.4 if k%2 else .24)
    light.pair(p-spread,p+spread,t,color,gain*(.31+.69*bulge),seed)

func _loop(a:float)->Vector3:
 var winding:=a*plan.lobes+plan.phase*.24
 var radius:=18.1+7.69*cos(winding)
 var p:=Vector3(cos(a*2.)*radius,sin(a*2.)*radius,9.*sin(winding))
 return p.rotated(X,.32+plan.tilt*.38).rotated(Z,-.4+plan.phase*.147)

func _knot(core:Ribbons,light:Ribbons)->void:
 const STEPS:=192
 const EDGES:=12
 var mint:=Color("27edd6").lerp(Color("6bfd9d"),.31+.28*cos(plan.phase))
 var blue:=Color("397bfa").lerp(Color("8344e6"),.39+.36*sin(plan.phase))
 var girth:=1. if plan.lobes==3 else .83
 # All filaments share the frame of the same closed space curve.
 var frames:Array[Transform3D]=[]
 for j in STEPS+1:
  var a:=TAU*j/STEPS
  var forward:=(_loop(a+.003)-_loop(a-.003)).normalized()
  var side:=forward.cross(Z).normalized()
  frames.append(Transform3D(Basis(side,forward.cross(side),forward),_loop(a)))
 for pass_id in range(-1,plan.folds):
  for j in STEPS+1:
   var t:=float(j)/STEPS
   var a:=t*TAU
   var p:=frames[j].origin
   var side:=frames[j].basis.x
   var up:=frames[j].basis.y
   var color:=mint.lerp(blue,.49+.46*cos(plan.lobes*a+plan.phase))
   var width:=(1.69+.42*cos(a*6.-plan.phase))*girth
   if pass_id<0:
    for k in EDGES+1:
     var u:=float(k)/EDGES
     var n:=side*cos(u*TAU)+up*sin(u*TAU)
     var index:=core.points.size()
     core.vertex(p+n*width,n,color,Vector2(t,u),Vector2.ZERO)
     if k>0 and j>0:core.face(index-EDGES-2,index-1)
   else:
    var seed:=TAU*pass_id/plan.folds
    var phase:=4.*a+seed
    var q:=p+(side*cos(phase)+up*sin(phase))*(width+.74+.23*pass_id)
    var d:=side*(1.02 if pass_id%2 else 4.5)*girth
    var tint:=color.lerp(Color("f6e3a3"),.59 if pass_id==1 else .064)
    light.pair(q-d,q+d,t,tint,.68 if pass_id%2 else .286,seed)

func _orbits(glow:Ribbons)->void:
 # Narrow broken arcs give the signal depth at oblique viewing angles.
 for k in 8:
  var phase:=plan.phase+k*2.41
  var hue:=plan.tint.lerp(Color("ffcc89"),.74 if k%3==1 else .08)
  var tilt:=.54*sin(phase)
  var r:=27.+k*1.8
  for i in 65:
   var t:=i/64.
   var a:=phase+t*(2.75+.7*cos(k))
   var ray:=Vector3(sin(a),cos(a),0.).rotated(X,tilt).rotated(Y,.48*cos(k))
   var p:=ray*r
   var w:=.23+.14*(k%3)
   glow.pair(p-ray*w,p+ray*w,t,hue,.83*sin(t*PI),phase)

func _caustic(light:Ribbons)->void:
 # Convergence at the actual focus of the outgoing beam. Short rays with
 # negative gain use the delayed final pulse on the same veil surface.
 for k in 16:
  var a:=plan.phase+TAU*k/16.
  var ray:=X.rotated(Z,a)
  var across:=ray.cross(Z)
  var length:=2.5+1.13*sin(k*1.517)+(3.72 if k%4==0 else 0.)
  var hue:=Color("ffdc89") if k%2 else Color("93fdff")
  for j in 9:
   var t:=j/8.
   var half_width:=across*(.085+.34*(1.-t))
   var p:=ray*t*length-Z*(5.12 if plan.torn else .0)
   light.pair(p-half_width,p+half_width,t,hue,-1.12*(1.-t),a)

func configure(steps:Vector2i,complete:bool,immediate:bool)->void:
 target=.5*(float(steps.x)/plan.limits.x+float(steps.y)/plan.limits.y)
 end=1. if complete else 0.
 if immediate:
  energy=target;focus=end
  _publish()

func _publish()->void:
 for m in materials:
  m.set_shader_parameter("signal",energy)
  m.set_shader_parameter("focus",focus)

func tick(dt:float,age:float)->void:
 if energy!=target or focus!=end:
  energy=move_toward(energy,target,dt*1.4)
  focus=move_toward(focus,end,dt*.64)
  _publish()
 for m in materials:m.set_shader_parameter("time",age)
 remote.rotation.y=.175*sin(age*.18+plan.phase)
 remote.rotation.z=.056*sin(age*.21) if plan.torn else .137*sin(age*.23)+focus*.39
 below.rotation.y=age*.09
