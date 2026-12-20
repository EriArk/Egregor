# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Social signals are anatomy. All points are local to the moving skull.
const Anatomy=preload("anatomy.gd")
const FACE=preload("face.gdshader")
static var cache:={}
const Skull=preload("skull.gd")
static var skulls:={}
var skin:ShaderMaterial
var kind:int
var moving:Array[MeshInstance3D]=[]
var fixed:MeshInstance3D
var phase:=0.
var energy:=1.

func part(tag:String,build:String,args:Array=[])->MeshInstance3D:
 var key:=[build,args]
 if not cache.has(key):
  var g:=Anatomy.new()
  g.callv(build,args)
  cache[key]=g.bake()
 var item:=MeshInstance3D.new()
 item.mesh=cache[key];item.name=tag
 if tag in ["Orbit","Satellite","Lure1","Lure-1"]:
  item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(item)
 return item

func build(branch:int,parts:Dictionary)->void:
 kind=branch
 var key:=Vector2i(kind,parts.crest if kind!=2 else 0)
 if not skulls.has(key):skulls[key]=Skull.new().fill(kind,parts.crest)
 skin=ShaderMaterial.new()
 skin.shader=FACE
 skin.set_shader_parameter("lineage",kind)
 skin.set_shader_parameter("mark",parts.marks)
 skin.set_shader_parameter("eye",parts.eyes)
 skin.set_shader_parameter("pigment",parts.pigment)
 var face:=MeshInstance3D.new()
 face.mesh=skulls[key];face.material_override=skin
 face.name="Face"
 add_child(face)
 match kind:
  0:
   fixed=part("Crown","astra",[parts.crest])
   part("Fins","ears",[parts.fin])
   moving.append(part("Orbit","orbit"))
   for i in 2:moving.append(part("Satellite","pearl"))
  1:
   for s in [-1.,1.]:
    var fin:=part("Fan"+str(int(s)),"fan",[parts.fin,s])
    fin.position=Vector3(s*.109,-.021,-.005)
    moving.append(fin)
  2:
   fixed=part("Bell","bell",[parts.crest])
   for s in [-1.,1.]:
    var lure:=part("Lure"+str(int(s)),"feeler",[parts.fin,s])
    var root:Vector3=[Vector3(.197,.071,.075),Vector3(.171,.083,.066),Vector3(.174,.079,.065)][parts.crest]
    lure.position=Vector3(root.x*s,root.y,root.z)
    moving.append(lure)

func advance(dt:float,clock:float,eyes:Vector2,lids:float,mood:Vector3,talk:float,pace:float,pulse:float)->void:
 var curious:=mood.y
 var shy:=mood.z
 var joy:=mood.x
 energy=1.+.13*sin(clock*2.65)+.8*joy+.61*curious-.55*shy+talk*.52+2.3*pulse
 skin.set_shader_parameter("light_level",energy)
 skin.set_shader_parameter("feeling",mood)
 skin.set_shader_parameter("gaze",eyes)
 skin.set_shader_parameter("blink",lids)
 skin.set_shader_parameter("speaking",talk)
 if fixed:fixed.set_instance_shader_parameter("pulse",energy)
 for node in moving:node.set_instance_shader_parameter("pulse",energy)
 var flutter:=sin(clock*3.2)+pace*.65*sin(clock*8.)
 if kind==0:
  phase=fposmod(phase+dt*(.93+2.78*curious+.84*joy-.59*shy+1.1*pulse),TAU)
  var rail:=moving[0]
  rail.position.y=.095+.006*flutter+.015*curious
  rail.rotation=Vector3(-.248+.031*sin(clock),.117,.242+sin(.72*clock)*.053+eyes.x*.047)
  for i in 2:
   var a:=phase+i*PI
   moving[i+1].position=rail.transform*Vector3(.253*cos(a),0,.215*sin(a))
 elif kind==1:
  for i in 2:
   var s:=1. if i else -1.
   moving[i].rotation=Vector3(.043*flutter,s*(.16+.75*shy-.25*curious+.096*flutter+.31*pace),s*(.04+.25*curious+.13*joy+.11*pulse-.44*shy+.06*flutter))
 else:
  fixed.rotation.x=sin(clock*2.1)*.026
  for i in 2:
   var s:=1. if i else -1.
   moving[i].rotation=Vector3(-.11-.15*pace+.093*sin(3.2*clock+i),0.,s*(.064+.091*joy+.15*curious+.107*flutter+.106*eyes.x*s))
