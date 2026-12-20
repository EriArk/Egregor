# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Offline pattern cutter for chubriki. Coordinates in millimetres. All material
## IDs on a piece use the same surface. No per-resident meshing on the main thread.
const RIG=preload("../../godot/chubriki/rig.gd")
const U=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
enum { SKIN, SHIRT, COAT, TRIM, PANTS, LEATHER, GOLD, EDGE, LINEN, DARK, CORD, CLAY,
 LEAF, SEED, BLOOM, EARTH, TEAL, INK, RUBBER, SAND }
enum { PLAIN, WEAVE, HERRING, HIDE, ALLOY, VELVET, TERRA, SUEDE, HAIR }
var pos:=PackedVector3Array()
var normals:=PackedVector3Array()
var uv:=PackedVector2Array()
var dyes:=PackedColorArray()
var idx:=PackedInt32Array()
var bones:=PackedInt32Array()
var weights:=PackedFloat32Array()
var bone:=0
var other:=0
var mix_amount:=0.
var skin_weights:Callable
var cloth:=false
var tint:=SHIRT
var kind:=WEAVE
var tone:=1.
var gleam:=0.
var space:=Transform3D.IDENTITY

func paint(color:int,texture:=PLAIN,value:=1.,shine:=0.) -> void:
 tint=color;kind=texture;tone=value;gleam=shine

func bind(i:int,j:=-1,mix:=0.) -> void:
 cloth=false
 bone=i;other=i if j<0 else j;mix_amount=mix
 skin_weights=Callable()

func follow(fn:Callable,hem:=false) -> void:
 cloth=hem
 skin_weights=fn

func vertex(at:Vector3,st:=Vector2.ZERO,shade:=1.) -> void:
 at=space*at
 if skin_weights.is_valid():
  var links:Vector3=skin_weights.call(at)
  bone=int(links.x);other=int(links.y);mix_amount=links.z
 pos.append(at*.001)
 normals.append(Vector3.ZERO)
 uv.append(st)
 dyes.append(Color(float(tint)/255.,float(kind)/255.,clampf(shade*tone*.67,0.,1.),gleam))
 if cloth and at.y<398.:
  # Four controls preserve the folds across the lap. Binding the middle of
  # a continuous apron to two opposing thighs would split it with each step.
  var j:=RIG.CLOTH
  while j+4<RIG.JOINTS.size() and at.y<RIG.JOINTS[j+2][3]:j+=2
  var u:=clampf(inverse_lerp(float(RIG.JOINTS[j][3]),float(RIG.JOINTS[j+2][3]),at.y),0.,1.)
  var v:=smoothstep(-78.,62.,at.z)
  bones.append(j);bones.append(j+1);bones.append(j+2);bones.append(j+3)
  weights.append(v*(1.-u));weights.append((1.-v)*(1.-u));weights.append(v*u);weights.append((1.-v)*u)
  return
 bones.append(bone);bones.append(other);bones.append(0);bones.append(0)
 weights.append(1.-mix_amount);weights.append(mix_amount);weights.append(0.);weights.append(0.)

func tri(a:int,b:int,c:int) -> void:
 var normal:=(pos[c]-pos[a]).cross(pos[b]-pos[a])
 if normal.length_squared()<1.e-22:return
 idx.append(a);idx.append(b);idx.append(c)
 normals[a]+=normal;normals[b]+=normal;normals[c]+=normal

func strip(a:int,b:int,cols:int,closed:=true,flip:=false) -> void:
 for i in cols if closed else cols-1:
  var j:=(i+1)%cols
  if flip:
   tri(a+i,a+j,b+i);tri(a+j,b+j,b+i)
  else:
   tri(a+i,b+i,a+j);tri(a+j,b+i,b+j)

func join(cols:int,closed:=true,flip:=false) -> void:
 var end:=pos.size()
 strip(end-2*cols,end-cols,cols,closed,flip)

static func sc(q:float,k:float) -> float:
 return signf(q)*pow(absf(q),k) if k!=1. else q

func ring(p:Vector3,x:Vector3,z:Vector3,n:int,square:=1.,ao:=1.) -> void:
 for i in n:
  var a:=TAU*i/n
  var spot:=p+x*sc(sin(a),square)+z*sc(cos(a),square)
  vertex(spot,Vector2(spot.x+.38*spot.z,spot.y),ao)

func ell(p:Vector3,r:Vector3,b:=Basis.IDENTITY,n:=16,sq:=1.) -> void:
 var rows:=maxi(5,n/2)
 for i in rows+1:
  var a:=PI*(float(i)/rows-.5)
  var w:=maxf(.0001,sc(cos(a),sq))
  ring(p+b.y*r.y*sc(sin(a),sq),b.x*r.x*w,b.z*r.z*w,n,sq,lerpf(.84,1.,float(i)/rows))
  if i:join(n)

