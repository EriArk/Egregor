# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A reusable, non-colliding set of pad marks. The fittings are expressed
## in the local frame of the actual pad, including the orchard meadow.
const AQUA:=Color("5de2ca")
const GOLD:=Color("f5ca74")
var group:Node3D
var ink:StandardMaterial3D
var number:Label3D
var model:=""

# Project the four existing gravity streams onto the support surface. The
# ship and the pad controller use the same geometry, including Bison C6.
static func feet(f)->Array[Vector3]:
 var result:Array[Vector3]=[]
 for i in 4:
  var mount:=Vector3(3.92,f.GROUND_Y,-3.72 if i<2 else 4.24)
  if i%2==0:mount.x*=-1.
  if f.hull_type==f.Fleet.INDUSTRIAL:
   mount=preload("bison.gd").FOOT*Vector3(-1 if i%2==0 else 1,1,-1 if i<2 else 1)
   mount.y=f.GROUND_Y
  result.append(mount)
 return result

func off()->void:
 if group:group.hide()

func show_pad(f,position:Vector3,frame:Basis,station:bool,blocked:bool)->void:
 if not f.art or not f.is_inside_tree():return
 if not group or model!=f.hull_type:_build(f)
 group.transform=Transform3D(frame,position)
 var colour:=GOLD if blocked else AQUA
 ink.albedo_color=colour;ink.emission=colour
 number.visible=station
 group.show()

func _build(f)->void:
 if group:group.hide();group.queue_free()
 model=f.hull_type
 group=Node3D.new();f.add_child(group)
 var art=f.art
 var center:Vector3=Vector3.UP*(f.GROUND_Y+.16)
 for at in feet(f):
  var path:Array[Vector3]=[]
  for i in 25:path.append(at+Vector3.UP*.16+Vector3.FORWARD.rotated(Vector3.UP,TAU*i/24.)*.57)
  art.tube(group,path,.047,AQUA,true)
 for quadrant in 4:
  var arc:Array[Vector3]=[]
  for i in 13:
   var angle:=quadrant*PI*.5+.13+i*.109
   arc.append(center+Vector3.FORWARD.rotated(Vector3.UP,angle)*7.)
  art.tube(group,arc,.073,AQUA,true)
 for i in 3:
  var nose:Vector3=center+Vector3.FORWARD*(3.6+i*.81)
  for sign_side in [-1,1]:
   art.beam(group,nose,nose+Vector3(sign_side*1.32,0,.54),.078,AQUA,true)
   art.beam(group,center+Vector3(sign_side*2.6,0,3.+i),center+Vector3(sign_side*2.6,0,3.54+i),.073,AQUA,true)
 art.batch_static(group)
 ink=art.material(AQUA,true).duplicate()
 for part:MeshInstance3D in group.find_children("*","MeshInstance3D",true,false):
  part.material_override=ink;part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 number=Label3D.new();group.add_child(number)
 number.position=center;number.rotation.x=-PI*.5;number.text="01"
 number.pixel_size=.038;number.font_size=127;number.outline_size=4;number.modulate=GOLD
