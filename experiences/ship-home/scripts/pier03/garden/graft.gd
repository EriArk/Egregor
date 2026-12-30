# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the three indexed near crowns in trees.res use this packing. Keep
## every existing wood/leaf index, and reuse the old rind slots first.
const Pome=preload("../../shore_orchard/pome_spray.gd")
const K=preload("../../nearshore_arch/joinery.gd")
const SIZES:=[Vector2i(2384,8982),Vector2i(3340,13314),Vector2i(2767,10332)]
const BUDGET:=800
const RIND:=Vector2(3.,0.)
const TIP:=Vector2(4.,0.)
static var _stock:Array[Mesh]=[null,null,null]
static var _crowns:Array[Mesh]=[null,null,null]

class Fruit:
 var start:int
 var count:int
 var faces:int
 var socket:Vector3
 var radius:float
 var skin:Color
 var score:float
 var peel:K.Sheet

static func near(original:Mesh,variety:int)->Mesh:
 if variety<0 or variety>=SIZES.size() or not original is ArrayMesh:return original
 if _stock[variety]==original:return _crowns[variety]
 var tree:=original as ArrayMesh
 if tree.get_surface_count()!=1 or tree.get_blend_shape_count() or tree.shadow_mesh:return original
 if tree.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:return original
 if Vector2i(tree.surface_get_array_len(0),tree.surface_get_array_index_len(0))!=SIZES[variety]:return original
 var data:=tree.surface_get_arrays(0)
 if data.size()!=Mesh.ARRAY_MAX or not data[Mesh.ARRAY_VERTEX] is PackedVector3Array:return original
 if not data[Mesh.ARRAY_INDEX] is PackedInt32Array:return original
 for channel in range(Mesh.ARRAY_VERTEX,Mesh.ARRAY_TEX_UV2+1):
  var width:=4 if channel==Mesh.ARRAY_TANGENT else 1
  if data[channel]==null or data[channel].size()!=tree.surface_get_array_len(0)*width:return original
 for channel in range(Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_INDEX):
  if data[channel]!=null and not data[channel].is_empty():return original
 var batch:=_harvest(data,variety)
 if batch.is_empty() or not _replace(data,batch,variety):return original
 var crown:=ArrayMesh.new()
 crown.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
 if crown.get_surface_count()!=1:return original
 crown.surface_set_material(0,tree.surface_get_material(0))
 crown.surface_set_name(0,tree.surface_get_name(0))
 crown.custom_aabb=tree.custom_aabb
 _stock[variety]=tree
 _crowns[variety]=crown
 return crown

# Each baked fruit is a run of latitude rings, heel first. The small
# companion on a twin spur has five columns instead of eight. The twig
# ends in a triangular ring with a repeated UV seam immediately before it.
static func _read(data:Array,variety:int,start:int,end:int)->Fruit:
 var count:=end-start
 var sides:=5 if count==20 else 8
 if start<4 or (count!=20 and count!=(64 if variety==1 else 48)):return null
 var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
 var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
 var tags:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
 var colours:PackedColorArray=data[Mesh.ARRAY_COLOR]
 var wind:=colours[start].a
 var tip:=Vector3.ZERO
 for j in 4:
  var i:=start-4+j
  if tags[i]!=TIP or colours[i].a!=wind or not is_equal_approx(uv[i].x,j/3.):return null
  if j<3:tip+=points[i]/3.
 if not tip.is_finite() or not points[start-4].is_equal_approx(points[start-1]):return null
 var heel:=Vector3.ZERO
 var pole:=Vector3.ZERO
 var width:=0.
 for j in sides:
  heel+=points[start+j]/sides
  pole+=points[end-sides+j]/sides
 if not heel.is_finite() or not pole.is_finite():return null
 for i in range(start,end):
  var col:=(i-start)%sides
  var expected:=Vector2(float(col)/sides,float(i-start-col)/(count-sides))
  if not uv[i].is_equal_approx(expected) or colours[i].a!=wind or not points[i].is_finite():return null
  var span:=(points[i]-heel).slide(Vector3.UP).length()
  if (i<start+sides or i>=end-sides) and span>.0003:return null
  width=maxf(width,span)
 if width<.006 or width>.019 or (tip-pole).slide(Vector3.UP).length()>.0003:return null
 if absf(tip.y-pole.y)>.25*width:return null
 var radius:=(tip.y-heel.y)/Pome.depth(variety)
 if radius<.85*width or radius>1.22*width:return null
 var fruit:=Fruit.new()
 fruit.start=start
 fruit.count=count
 fruit.faces=2*(count-sides)
 fruit.radius=clampf(radius,.94*width,1.06*width)
 # Sink the unchanged twig end just inside the dimple, including on a
 # pear where the shoulder turns down. Both sides carry the same wind.
 fruit.socket=tip+Vector3.UP*fruit.radius*.065
 fruit.skin=colours[start+(count>>1)]
 fruit.score=heel.y-.48*heel.slide(Vector3.UP).length()
 return fruit