func slab(p:Vector3,r:Vector3,b:=Basis.IDENTITY,sq:=.3,n:=16) -> void:
 ell(p,r,b,n,sq)

static func spline(points:PackedVector3Array,div:=4) -> PackedVector3Array:
 if div<2:return points
 var out:=PackedVector3Array()
 var last:=points.size()-1
 for i in last:
  for j in div:
   out.append(points[i].cubic_interpolate(points[i+1],points[maxi(0,i-1)],points[mini(last,i+2)],float(j)/div))
 out.append(points[last])
 return out

func hose(path:PackedVector3Array,radii:PackedFloat32Array,cols:=10,loop:=false,cap:=true,up:=Vector3.ZERO,sq:=1.,flatten:=1.) -> void:
 var start:=pos.size()
 var x:=up
 for i in path.size():
  var a:=path[i-1] if i or loop else path[i]
  var b:=path[(i+1)%path.size()] if loop or i+1<path.size() else path[i]
  var dir:=(b-a).normalized()
  x=x.slide(dir).normalized()
  if x.is_zero_approx():x=dir.cross(Z if absf(dir.z)<.85 else X).normalized()
  var j:=float(i)*(radii.size()-1)/(path.size()-1)
  var r:=lerpf(radii[int(j)],radii[mini(int(j)+1,radii.size()-1)],fposmod(j,1.))
  ring(path[i],x*r,x.cross(dir)*r*flatten,cols,sq)
  if i:join(cols)
 if loop:strip(pos.size()-cols,start,cols)
 elif cap:
  var e:=pos.size()-cols
  for j in range(1,cols-1):
   tri(start,start+j,start+j+1);tri(e,e+j+1,e+j)

func thread(points:PackedVector3Array,r:float,cols:=7,div:=1) -> void:
 hose(spline(points,div),[r],cols)

func hoop(p:Vector3,a:Vector3,b:Vector3,r:float,n:=28,sq:=1.,cols:=7) -> void:
 var path:=PackedVector3Array()
 for i in n:
  var t:=TAU*i/n
  path.append(p+a*sc(sin(t),sq)+b*sc(cos(t),sq))
 hose(path,[r],cols,true)

func stud(p:Vector3,r:float,b:=Basis.IDENTITY) -> void:
 paint(DARK,HIDE,.89)
 ell(p,Vector3(r*1.07,r*1.07,r*.32),b,12)
 paint(GOLD,ALLOY,1.0,.86)
 ell(p+b.z*r*.23,Vector3(r,r,r*.66),b,16)
 paint(EDGE,ALLOY,1.1,.77)
 hoop(p+b.z*r*.665,b.x*r*.72,b.y*r*.72,maxf(.4,r*.055),16,1.,5)

func sew(points:PackedVector3Array,r:=.55,pitch:=6.) -> void:
 var carry:=0.
 for i in range(1,points.size()):
  var a:=points[i-1]
  var line:=points[i]-a
  var mag:=line.length()
  if mag<.0001:continue
  var dir:=line/mag
  var s:=-carry
  while s<mag:
   var low:=maxf(0.,s)
   var high:=minf(mag,s+pitch*.64)
   if high-low>.25:thread([a+dir*low,a+dir*high],r,4)
   s+=pitch
  carry=fposmod(carry+mag,pitch)

func ribbon(left:PackedVector3Array,right:PackedVector3Array,cols:=6,puff:=.0,flip:=false) -> void:
 for i in left.size():
  var a:=left[i]
  var b:=right[i]
  for j in cols:
   var w:=float(j)/(cols-1)
   var v:=a.lerp(b,w)+Z*sin(w*PI)*puff
   vertex(v,Vector2(v.x,v.y),.91+.09*sin(w*PI))
  if i:join(cols,false,flip)

func bake() -> ArrayMesh:
 for i in normals.size():
  normals[i]=normals[i].normalized() if normals[i].length_squared()>.00000000000000000001 else U
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=pos;arrays[Mesh.ARRAY_NORMAL]=normals
 arrays[Mesh.ARRAY_COLOR]=dyes;arrays[Mesh.ARRAY_TEX_UV]=uv
 arrays[Mesh.ARRAY_INDEX]=idx
 arrays[Mesh.ARRAY_BONES]=bones;arrays[Mesh.ARRAY_WEIGHTS]=weights
 var mesh:=ImporterMesh.new()
 mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays)
 var bind_pose:=[]
 for i in RIG.JOINTS.size():bind_pose.append(Transform3D.IDENTITY)
 mesh.generate_lods(40.,75.,bind_pose)
 return mesh.get_mesh()
