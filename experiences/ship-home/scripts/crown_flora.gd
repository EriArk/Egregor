# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A closed corolla, spreading sepals and the high ribs growing on the shelves.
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
 elif kind=="fan":
  for branch in 3:
   previous=[]
   var a:=branch*TAU/3.
   var top:=Vector3(2.4*sin(a),6.5+branch*1.43,2.4*cos(a))
   for j in 9:
    var t:=j/8.
    var points:=[]
    var colors:=[]
    for k in 9:
     var dir:=Vector3(sin(k*TAU/8.),0,cos(k*TAU/8.))
     points.append(top*Vector3(t*t,t,t*t)+dir*(.18+.58*pow(1.-t,3.))+Vector3.DOWN*(1.-t))
     colors.append(Color("24223f").lerp(Color("cc6672"),t*t))
    strip(points,colors)
   for layer in 3:
    previous=[]
    for j in 7:
     var t:=j/6.
     var points:=[]
     var colors:=[]
     for k in 25:
      var theta:=k*TAU/24.
      var radius:=(3.1-.48*layer)*t*(.88+.12*sin(6.*theta+.52*layer))
      var height:=.36*layer+.77*t*t+.17*cos(6.*theta)*t
      points.append(top+Vector3(sin(theta)*radius,height,cos(theta)*radius))
      var edge:Color=[Color("f17272"),Color("ffad6e"),GOLD][layer]
      colors.append(Color("482053").lerp(edge,t*t))
     strip(points,colors)
 else:
  # Tall, hooked blades with luminous inner seams. Hollow below the crown.
  for spine in 3:
   previous=[]
   for row in 23:
    var t:=row/22.
    var a:=spine*TAU/3.+t*.83
    var points:=[]
    var colors:=[]
    for col in 9:
     var u:=TAU*col/8.
     var width:=(1.-.91*t)*(.55+.14*cos(t*TAU*3))
     var bend:=.45+3.9*t*t+width*cos(u)
     var y:=-.55+(11.4+spine)*sin(t*1.99)+width*sin(u)
     points.append(Vector3(sin(a)*bend,y,cos(a)*bend))
     var tint:=Color("212547").lerp(Color("398b98"),sin(t*PI))
     if col==4 or row>=21:tint=MINT.lerp(GOLD,t)
     colors.append(tint)
    strip(points,colors)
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

func forest(parent:Node3D,coast,terrain:Array) -> void:
 for kind in ["spire","fan"]:
  var frames:Array[Transform3D]=[]
  for i in 96:
   var a:=i*2.399963
   var size_m:=.5+fposmod(i*.6673,1.33)
   var p:=Vector2.RIGHT.rotated(a)*(51.+fposmod(33.27*i,317.))
   if kind=="fan":
    p=Vector2.RIGHT.rotated(a+.53)*(56.+fposmod(17.18*i,180.))
    size_m*=1.25
   if absf(p.x+30)<21. and p.y>0:continue
   var y:float=coast.shore_height(p,terrain[0],terrain[1],terrain[2])
   if not is_finite(y):continue
   frames.append(Transform3D(Basis(Vector3.UP,a).scaled(Vector3.ONE*size_m),Vector3(p.x,y-.15,p.y)))
  var group:=MultiMeshInstance3D.new()
  var batch:=MultiMesh.new()
  batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=geometry(kind)
  batch.instance_count=frames.size()
  for i in frames.size():batch.set_instance_transform(i,frames[i])
  group.multimesh=batch;group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  parent.add_child(group)