static func _harvest(data:Array,variety:int)->Array[Fruit]:
 var tags:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
 var fruit:Array[Fruit]=[]
 var i:=0
 while i<tags.size():
  if tags[i]!=RIND:
   i+=1
   continue
  var start:=i
  while i<tags.size() and tags[i]==RIND:i+=1
  var piece:=_read(data,variety,start,i)
  if piece:fruit.append(piece)
 fruit.sort_custom(func(a:Fruit,b:Fruit)->bool:return a.score<b.score)
 var batch:Array[Fruit]=[]
 if fruit.is_empty():return batch
 var bench:=K.new("graft",Transform3D.IDENTITY,0,["a86138","ce8947","fff4da","ffda88",0.])
 var spray:=Pome.new(bench)
 var left:=BUDGET*3
 var peel_size:=0
 for piece:Fruit in fruit:
  # All new rinds of this variety have the same resolution. A small
  # companion costs more to replace than its eight-column neighbour.
  if peel_size>left+piece.faces*3:continue
  bench.sheet=K.Sheet.new()
  var sun:=piece.socket.slide(Vector3.UP).normalized()
  var phase:=fposmod(piece.start*Pome.GOLDEN,TAU)
  spray.peel(piece.socket,Vector3.UP,sun,phase,piece.radius,piece.skin.linear_to_srgb(),variety,false)
  peel_size=bench.sheet.indices.size()
  var cost:=peel_size-piece.faces*3
  if cost>left:continue
  piece.peel=bench.sheet
  batch.append(piece)
  left-=cost
 bench.root.free()
 return batch

static func _replace(data:Array,batch:Array[Fruit],variety:int)->bool:
 var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
 var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
 var tangents:PackedFloat32Array=data[Mesh.ARRAY_TANGENT]
 var colours:PackedColorArray=data[Mesh.ARRAY_COLOR]
 var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
 var tags:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
 var old:PackedInt32Array=data[Mesh.ARRAY_INDEX]
 var indices:=PackedInt32Array()
 var owner:=PackedInt32Array()
 owner.resize(points.size())
 var remaining:=PackedInt32Array()
 remaining.append(0)
 var size:=points.size()
 for piece:Fruit in batch:
  if piece.peel.vertices.size()<piece.count:return false
  size+=piece.peel.vertices.size()-piece.count
  for i in range(piece.start,piece.start+piece.count):owner[i]=remaining.size()
  remaining.append(piece.faces)
 # Reject a changed topology before overwriting any shared vertices.
 for i in range(0,old.size(),3):
  for j in range(i,i+3):
   if old[j]<0 or old[j]>=owner.size():return false
  var id:=owner[old[i]]
  if owner[old[i+1]]!=id or owner[old[i+2]]!=id:return false
  if id:
   remaining[id]-=1
  else:
   indices.append(old[i])
   indices.append(old[i+1])
   indices.append(old[i+2])
 for faces in remaining:
  if faces!=0:return false
 var tail:=points.size()
 points.resize(size)
 normals.resize(size)
 tangents.resize(size*4)
 colours.resize(size)
 uv.resize(size)
 tags.resize(size)
 var depth:=Pome.depth(variety)
 for piece:Fruit in batch:
  var sheet:=piece.peel
  var extra:=tail-piece.count
  tail=extra+sheet.vertices.size()
  for j in sheet.vertices.size():
   var i:=j+(piece.start if j<piece.count else extra)
   var p:=sheet.vertices[j]
   var n:=sheet.normals[j]
   if not p.is_finite() or not n.is_normalized():return false
   var tangent:=(Vector3.UP if absf(n.y)<.99 else Vector3.RIGHT).cross(n).normalized()
   points[i]=p
   normals[i]=n
   tangents[4*i]=tangent.x
   tangents[4*i+1]=tangent.y
   tangents[4*i+2]=tangent.z
   tangents[4*i+3]=1.
   # Joinery stores sRGB. Botany takes linear pigment, wind in alpha
   # and a heel-to-stalk V for its two darkened dimples.
   var dye:=sheet.pigments[j].srgb_to_linear()
   dye.a=piece.skin.a
   colours[i]=dye
   var delta:=(p-piece.socket)/piece.radius
   var u:=.5 if delta.x==0. and delta.z==0. else .5+atan2(delta.z,delta.x)/TAU
   uv[i]=Vector2(u,clampf(1.+delta.y/depth,0.,1.))
   tags[i]=RIND
  for j in sheet.indices:
   indices.append(j+(piece.start if j<piece.count else extra))
 data[Mesh.ARRAY_INDEX]=indices
 return indices.size()<=old.size()+BUDGET*3
