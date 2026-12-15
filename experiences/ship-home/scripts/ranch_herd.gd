# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One batch per herd. Attachment transforms are built once, then driven by
## neck, body and four foot poses. Scan markers stay with their own animal.
const Plan=preload("res://scripts/ranch_plan.gd")
const Marker=preload("res://scripts/scan_target.gd")
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const FEED_TIME:=24.
const FEEDER:=4.28
var fleece:=false
var sign_x:=1.
var call_end:=-1.
var batch:MultiMesh
var shadows:MultiMesh
var colors:=PackedColorArray()
var last_step:=-1.
var grazing:=0

class Grazer:
 var bones:Array[Transform3D]=[]
 var pieces:Array[Transform3D]=[]
 var joints:=PackedInt32Array()
 var tag
 var phase:float
 var size:float
 var z:float
 var offset:float
 var lane:float
 var here:Vector3
 var yaw:float
 var gait:=0.
 var nod:=0.
 var home_offset:float

var herd:Array[Grazer]=[]

func oval(a:Grazer,joint:int,p:Vector3,r:Vector3,tint:String,roll:=0.,pitch:=0.) -> void:
 a.pieces.append(Transform3D((Basis(Z,roll)*Basis(X,pitch)).scaled_local(r),p))
 a.joints.append(joint);colors.append(Color(tint))

func dress(a:Grazer,i:int) -> void:
 var coat:String=["ad5534","dc8b43","a85338","b86636","de9955"][i%5]
 if fleece:coat=["ffefca","efc993","f3dbbd","fff3d6"][i%4]
 var face:="664050" if fleece else coat
 var ear:="cf7c6a" if fleece else "efb387"
 var cream:="ffebbf"
 var dark:="342635"
 var foot:="7e4538" if not fleece else face
 oval(a,0,Vector3.ZERO,Vector3(.399,.372,.614),coat)
 oval(a,0,Vector3(0,-.142,.037),Vector3(.356,.261,.514),cream)
 if fleece:
  for j in 9:
   var theta:=TAU*j/9.
   oval(a,0,Vector3(cos(theta)*.278,.11,sin(theta)*.393),Vector3(.236,.287,.263),coat)
  oval(a,0,U*.297,Vector3(.342,.195,.398),coat)
  oval(a,0,-Z*.617+U*.135,Vector3(.157,.162,.148),cream)
 else:
  oval(a,0,U*.077-Z*.252,Vector3(.422,.349,.288),cream)
  oval(a,0,-Z*.599-U*.13,Vector3(.035,.246,.042),face,0.,.18)
  oval(a,0,-Z*.643-U*.351,Vector3(.066,.111,.063),dark)
 for side:float in [-1.,1.]:
  for j in 2:
   var joint:=2+j+(2 if side>0 else 0)
   oval(a,joint,-U*.183,Vector3(.105,.249,.115),foot)
   oval(a,joint,-U*.399+Z*.017,Vector3(.099,.104,.116),dark)
  if not fleece:
   for k in 2:oval(a,0,Vector3(side*.378,.034-k*.16,.13+k*.068),Vector3(.061,.098,.092),cream)
  # A broad petal-shaped ear and a small contrasting inner patch.
  oval(a,1,Vector3(side*.33,.183,.016),Vector3(.19,.082,.067),face,side*.38)
  oval(a,1,Vector3(side*.351,.188,.064),Vector3(.117,.047,.029),ear,side*.38)
  if not fleece:
   oval(a,1,Vector3(side*.253,.275,-.042),Vector3(.094,.203,.085),cream,-side*.51)
   oval(a,1,Vector3(side*.33,.404,-.042),Vector3(.059,.119,.056),cream,side*.09)
   oval(a,1,Vector3(side*.33,.482,-.044),Vector3(.049,.056,.051),"eba542")
  oval(a,1,Vector3(side*.153,.022,.219),Vector3(.052,.072,.039),dark)
  oval(a,1,Vector3(side*.144,.047,.252),Vector3(.016,.019,.013),"ffffff")
  oval(a,1,Vector3(side*.193,-.063,.181),Vector3(.058,.032,.034),ear)
  oval(a,1,Vector3(side*.073,-.124,.369),Vector3(.024,.019,.016),dark)
 oval(a,1,Vector3.ZERO,Vector3(.302,.289,.256),face)
 oval(a,1,Vector3(0,-.147,.241),Vector3(.198,.124,.139),"dc997f" if fleece else "f7c694")
 for j in 3:
  oval(a,1,Vector3((j-1)*.122,.241+.046*(j%2),.141),Vector3(.117,.123,.132),coat if fleece else "743731")
 oval(a,0,Vector3(0,.09,.496),Vector3(.342,.34,.106),"338483" if fleece else "9f3039")
 oval(a,0,Vector3(0,-.246,.529),Vector3(.083,.095,.076),"ffd05b")

func make_batch(mesh:Mesh,count:int,tinted:bool) -> MultiMesh:
 var stream:=MultiMesh.new();stream.mesh=mesh
 stream.transform_format=MultiMesh.TRANSFORM_3D
 stream.use_colors=tinted;stream.instance_count=count
 var view:=MultiMeshInstance3D.new();view.multimesh=stream
 view.visibility_range_end=69.;view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(view)
 return stream

