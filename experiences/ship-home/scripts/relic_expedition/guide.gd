# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Keep the visor and the travelling lights on the same walkable route.
## A straight line to a pump across an ark's open centre is not a route.
const Machine=preload("../relic_machine.gd")
const Dig=preload("../cluster_fields.gd")
const Form=preload("res://addons/avatar/lumi/form.gd")
const X:=Vector3.RIGHT
const U:=Vector3.UP
const Z:=Vector3.BACK
const GOLD:=Color("ffd28b")
const ICE:=Color("8aefd8")
var _trail:Machine
var _pier:Vector3
var _gate:Vector3
var _start:=-1
var _goal:=-1
var _line:=PackedVector3Array()
var _ring:=MeshInstance3D.new()
var _arrows:=MultiMeshInstance3D.new()
var _age:=0.
var _length:=0.

func mount(trail:Machine,spawn:Vector3,gate:Vector3)->void:
 _trail=trail
 _pier=Vector3(spawn.x,0.,spawn.z)
 _gate=gate
 # A segmented halo and inward-pointing leaves distinguish the next
 # interaction from the permanent circular inlays under every landing.
 var g:=Form.new()
 for i in 4:
  var radial:=Z.rotated(U,i*PI*.5)
  var side:=radial.cross(U)
  var arc:=PackedVector3Array()
  for k in range(-5,6):arc.append(radial.rotated(U,.119*k)*1.62)
  g.pipe(arc,.027,GOLD,1.14)
  g.pipe([radial*1.87-side*.14,radial*1.52,radial*1.87+side*.14],.036,GOLD,1.18)
 _ring.mesh=g.bake()
 _ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(_ring)
 var arrow:=Form.new()
 arrow.pipe([X*.24-Z*.17,Z*.08,-X*.24-Z*.17],.035,ICE,1.24)
 var mesh:=MultiMesh.new()
 mesh.transform_format=MultiMesh.TRANSFORM_3D
 mesh.mesh=arrow.bake()
 mesh.instance_count=5
 mesh.visible_instance_count=0
 _arrows.multimesh=mesh
 _arrows.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(_arrows)

func _route(start:int,id:int,tip:Vector3)->void:
 _start=start;_goal=id
 var node:=id
 if id>=_trail.nodes.size():
  var j:=id-_trail.nodes.size()
  node=_trail.circuit[j] if j<2 else _trail.stops.crown
 _line=_trail.guide.get_point_path(start,node)
 # Stop before the centre of the hull and turn onto the boarding mark.
 if id==0:
  while not _line.is_empty() and _line[-1].z<9.:_line.resize(_line.size()-1)
  _line.append(_pier)
  _line.append(_gate)
 elif node!=id:_line.append(tip)
 _length=0.
 for i in range(1,_line.size()):_length+=_line[i-1].distance_to(_line[i])
 _ring.position=tip+U*.14
 _ring.visible=id!=0

func mark(at:Vector3,id:int,tip:Vector3)->Vector3:
 var start:=_trail.nearest(_pier if at.z<9. else at)
 if start!=_start or id!=_goal:_route(start,id,tip)
 if id==0 and at.z<=9.:return _gate
 if at.z<8. and at.distance_squared_to(_pier)>5.5:return _pier
 # Straight causeways keep their real endpoint. Stop at junctions and
 # limit a bend to about 8 degrees. Following a constantly moving
 # waypoint cuts further inside the curve than one isolated chord.
 # Include the nearest segment. Skipping it turns onto an outgoing
 # branch several metres before reaching an excavation's threshold.
 if _line.size()<3:return tip
 var first:=_line[0].direction_to(_line[1])
 # Coming back from a scan plinth, rejoin the centre line before
 # aiming down a long, narrow bridge from the edge of the dais.
 # Look ahead far enough to keep the bearing in view on disembarking.
 var drifting:=absf((at-_line[0]).dot(first.cross(U)))>1.25
 for k in range(1,_line.size()-1):
  var dir:=_line[k].direction_to(_line[k+1])
  if first.dot(dir)<.99 or (drifting and at.distance_squared_to(_line[k])>=36.):return _line[k]
 return tip

# The visor points to the next bend, but names the final control. Start
# from the next vertex to keep the readout smooth as the nearest one changes.
func remaining(at:Vector3,marker:Vector3)->float:
 if _line.size()<2 or (_goal==0 and at.z<=9.):return at.distance_to(marker)
 return at.distance_to(_line[1])+(_length-_line[0].distance_to(_line[1]))

func advance(dt:float,at:Vector3)->void:
 _age=fmod(_age+dt,60.)
 _ring.rotation.y=_age*PI/6.
 _ring.set_instance_shader_parameter("pulse",1.28+.33*sin(_age*PI))
 var count:=0
 var mesh:=_arrows.multimesh
 if _line.size()>1 and (_goal!=0 or at.z>9.):
  # Anchor the animation at the end of the path, so changing nearest
  # vertices never makes an entire row jump back toward the visitor.
  var d:=fposmod(_length+_age*2.,3.)
  for i in range(1,_line.size()):
   var a:=_line[i-1];var b:=_line[i]
   var length:=a.distance_to(b)
   var dir:=a.direction_to(b)
   while d<length and count<mesh.instance_count:
    var p:=a+dir*d
    if p.distance_squared_to(_line[-1])>5.5 and p.distance_squared_to(at)>2.:
     mesh.set_instance_transform(count,Transform3D(Basis(U.cross(dir),U,dir),p+U*.122))
     count+=1
    d+=3.
   if count>=mesh.instance_count:break
   d-=length
 mesh.visible_instance_count=count
