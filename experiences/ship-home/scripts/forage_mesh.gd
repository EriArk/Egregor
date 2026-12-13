# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One shared mesh per feeding site. Exposed fruit shrinks after feeding.
static func plant(berry:Color,reef:bool)->ArrayMesh:
 var pen:=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 var leaf:=Color("2b827d") if reef else Color("427e42")
 var top:=Color("83dac6") if reef else Color("acbd55")
 for i in 8:
  var a:=i*2.4
  var d:=Vector3(sin(a),0.,cos(a))
  var side:=d.cross(Vector3.UP)*.046
  var crown:=d*(.19+.04*sin(i))+Vector3.UP*(.15+.072*cos(3*i))
  var heart:=crown*.58+Vector3.UP*.045
  for signum in [-1.,1.]:
   var edge:Vector3=heart+side*signum-Vector3.UP*.03
   for v:Vector3 in [Vector3.ZERO,heart,edge,edge,heart,crown]:
    pen.set_color(leaf.lerp(top,v.y*3.));pen.add_vertex(v)
 for i in 3:
  var center:=Vector3(.053*cos(i*2.1),.125+.04*i,.053*sin(i*2.1))
  var tip:=center+Vector3.UP*.077
  var root:=center-Vector3.UP*.066
  for j in 6:
   var a:=center+Vector3.RIGHT.rotated(Vector3.UP,TAU*j/6.)*.052
   var b:=center+Vector3.RIGHT.rotated(Vector3.UP,TAU*(j+1)/6.)*.052
   for v:Vector3 in [root,a,b,tip,b,a]:
    pen.set_color(berry.lightened(.32) if v==tip else berry.darkened(.2));pen.add_vertex(v)
 var ink:=StandardMaterial3D.new()
 ink.vertex_color_use_as_albedo=true;ink.cull_mode=BaseMaterial3D.CULL_DISABLED
 pen.set_material(ink);pen.generate_normals()
 return pen.commit()