func build(index:int) -> void:
 fleece=index==1;sign_x=-1. if fleece else 1.
 var count:=6 if fleece else 5
 for i in count:
  var a:=Grazer.new()
  a.bones.resize(6)
  a.phase=i*4.33+index*.739
  a.size=(.73 if fleece else .96)*(.83 if i%3==1 else 1.)
  a.z=lerpf(29.88,41.04,i/float(count-1))
  a.home_offset=6.3+fposmod(i*2.45+index*1.53,5.6)
  a.offset=a.home_offset;a.lane=a.z
  a.yaw=sign_x*(-1.22 if i%2 else 1.55)
  a.tag=Marker.attach(self,Plan.HERD[index])
  dress(a,i);herd.append(a)
 var sphere:=SphereMesh.new();sphere.radius=1.;sphere.height=2.;sphere.radial_segments=10;sphere.rings=6
 var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.roughness=.93;sphere.material=mat
 batch=make_batch(sphere,colors.size(),true)
 for k in colors.size():batch.set_instance_color(k,colors[k])
 var plane:=PlaneMesh.new();plane.size=Vector2(1.32,1.93)
 var shade:=ShaderMaterial.new();shade.shader=preload("res://addons/avatar/fauna/shadow.gdshader")
 plane.material=shade;shadows=make_batch(plane,count,false)
 step(0.,0.,true)

func summon(at:float) -> void:
 if at>=call_end:call_end=at+FEED_TIME

func step(now:float,delta:float,force:=false) -> void:
 if not force and now-last_step<.041 and now>=last_step:return
 var elapsed:=minf(.13,now-last_step) if last_step>=0. and now>last_step and not force else delta
 last_step=now
 var idx:=0
 grazing=0
 for i in herd.size():
  var a:=herd[i]
  var t:=a.phase+now
  # Separate lanes keep young animals out of the path of the larger ones.
  var called:=now<call_end and now+FEED_TIME-call_end>=fposmod(a.phase,.81)
  var reach:=FEEDER-(1.-a.size)*.63
  var idle:=a.home_offset+1.22*sin(t*.312)+.25*cos(t*.77)
  var goal:=reach if called else idle
  var dist:=goal-a.offset
  var speed:=(1.47 if called else .55)*a.size
  var dir:=sign_x*signf(dist)
  var walking:=absf(dist)>(.03 if called else .31)
  if walking or called:
   var facing:=atan2(-sign_x if called else dir,.09*sin(t*.8))
   a.yaw=rotate_toward(a.yaw,facing,elapsed*3.4)
  var old:=a.offset
  if walking and sin(a.yaw)*dir>.62:a.offset=move_toward(a.offset,goal,speed*elapsed)
  var advance:=absf(a.offset-old)
  a.gait+=advance*6.7
  var motion:=minf(1.,advance/maxf(.00001,elapsed)*1.64)
  a.lane=move_toward(a.lane,a.z+(.0 if called else .44*sin(t*.42)),elapsed*.21)
  a.here=Plan.foot(Plan.LANE+sign_x*a.offset,a.lane)
  var eating:=called and not walking
  if eating:grazing+=1
  a.tag.observation="At the feeder" if eating else ("Coming to the bell" if called else ("Roaming" if walking else "Grazing"))
  var feeding:=eating or (not called and not walking and sin(t*.95)>.04)
  a.nod=move_toward(a.nod,1. if feeding and (not eating or sin(t*1.51)>.34) else 0.,elapsed*2.53)
  var normal:=Vector3(Plan.grade(a.here.x-.1,a.lane)-Plan.grade(a.here.x+.1,a.lane),.2,
   Plan.grade(a.here.x,a.lane-.1)-Plan.grade(a.here.x,a.lane+.1)).normalized()
  var basis:=Basis(Quaternion(U,normal))*Basis(U,a.yaw)
  var ground:=Transform3D(basis.scaled_local(Vector3.ONE*a.size),a.here)
  var body:=ground.translated_local(U*(.657+.019*sin(t*3.1)+motion*.022*sin(a.gait*2.)))
  a.bones[0]=body
  var look:=Vector3(0,.216-a.nod*(.106 if eating else .55),.573+.06*a.nod)
  a.bones[1]=body*Transform3D(Basis(U,sin(t*1.09)*.116)*Basis(X,.047*sin(t*3.)+a.nod*(.43 if eating else .74)),look)
  a.tag.position=a.bones[1].origin
  for j in 4:
   var phase:=a.gait+(PI if j in [0,3] else 0.)
   var pivot:=Vector3(-.215 if j<2 else .215,.497+motion*maxf(0.,sin(phase))*.072,.337 if j%2 else -.337)
   a.bones[j+2]=ground*Transform3D(Basis(X,cos(phase)*.39*motion),pivot)
  for j in a.pieces.size():
   batch.set_instance_transform(idx,a.bones[a.joints[j]]*a.pieces[j]);idx+=1
  shadows.set_instance_transform(i,ground.translated_local(U*.057))

func snapshot(now:float)->Array:
 var data=[roundi(clampf(call_end-now,0.,FEED_TIME)*100.)]
 for a in herd:
  data.append_array([roundi(a.offset*100),roundi(a.lane*100),roundi(a.yaw*1000)])
 return data

func follow(data,now:float):
 if not preload("crown_bloom.gd").integers(data,1+3*herd.size()) or data[0]<0 or data[0]>FEED_TIME*100:return
 for i in herd.size():
  var n=i*3
  if data[n+1]<300 or data[n+1]>1500 or data[n+2]<2800 or data[n+2]>4300 or absf(data[n+3])>6300:return
 call_end=now+data[0]*.01 if data[0]>0 else -1.
 for i in herd.size():
  var a=herd[i]
  a.offset=data[1+3*i]*.01;a.lane=data[2+3*i]*.01;a.yaw=data[3+3*i]*.001
