# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Shared low-poly geometry. Animated opacity is on each instance, not its material.
const ICE:=Color("7af4ff")
const GOLD:=Color("ffdb79")
const HOT:=Color("ff486e")
const VIOLET:=Color("cfa2ff")
const CORE:=Color("1c2043")
var materials:Dictionary={}
var meshes:Dictionary={}
var chimes:Dictionary={}
var players:Array[AudioStreamPlayer]=[]
var voice:=0

func _ready() -> void:
 if AudioServer.get_driver_name()=="Dummy":return
 for i in 4:
  var speaker:=AudioStreamPlayer.new()
  speaker.volume_db=-13
  add_child(speaker);players.append(speaker)
 for row in [["mark",540.,880.,.14],["arc",920.,175.,.24],["frost",430.,1260.,.42],
             ["warn",278.,465.,.28],["hit",182.,68.,.12],["clear",418.,830.,.55]]:
  chimes[row[0]]=chime(row[1],row[2],row[3])

func chime(start:float,finish:float,duration:float) -> AudioStreamWAV:
 var sound:=AudioStreamWAV.new()
 sound.mix_rate=16000;sound.format=AudioStreamWAV.FORMAT_16_BITS
 var count:=roundi(duration*sound.mix_rate)
 var data:=PackedByteArray();data.resize(count*2)
 for i in count:
  var t:=i/float(count)
  var phase:=TAU*duration*t*lerpf(start,finish,t*.5)
  var envelope:=minf(1.,t*21.)*(1.-t)*(1.-t)
  data.encode_s16(2*i,roundi(envelope*15500.*(sin(phase)+.36*sin(phase*1.5))))
 sound.data=data
 return sound

func cue(key:String) -> void:
 if players.is_empty():return
 players[voice].stream=chimes[key];players[voice].play()
 voice=(voice+1)%players.size()

func part(parent:Node3D,shape:String,pos:Vector3,dimensions:Vector3,tone:Color) -> MeshInstance3D:
 if not meshes.has(shape):
  var mesh:PrimitiveMesh
  if shape=="ring":
   var ring:=TorusMesh.new();ring.inner_radius=.93;ring.outer_radius=1.;ring.rings=40;ring.ring_segments=5;mesh=ring
  elif shape=="gem":
   var gem:=PrismMesh.new();gem.size=Vector3.ONE;mesh=gem
  else:
   var sphere:=SphereMesh.new();sphere.radial_segments=16;sphere.rings=8;mesh=sphere
  meshes[shape]=mesh
 if not materials.has(tone):
  var mat:=StandardMaterial3D.new();mat.albedo_color=tone
  if tone!=CORE:
   mat.cull_mode=BaseMaterial3D.CULL_DISABLED
   mat.emission_enabled=true;mat.emission=tone;mat.emission_energy_multiplier=.78
  else:mat.metallic=.65;mat.roughness=.27
  materials[tone]=mat
 var node:=MeshInstance3D.new()
 node.mesh=meshes[shape];node.material_override=materials[tone];node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(node);node.position=pos;node.scale=dimensions
 return node

func sigil(parent:Node3D,gate:bool,elder:=false) -> Node3D:
 var model:=Node3D.new();parent.add_child(model)
 var tone:=VIOLET if gate else (GOLD if elder else HOT)
 var shell:=part(model,"orb",Vector3.ZERO,Vector3(.68,.69,.54),CORE)
 if gate:shell.scale*=.72
 part(model,"ring",Vector3.ZERO,Vector3(.45,.62,.45),tone).rotation.x=PI/2
 part(model,"ring",Vector3.ZERO,Vector3(.57,.48,.57),GOLD if gate else ICE).rotation=Vector3(.32,.2,.35)
 part(model,"orb",Vector3(0,0,.26),Vector3(.17,.34,.1),tone)
 for sign in [-1,1]:
  var blade:=part(model,"gem",Vector3(sign*.55,.18,0),Vector3(.24,.86,.24),CORE)
  blade.rotation.z=-sign*.64
  part(blade,"gem",Vector3(0,.31,0),Vector3(.72,.58,.72),tone)
  part(model,"gem",Vector3(sign*.33,-.32,0),Vector3(.19,.49,.14),GOLD).rotation.z=sign*2.7
 if gate or elder:
  part(model,"ring",Vector3.ZERO,Vector3(.86,.38,.86),tone).rotation.x=PI/2
  for i in 6:
   var dir:=Vector3.UP.rotated(Vector3.FORWARD,i*TAU/6)
   part(model,"gem",dir*.84,Vector3(.17,.3,.09),tone).rotation.z=-i*TAU/6
 return model

