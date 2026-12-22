# SPDX-License-Identifier: GPL-3.0-or-later
# Reed ferry builder. Curved geometry and filleted pressed panels share one
# opaque mesh. UV and UV2 hold metalness, enamel and finish per vertex.
extends RefCounted

const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const I:=Basis.IDENTITY

# Display colour, perceptual roughness, metalness, coating, emission in lux.
const FAMILY:={
 "sea":1,"pool":1,"depth":1,"border":1,"keel":1,
 "pearl":2,"age":2,
 "brass":3,"lightgold":3,"rim":3,"bronzite":3,"smoke":3,"copper":3,"steel":3,
 "wood":4,"cocoa":4,"elder":4,"chestnut":4,
 "butter":5,"leather":5,"tan":5,
 "awning":6,"twill":6,
 "apple":7,"honey":7,"leaf":7,
}
const SWATCH:={
 "apple":[Color("c84a28"),.36,.05,.34,0.],
 "honey":[Color("dd992e"),.38,.032,.31,0.],
 "leaf":[Color("659639"),.61,.0,.08,0.],
 "awning":[Color("ac623c"),.82,.0,.0,0.],
 "twill":[Color("2b504a"),.79,.0,.0,0.],
 "sea":[Color("23554c"),.31,.23,.9,0.],
 "pool":[Color("538775"),.27,.29,.95,0.],
 "depth":[Color("1c3d36"),.36,.35,.72,0.],
 "border":[Color("254545"),.27,.56,.3,0.],
 "keel":[Color("173138"),.44,.3,.3,0.],
 "pearl":[Color("ece0cb"),.32,.18,1.,0.],
 "age":[Color("d8c294"),.38,.11,.8,0.],
 "toffee":[Color("a67a52"),.40,.23,.6,0.],
 "brass":[Color("efaf59"),.3,.72,.62,0.],
 "lightgold":[Color("ffda89"),.25,.64,.45,0.],
 "copper":[Color("b86934"),.29,.69,.75,0.],
 "rim":[Color("a57243"),.34,.73,.42,0.],
 "smoke":[Color("82684c"),.42,.50,.35,0.],
 "bronzite":[Color("554235"),.32,.53,.23,0.],
 "steel":[Color("aaaba6"),.32,.69,.25,0.],
 "dark":[Color("272426"),.60,.1,.16,0.],
 "black":[Color("11151a"),.52,.1,.14,0.],
 "umber":[Color("24180f"),.52,.04,.32,0.],
 "cocoa":[Color("754429"),.57,.05,.17,0.],
 "leather":[Color("b6552b"),.45,.07,.28,0.],
 "butter":[Color("ce874c"),.46,.12,.43,0.],
 "tan":[Color("e7a55d"),.50,.03,.29,0.],
 "elder":[Color("b47544"),.38,.1,.33,0.],
 "chestnut":[Color("804430"),.47,.13,.36,0.],
 "wood":[Color("964a28"),.43,.12,.3,0.],
 "lens":[Color("17303b"),.1,.27,.9,0.],
 "diffuser":[Color("ffeab9"),.26,.15,.5,1.09],
 "lit":[Color("ffad54"),.24,.16,.52,2.7],
 "warm":[Color("ffe1a6"),.32,.05,.4,3.1],
 "number":[Color("ffb84d"),.32,.1,.63,4.3],
 "cool":[Color("7deeeb"),.23,.16,.34,2.4],
 "red":[Color("fe6b3c"),.26,.18,.51,1.5],
 "teal":[Color("3bcba6"),.30,.13,.38,1.5],
 "glass":[Color("6898a2"),.14,.18,.5,0.],
 "railglass":[Color("658f96"),.12,.39,.54,0.],
}

