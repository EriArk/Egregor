# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A closed corolla, spreading sepals and airborne creatures.
## All leaves in a whorl share one mesh. No individual petal scripts or lights.
const Bloom=preload("res://scripts/crown_bloom.gd")
const GOLD:=Color("ffdd82")
const MINT:=Color("84ffcf")
const SAP:=Bloom.COLORS
var meshes:={}
var pen:SurfaceTool
var previous:Array

func strip(points:Array,colors:Array) -> void:
 if not previous.is_empty():
  for i in points.size()-1:
   for j in [0,1,2,2,1,3]:
    var index:int=i+(j%2)
    var c:Color=colors[index] if j>=2 else previous[1][index]
    pen.set_color(c.srgb_to_linear())
    pen.add_vertex(points[index] if j>=2 else previous[0][index])
 previous=[points,colors]

func whorl(count:int,height:float,radius:float,tip:float,phase:float,base:Color,edge:Color) -> void:
 for petal in count:
  previous=[]
  var a:=TAU*petal/count+phase
  var shade:=.84+.16*cos(a+1.)
  for row in 13:
   var t:=row/12.
   var spread:=pow(maxf(.001,sin(PI*t)),.77)
   var points:=[]
   var colors:=[]
   for col in 9:
    var u:=(col-4)*.25
    var theta:=a+u*spread*4.1/count+t*.38
    var r:=radius*(.09+spread*(.92-.13*u*u))+tip*t
    var y:=t*height+.32*spread*(1.-.72*u*u)+.09*sin(a*3.)*t
    points.append(Vector3(sin(theta)*r,y,cos(theta)*r))
    var tone:=base.lerp(edge,.10+.87*t*t)
    tone=tone.lightened(.22 if col==4 else (.085 if col%2==0 else 0.))
    if col in [0,8] or row==12:tone=tone.lerp(GOLD if height>1. else MINT,.62)
    colors.append(tone.darkened(1.-shade))
   strip(points,colors)

func geometry(kind:String) -> Mesh:
 if meshes.has(kind):return meshes[kind]
 pen=SurfaceTool.new();pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 if kind.begins_with("bud"):
  var index:=int(kind.right(1))
  var core:Color=[Color("a52266"),Color("61319c"),Color("106994")][index]
  whorl(6,3.65,.85,.02,0,core,GOLD)
  whorl(8,3.46,1.24,.07,.3,core.darkened(.32),SAP[index])
  whorl(7,2.37,1.13,.69,0,Color("331648"),SAP[index])
 elif kind=="leaves":
  whorl(10,.42,1.04,2.2,.15,Color("102445"),Color("269e93"))
  whorl(7,1.15,.85,1.66,.38,Color("183253"),MINT)
 elif kind=="moth":
  for side in [-1.,1.]:
   for wing in 2:
    previous=[]
    for row in 10:
     var t:=row/9.
     var v:=sin(t*PI)
     var root:=Vector3(side*(.22+t*(1.02-.32*wing)),.1+(.78-1.39*wing)*t,-.1-.54*t*t)
     var points:=[]
     var tones:=[]
     for col in 5:
      var k:=(col-2)*.5
      points.append(root+Vector3(-side*.14*k*v,.34*k*v,.22*absf(k)*v))
      tones.append(Color("151f4b").lerp(Color("ff5384") if col!=2 else GOLD,t*t))
     strip(points,tones)
 var mat:=StandardMaterial3D.new()
 mat.vertex_color_use_as_albedo=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 pen.set_material(mat)
 meshes[kind]=pen.commit()
 return meshes[kind]

func part(parent:Node3D,kind:String) -> MeshInstance3D:
 var node:=MeshInstance3D.new()
 node.name=kind;node.mesh=geometry(kind);node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(node)
 return node

func flower(parent:Node3D,id:int,fx) -> Node3D:
 var node:=Node3D.new();parent.add_child(node)
 var foot:=Vector3.DOWN*1.3
 part(node,"leaves").position=foot
 var bud:=part(node,"bud"+str(Bloom.primary(id)));bud.name="bud";bud.position=foot
 for i in 7:
  var a:=TAU*i/7.+id
  var p:=Vector3(sin(a)*1.53,1.1+.6*sin(a*2.),cos(a)*1.53)
  fx.part(node,"orb",p,Vector3.ONE*(.06+.05*cos(a)),GOLD)
 node.scale=Vector3.ONE*.12
 node.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(node,"scale",Vector3.ONE,.62)
 return node

func release(node:Node3D,fx,id:int) -> void:
 var bud:=node.get_node("bud")
 var t:=node.create_tween().set_parallel()
 t.tween_property(bud,"scale",Vector3(1.47,.12,1.47),.34).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
 for i in 6:
  var a:=TAU*i/6.
  var gem=fx.part(node,"orb",Vector3.DOWN*.6,Vector3(.28,.46,.28),SAP[(i%2+Bloom.primary(id))%3])
  var goal:=Vector3(1.7*sin(a),.56+.49*sin(a*3.2),1.7*cos(a))
  t.tween_property(gem,"position",goal,.52).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
  t.tween_property(gem,"position",Vector3.UP*2.,.58).set_delay(.86)
 t.tween_property(node,"scale",Vector3.ONE*.01,.5).set_delay(1.26)
 t.chain().tween_callback(node.queue_free)
