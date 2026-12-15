# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A clinker-built hull, raised prow and curved, battened lateen sail. Build
## once per rig. Each boat rocks as a single object without a physics process.
const Kit=preload("res://scripts/island_settlement.gd")
const DARK:="354a50"
const OAK:="895333"
const LIGHT:="ffe5ab"
const BRASS:="dda253"
const U:=Vector3.UP
var pen:=SurfaceTool.new()
var kit:=Kit.new()

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,dye:String) -> void:
 for p in [a,b,c,a,c,d]:
  pen.set_color(Color(dye).srgb_to_linear())
  pen.add_vertex(p)

func timber(a:Vector3,b:Vector3,r:float,color:String) -> void:
 kit.tube(Transform3D.IDENTITY,a,b,r,color)

func plank(p:Vector3,extent:Vector3,tint:String) -> void:
 kit.part(Transform3D.IDENTITY,p,extent,tint)

func hull(t:float,side:float,band:int) -> Vector3:
 var rim:=.52+.24*pow(t,4.)+.17*t
 var r:=.972*(1.-.965*pow(absf(t),2.4))*(1.-.084*t)
 var scale_x:float=[.28,.76,.92,1.,1.,1.019][band]
 var h:float=[-.41,-.045,.12,rim-.18,rim-.062,rim][band]
 return Vector3(side*r*scale_x,h,t*2.87)

func sail(s:float,t:float) -> Vector3:
 var span:=s*(1.-t*.964)
 return Vector3(.08+span*2.21,.89+t*3.35+span*.4,.43+span*.94+.31*sin(PI*s)*(1.-t))

func build(art:ShipInterior,dye:String,flying:bool) -> Node3D:
 var root:=Node3D.new();root.name="FishingSkiff"
 pen.begin(Mesh.PRIMITIVE_TRIANGLES);pen.set_smooth_group(-1)
 for i in 14:
  var a:=i/7.-1.;var b:=(i+1)/7.-1.
  for side:float in [-1,1]:
   for band in 5:
    quad(hull(a,side,band),hull(b,side,band),hull(b,side,band+1),hull(a,side,band+1),[DARK,LIGHT,dye,DARK,BRASS][band])
   timber(hull(a,side,5),hull(b,side,5),.045,OAK)
  quad(hull(a,1,4),hull(b,1,4),hull(b,-1,4),hull(a,-1,4),OAK if i%2 else "a97146")
 for z in [-1.21,-.61,.47,1.22]:
  plank(Vector3(0,.56,z),Vector3(1.54,.07,.26),LIGHT)
 for side:float in [-1,1]:
  for z in [-1.39,-.79,-.19]:
   var p:=Vector3(.52*side,.617,z)
   timber(p,p+U*.31,.232,DARK)
   timber(p+U*.29,p+U*.345,.254,BRASS)
  for i in 3:
   var p:=Vector3(side*(1.-.049*i),.32,.04+i*.464)
   timber(p,p-U*.29,.105,LIGHT)
   timber(p+U*.21,p,.017,DARK)
 var head:=Vector3(0,4.41,.43)
 timber(Vector3(0,.48,.43),head,.051,OAK)
 for z in [2.78,-2.65]:timber(Vector3(0,.68,z),head,.014,LIGHT)
 timber(head,head+U*.29,.032,DARK)
 plank(head+U*.235,Vector3(.12,.147,.12),"ffda94")
 if flying:
  for j in 9:
   var t:=j/9.;var top:=(j+1)/9.
   for i in 7:
    var s:=i/7.;var r:=(i+1)/7.
    quad(sail(s,t),sail(r,t),sail(r,top),sail(s,top),dye if j in [1,2,5] else LIGHT)
    if j%3==0:timber(sail(s,t),sail(r,t),.019,OAK)
  timber(sail(1.,0),head,.024,DARK)
 else:
  for side:float in [-1,1]:
   var foot:=Vector3(side*.72,.49,-.95)
   timber(foot,foot+U*1.01,.038,OAK)
   timber(foot+Vector3(0,1.01,-.5),Vector3(0,2.9,.43),.012,LIGHT)
  plank(Vector3(0,1.5,-.95),Vector3(1.64,.085,1.51),dye)
  for i in 6:plank(Vector3(-.75+.3*i,1.55,-.95),Vector3(.076,.022,1.52),LIGHT)
  timber(head-U*1.83,head-U*.29,.117,dye)
  for i in 4:timber(head-U*(.39+i*.41),head-U*(.45+i*.41),.129,LIGHT)
 pen.generate_normals()
 var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.roughness=.8
 pen.set_material(mat)
 # The interior batcher processes MeshInstance3D nodes. A one-instance batch
 # keeps the hull, rigging and cargo together when the tide moves the parent.
 var v:=MultiMeshInstance3D.new();v.multimesh=MultiMesh.new()
 v.multimesh.transform_format=MultiMesh.TRANSFORM_3D;v.multimesh.mesh=pen.commit()
 v.multimesh.instance_count=1;v.multimesh.set_instance_transform(0,Transform3D.IDENTITY)
 root.add_child(v)
 kit.body.free()
 kit.flush(root,art,206.)
 return root