class Batch:
 var pos:=PackedVector3Array()
 var normals:=PackedVector3Array()
 var colors:=PackedColorArray()
 var coats:=PackedVector2Array()
 var controls:=PackedVector2Array()
 var tri:=PackedInt32Array()

 func vertex(p:Vector3,n:Vector3,c:Color,u:Vector2,v:Vector2)->void:
  pos.append(p)
  normals.append(n)
  colors.append(c)
  coats.append(u)
  controls.append(v)

 func face(a:int,b:int,c:int)->void:
  var cross:Vector3=(pos[b]-pos[a]).cross(pos[c]-pos[a])
  if cross.length_squared()<1e-19:return
  tri.append(a)
  if cross.dot(normals[b]+normals[a]+normals[c])<0.:
   tri.append(b);tri.append(c)
  else:
   tri.append(c);tri.append(b)

 func panel(a:int,b:int,c:int,d:int)->void:
  face(a,b,c)
  face(a,c,d)

 func finish()->MeshInstance3D:
  var data:=[]
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX]=pos
  data[Mesh.ARRAY_NORMAL]=normals
  data[Mesh.ARRAY_COLOR]=colors
  data[Mesh.ARRAY_TEX_UV]=coats
  data[Mesh.ARRAY_TEX_UV2]=controls
  data[Mesh.ARRAY_INDEX]=tri
  # The offline importer provides indexed levels of detail. Compress
  # positions, normals and the two material coordinate sets in the pack.
  var source:=ImporterMesh.new()
  source.add_surface(Mesh.PRIMITIVE_TRIANGLES,data,[],{},null,"",Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
  source.generate_lods(60.,25.,[])
  var mesh:=source.get_mesh()
  var mi:=MeshInstance3D.new()
  mi.mesh=mesh
  return mi

var skin:=Batch.new()
var windows:=Batch.new()
var b:Batch=skin
var base:=Transform3D.IDENTITY
var stack:Array[Transform3D]=[]
var color:Color
var u:Vector2
var v:Vector2

func local(p:Vector3,r:=I)->void:
 stack.push_back(base)
 base=base*Transform3D(r,p)

func pop()->void:base=stack.pop_back()

func finish(parent:Node3D,part:String)->void:
 if not skin.tri.is_empty():
  var mi:=skin.finish()
  mi.name=part
  parent.add_child(mi)
 if not windows.tri.is_empty():
  var mi:=windows.finish()
  mi.name=part+"Glass"
  mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  parent.add_child(mi)
 skin=Batch.new()
 windows=Batch.new()
 b=skin

func use(key:String,shade:=1.)->void:
 var paint:Array=SWATCH[key]
 color=paint[0].srgb_to_linear()*shade
 color.a=float(FAMILY.get(key,0))/8.
 u=Vector2(paint[1],paint[2])
 v=Vector2(paint[3],paint[4])
 b=windows if key=="glass" or key=="railglass" else skin

func vert(pos:Vector3,n:Vector3,light:=1.)->void:
 b.vertex(base*pos,base.basis*n,Color(color*light,color.a),u,v)

# Loft in either direction around an arbitrary channel. Closed rows give
# seamless wraps, closed columns allow a section with no exposed edges.
func grid(rows:Array,key:String,side:=1.,wrap:=false,back:=false,shade:=1.)->void:
 use(key,shade)
 var id:=b.pos.size()
 var h:=rows.size()
 var w:int=rows[0].size()
 for j in h:
  var next:int=(j+1)%h if back else mini(j+1,h-1)
  var prev:int=(j-1+h)%h if back else maxi(j-1,0)
  for i in w:
   var ip:= (i+w-1)%w if wrap else maxi(0,i-1)
   var ii:= (i+1)%w if wrap else mini(w-1,i+1)
   var p:Vector3=rows[j][i]
   var tang:Vector3=(rows[j][ii]-p).normalized()+(p-rows[j][ip]).normalized()
   var up:Vector3=(rows[next][i]-p).normalized()+(p-rows[prev][i]).normalized()
   var n:Vector3=tang.cross(up)
   if n.length_squared()<1e-9:n=Y
   vert(p,n.normalized()*side)
 for j in h:
  var next:int=(j+1)%h if back else mini(j+1,h-1)
  for i in w:
   var ii:= (i+1)%w if wrap else mini(w-1,i+1)
   var a:=id+j*w+i
   if j!=next and i!=ii:b.panel(a,id+j*w+ii,id+next*w+ii,id+next*w+i)

func disk(points:PackedVector3Array,key:String,normal:Vector3,shade:=1.)->void:
 use(key,shade)
 var start:=b.pos.size()
 var centre:=Vector3.ZERO
 for xy in points:centre+=xy
 vert(centre/points.size(),normal)
 for point in points:vert(point,normal)
 for i in points.size():b.face(start,start+1+i,start+1+(i+1)%points.size())

# A pressed panel in the local XY plane. The edge rolls into the faces.
func box(pos:Vector3,size:Vector3,key:String,r:=.0,edge:=.0,rot:=I,steps:=3,shade:=1.)->void:
 use(key,shade)
 var w:=size.x*.5
 var h:=size.y*.5
 var d:=size.z*.5
 var xf:=base*Transform3D(rot,pos)
 if r<=.0001:
  for j in 3:
   var normal:=Vector3.ZERO
   normal[j]=1.
   var right:=Vector3.ZERO
   right[(j+1)%3]=size[(j+1)%3]*.5
   var up:=Vector3.ZERO
   up[(j+2)%3]=size[(j+2)%3]*.5
   for side in [1.,-1.]:
    var start:=b.pos.size()
    var n:Vector3=normal*side
    var center:=n*size[j]*.5
    for p in [center-right-up,center+right-up,center+right+up,center-right+up]:
     b.vertex(xf*p,xf.basis*n,color,u,v)
    b.panel(start,start+1,start+2,start+3)
  return
 r=minf(r,minf(w,h)*.999)
 edge=minf(minf(edge,r*.95),d*.97)
 # A 6 mm radius doesn't need as many facets as a door. Preserve smooth
 # normals but keep rounded toe plates, piping and upholstery inexpensive.
 steps=mini(steps,1 if r<.016 else 2 if r<.041 else 3 if r<.079 else steps)
 if edge<.0048:edge=.0
 var loops:=[]
 if edge<.0001:
  loops=[[-d,0.,1.,0.],[d,0.,1.,0.]]
 elif edge<.031:
  loops=[[-d,edge,0.,-1.],[-d+edge,.0,1.,0.],[d-edge,.0,1.,0.],[d,edge,.0,1.]]
 else:
  loops=[[-d,edge,0.,-1.],[-d+.2929*edge,.2929*edge,.7071,-.7071],[-d+edge,.0,1.,0.],[d-edge,.0,1.,0.],[d-.2929*edge,.2929*edge,.7071,.7071],[d,edge,.0,1.]]
 var count:=4*(steps+1)
 var origin:=b.pos.size()
 var offset:=PackedVector3Array()
 var directions:=PackedVector3Array()
 for j in 4:
  var o:=Vector3(w-r if j==0 or j==3 else r-w,h-r if j<2 else r-h,0)
  for i in steps+1:
   var a:float=(j+float(i)/steps)*PI*.5
   offset.append(o)
   directions.append(Vector3(cos(a),sin(a),0.))
 for s in loops:
  for i in count:
   var normal:Vector3=directions[i]*s[2]+Z*s[3]
   var at:Vector3=offset[i]+directions[i]*(r-s[1])+Z*s[0]
   b.vertex(xf*at,xf.basis*normal,color,u,v)
 for j in loops.size()-1:
  var start:=origin+j*count
  for i in count:
   var next:=(i+1)%count
   b.panel(start+i,start+next,start+count+next,start+count+i)
 for side in [0,loops.size()-1]:
  var a:int=origin+side*count
  if edge<.0001:
   var kz:=b.pos.size()
   for i in count:b.vertex(b.pos[a+i],xf.basis.z*(1. if side else -1.),color,u,v)
   a=kz
  for i in range(1,count-1):b.face(a,a+i,a+i+1)

func rod(a:Vector3,c:Vector3,r:float,key:String,sides:=10,end_radius:=-1.,shade:=1.)->void:
 use(key,shade)
 sides=mini(sides,6 if r<.009 else 7 if r<.02 else sides)
 var f:=(c-a).normalized()
 if f.is_zero_approx():return
 var left:=f.cross(Y if absf(f.y)<.91 else X).normalized()
 var top:=f.cross(left)
 var start:=b.pos.size()
 if end_radius<=0.:end_radius=r
 var slope:=(r-end_radius)/a.distance_to(c)
 for i in sides:
  var theta:=TAU*i/sides
  var n:=cos(theta)*left+sin(theta)*top
  var nn:=(n+f*slope).normalized()
  vert(a+n*r,nn)
  vert(c+n*end_radius,nn)
  vert(a+n*r,-f)
  vert(c+n*end_radius,f)
 for i in sides:
  var j:=start+i*4
  var k:=start+(i+1)%sides*4
  b.panel(j,j+1,k+1,k)
  if i>0 and i<sides-1:
   b.face(j+2,k+2,start+2);b.face(j+3,k+3,start+3)

func tube(path:PackedVector3Array,r:float,key:String,closed:=false,sides:=7,shade:=1.)->void:
 if path.size()<2:return
 sides=mini(sides,4 if r<.007 else 5 if r<.014 else 6 if r<.026 else sides)
 use(key,shade)
 var id:=b.pos.size()
 var n:=path.size()
 var left:=Vector3.ZERO
 for i in n:
  var next:=(i+1)%n if closed else mini(n-1,i+1)
  var prev:=(i+n-1)%n if closed else maxi(0,i-1)
  var f:=((path[next]-path[i]).normalized()+(path[i]-path[prev]).normalized()).normalized()
  if i==0:left=f.cross(Y if absf(f.y)<.94 else X).normalized()
  var top:=f.cross(left).normalized()
  left=top.cross(f)
  for j in sides:
   var theta:=TAU*j/sides
   var nn:=cos(theta)*left+sin(theta)*top
   vert(path[i]+nn*r,nn)
 for i in (n if closed else n-1):
  for j in sides:
   var off:=id+i*sides
   var nn:=id+(i+1)%n*sides
   b.panel(off+j,off+(j+1)%sides,nn+(j+1)%sides,nn+j)

func loop(size:Vector2,r:float,steps:=5)->PackedVector3Array:
 var path:=PackedVector3Array()
 for i in 4:
  var pivot:=Vector3(size.x*.5-r if i==0 or i==3 else r-size.x*.5,size.y*.5-r if i<2 else r-size.y*.5,0.)
  for j in steps+1:
   var a:float=(i+float(j)/steps)*PI*.5
   path.append(pivot+Vector3(cos(a),sin(a),0)*r)
 return path

func rim(pos:Vector3,size:Vector2,r:float,t:float,key:String,rot:=I,steps:=4,sides:=7)->void:
 var path:=loop(size,r,mini(steps,2 if r<.05 else 3 if r<.131 else steps))
 for i in path.size():path[i]=rot*path[i]+pos
 tube(path,t,key,true,sides)

# Low-profile rivet with smooth conical bevel.
func rivet(pos:Vector3,n:Vector3,key:="brass",r:=.018)->void:
 use(key)
 var t:=n.cross(Y if absf(n.y)<.9 else X).normalized()
 var s:=t.cross(n)
 var index:=b.pos.size()
 vert(pos+n*r*.42,n)
 for i in 7:
  var a:float=i*TAU/7.
  var spoke:=t*cos(a)+s*sin(a)
  vert(pos+spoke*r,(spoke+n*.55).normalized())
 for i in 7:b.face(index,index+1+i,index+1+(i+1)%7)
