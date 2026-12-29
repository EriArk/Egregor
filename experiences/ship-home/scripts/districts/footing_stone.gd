# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A dressed stone with a socket and a bronze binding. The crown is y=0,
## the buried edge y=-1. One opaque Pier 03 surface for the entire street.
const Biome = preload("res://scripts/island_biome.gd")
const Footing = preload("footing.gd")
const STONE := 7
const IRON := 2
const BRONZE := 1
var points:=PackedVector3Array()
var normals:=PackedVector3Array()
var uv:=PackedVector2Array()
var finish:=PackedVector2Array()
var colours:=PackedColorArray()
var near:=PackedInt32Array()
var far:=PackedInt32Array()

func _ring(radius:float,y:float,cut:float) -> PackedVector3Array:
 var ring:=PackedVector3Array()
 for side in [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD]:
  var p:Vector3=side*radius+Vector3.UP*y
  var extent:Vector3=side.cross(Vector3.UP)*radius*cut
  ring.append(p-extent)
  ring.append(p+extent)
 return ring

func _vertex(p:Vector3,n:Vector3,pigment:Color,material:int) -> void:
 points.append(p)
 normals.append(n)
 colours.append(pigment)
 uv.append(Vector2(p.x+p.z,p.y*.24-p.z))
 finish.append(Vector2(material,.5))

func _course(a:PackedVector3Array,b:PackedVector3Array,low:Color,high:Color,material:int,distant:=false) -> void:
 var indices:=far if distant else near
 for i in 8:
  var j:=(i+1)%8
  var n:=(b[j]-a[i]).cross(a[j]-a[i]).normalized()
  var v:=points.size()
  _vertex(a[i],n,low,material)
  _vertex(a[j],n,low,material)
  _vertex(b[j],n,high,material)
  _vertex(b[i],n,high,material)
  for offset in [0,1,2,0,2,3]:indices.append(v+offset)

func _cap(ring:PackedVector3Array,up:Vector3,tint:Color,material:int) -> void:
 var v:=points.size()
 for p in ring:_vertex(p,up,tint,material)
 for i in range(1,7):
  for offset in [0,i,i+1] if up.y>0. else [0,i+1,i]:
   near.append(v+offset)
   far.append(v+offset)

func model(plan:Footing.Survey) -> ArrayMesh:
 var palette:Dictionary=Biome.PALETTES[plan.biome]
 var stone:=Color(palette.rock).lerp(Color("e2c597"),.23)
 var damp:=plan.style=="estuary"
 var moss:=.52 if damp else (.29 if plan.biome in ["orchard","autumn"] else .0)
 var stain:=stone.lerp(Color(palette.ground),moss).darkened(.24)
 var cut:=.42 if damp else (.58 if plan.style=="terrace" else .73)
 var toe:=_ring(Footing.RADIUS,-1.,.4)
 var shoulder:=_ring(.143,-.43,minf(cut,.55))
 var crown:=_ring(.124,-.26,cut)
 var rim:=_ring(.118,-.082,.63)
 var socket:=_ring(.118,0.,.63)
 var iron:=Color("274452") if damp else Color("383d48")
 var alloy:=Color("bc8346")
 _course(toe,shoulder,stain.darkened(.43),stain,STONE)
 _course(shoulder,crown,stone,stone.lightened(.13),STONE)
 _course(crown,rim,iron.darkened(.21),iron,IRON)
 _course(rim,socket,alloy,Color("e1a65a"),BRONZE)
 _course(toe,socket,stain.darkened(.43),stone,STONE,true)
 _cap(socket,Vector3.UP,iron,IRON)
 _cap(toe,Vector3.DOWN,stain,STONE)
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=points
 arrays[Mesh.ARRAY_NORMAL]=normals
 arrays[Mesh.ARRAY_TEX_UV]=uv
 arrays[Mesh.ARRAY_TEX_UV2]=finish
 arrays[Mesh.ARRAY_COLOR]=colours
 arrays[Mesh.ARRAY_INDEX]=near
 var mesh:=ArrayMesh.new()
 mesh.resource_name="Pier shoe · "+plan.biome
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.044:far})
 return mesh
