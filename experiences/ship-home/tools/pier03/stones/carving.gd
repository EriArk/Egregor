# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Pier03 Studio/shore.h's weathered, tilted superellipsoid. The larger
## outcrops share an inclined bedding plane and break along fissures.
var point:=PackedVector3Array()
var shade:=PackedColorArray()
var normal:=PackedVector3Array()
var face:=PackedInt32Array()
var ground:=PackedVector3Array()
var marks:=PackedVector2Array()
var count:=0

static func spow(v:float,exponent:float)->float:
 return signf(v)*pow(absf(v),exponent)

func triangle(i:int,j:int,k:int,physical:bool)->void:
 if i==j or j==k or i==k:return
 if physical:
  ground.append(point[i]);ground.append(point[j]);ground.append(point[k])
 else:
  face.append(i);face.append(j);face.append(k)

func facets(rows:Array[PackedInt32Array],stride:int,physical:bool)->void:
 for j in range(stride,rows.size(),stride):
  var lo:=rows[j-stride]
  var hi:=rows[j]
  for i in range(0,lo.size(),stride):
   triangle(lo[i],hi[i],hi[i-stride],physical)
   triangle(lo[i],hi[i-stride],lo[i-stride],physical)

func stone(rng:RandomNumberGenerator,noise:FastNoiseLite,center:Vector3,radii:Vector3,yaw:float,detail:int,moss:float,crag:bool,solid:bool,foot:float)->AABB:
 count+=1
 var bounds:=AABB(center,Vector3.ZERO)
 var pivot:=Basis(Vector3.UP,yaw)
 var rings:int=[4,6,8,12,16][detail]
 var circ:=rings*2
 var exponent:=rng.randf_range(.54,.69) if crag else rng.randf_range(.74,.92)
 var tilt:=Vector3(rng.randf_range(-.21,.21),0,rng.randf_range(-.18,.18))
 var offset:=Vector3(rng.randf_range(0.,32.),rng.randf_range(0.,32.),rng.randf_range(0.,32.))
 var vein:=rng.randf_range(-.36,.36)
 var hue:=Color("9d8b85").lerp(Color("d9bd96"),rng.randf()).srgb_to_linear()
 var column:=smoothstep(.24,1.15,foot/radii.y)
 var first:=point.size()
 var rows:Array[PackedInt32Array]=[]
 for j in rings+1:
  var latitude:=PI*(float(j)/rings-.5)
  var y:=spow(sin(latitude),exponent)
  var width:=spow(maxf(0.,cos(latitude)),exponent)
  # Keep the exposed front of a bluff running down into the slope.
  # A rounded underside would leave a succession of isolated lips.
  if j>0 and y<0.:width=lerpf(width,.97+.076*absf(y),column)
  var row:=PackedInt32Array()
  for i in circ:
   if (j==0 or j==rings) and i>0:
    row.append(row[0])
    continue
   var angle:=TAU*i/circ
   var u:=Vector3(width*spow(cos(angle),exponent),y,width*spow(sin(angle),exponent))
   var relief:=noise.get_noise_3dv(offset+u*1.32)
   var crease:=noise.get_noise_3dv(offset+u*5.6)
   var band:=u.y-.13*u.x+.047*u.z+.062*crease-vein
   var crack:=1.-smoothstep(.01,.17,absf(band)) if crag else 0.
   var p:=u*(1.+.265*relief+.051*crease-.10*crack)+tilt*u.y
   p.y+=.135*p.x-.081*p.z+.069*noise.get_noise_3dv(u*3.+offset)
   var v:=center+pivot*(p*radii)
   if y<.1:v.y-=foot*clampf((.1-y)*.99,0.,1.)
   bounds=bounds.expand(v)
   row.append(point.size())
   point.append(v)
   var base:=hue*(.90+.31*relief+.093*crease-.28*crack)
   shade.append(Color(base.r,base.g,base.b,moss))
   marks.append(Vector2(.35+.65*smoothstep(-.68,.57,y),crack))
   normal.append((pivot*(u/radii)).normalized())
  rows.append(row)
 var begin:=face.size()
 facets(rows,1,false)
 if solid:facets(rows,2,true)
 # Keep the small chips and broad hewn planes without a hard seam at
 # the poles. The lower-resolution collider shares these same vertices.
 var local:=PackedVector3Array()
 local.resize(point.size()-first)
 for i in range(begin,face.size(),3):
  var a:=face[i];var b:=face[i+1];var c:=face[i+2]
  var n:=(point[c]-point[a]).cross(point[b]-point[a])
  local[a-first]+=n
  local[b-first]+=n
  local[c-first]+=n
 for i in local.size():
  normal[first+i]=normal[first+i].lerp(local[i].normalized(),.91 if crag else .83).normalized()
 return bounds

func bake()->ArrayMesh:
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=point
 arrays[Mesh.ARRAY_NORMAL]=normal
 arrays[Mesh.ARRAY_COLOR]=shade
 arrays[Mesh.ARRAY_TEX_UV]=marks
 arrays[Mesh.ARRAY_INDEX]=face
 var source:=ImporterMesh.new()
 source.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},null,"",Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
 source.generate_lods(59.,25.,[])
 return source.get_mesh()