func ripple(at:Vector3,radius:float,tone:Color,duration:=.40,tilt:=0.) -> void:
 var ring:=part(self,"ring",Vector3.ZERO,Vector3(.14,.25,.14),tone)
 ring.global_position=at;ring.rotation.z=tilt
 var anim:=ring.create_tween().set_parallel()
 anim.tween_property(ring,"scale",Vector3(radius,.55,radius),duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
 anim.tween_property(ring,"transparency",1.,duration)
 anim.chain().tween_callback(ring.queue_free)

func burst(at:Vector3,tone:Color,count:=8) -> void:
 for i in count:
  var v:=Vector3(cos(i*2.4),sin(i*5.2)*.8,sin(i*2.4)).normalized()
  var gem:=part(self,"gem",Vector3.ZERO,Vector3(.065,.22,.06),tone)
  gem.global_position=at;gem.quaternion=Quaternion(Vector3.UP,v)
  var anim:=gem.create_tween().set_parallel()
  anim.tween_property(gem,"position",gem.position+v*(.43+.11*(i%4)),.31).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
  anim.tween_property(gem,"scale",Vector3.ONE*.001,.32)
  anim.chain().tween_callback(gem.queue_free)

func thread(a:Vector3,b:Vector3,tone:Color,arc:=false) -> void:
 if a.distance_squared_to(b)<.001:return
 var count:=7 if arc else 1
 var from:=a
 for i in count:
  var to:=a.lerp(b,float(i+1)/count)
  if i<count-1:to+=Vector3(.14*sin(i*3.),.16*cos(i*4.),.13*sin(i*2.))
  var line:=part(self,"orb",Vector3.ZERO,Vector3(.055,maxf(.02,from.distance_to(to)*1.15),.055),tone)
  line.global_position=from.lerp(to,.5)
  line.quaternion=Quaternion(Vector3.UP,from.direction_to(to))
  var anim:=line.create_tween()
  anim.tween_property(line,"transparency",1.,.19 if arc else .11)
  anim.tween_callback(line.queue_free)
  from=to

func veil(w:Node3D,tone:Color) -> void:
 var sphere:=part(self,"orb",Vector3.ZERO,Vector3(1.36,1.86,1.36),tone)
 sphere.global_position=w.global_position+Vector3.UP*.74;sphere.transparency=.76
 var tween:=sphere.create_tween()
 tween.tween_property(sphere,"transparency",1.,.33)
 tween.tween_callback(sphere.queue_free)
 ripple(w.global_position+Vector3.UP*.56,1.1,tone,.34,.26)

## Swept arc around the shoulder, tapering away at the ends. Only two shared
## meshes for every avatar action, including the full-circle combo finisher.
func sweep(at:Vector3,yaw:float,wide:bool,reverse:bool) -> void:
 var key:="circle" if wide else "slice"
 if not meshes.has(key):
  var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
  var extent:=PI if wide else 1.28
  for i in 49:
   var angle:=lerpf(-extent,extent,i/48.)
   var dir:=Vector3(sin(angle),0,-cos(angle))
   var width:=.015+sin(i*PI/48)*.12
   surface.add_vertex(dir*(1.-width)+Vector3.DOWN*width*.6)
   surface.add_vertex(dir)
   if i==0:continue
   for delta in [-2,-1,0,0,-1,1]:surface.add_index(i*2+delta)
  surface.generate_normals();meshes[key]=surface.commit()
 var arc:=part(self,key,Vector3.ZERO,Vector3.ONE*.55,GOLD if wide else ICE)
 arc.global_position=at
 arc.rotation=Vector3(.1,yaw,-.27 if reverse else .27)
 var anim:=arc.create_tween().set_parallel()
 anim.tween_property(arc,"scale",Vector3.ONE*(2.35 if wide else 1.78),.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
 anim.tween_property(arc,"rotation:y",yaw+(-.78 if reverse else .78),.24)
 anim.tween_property(arc,"transparency",1.,.18).set_delay(.07)
 anim.chain().tween_callback(arc.queue_free)
