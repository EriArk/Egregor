# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Indexed pairs along a curve. The glow has actual spread in the local
## field plane, and the buried copy can be viewed from the other side.
var points:=PackedVector3Array()
var normals:=PackedVector3Array()
var colors:=PackedColorArray()
var uv:=PackedVector2Array()
var style:=PackedVector2Array()
var indices:=PackedInt32Array()

func vertex(p:Vector3,n:Vector3,color:Color,u:Vector2,data:Vector2)->void:
 points.append(p);normals.append(n);colors.append(color.srgb_to_linear())
 uv.append(u);style.append(data)

func face(i:int,k:int)->void:
 indices.append(i);indices.append(i+1);indices.append(k)
 indices.append(k);indices.append(i+1);indices.append(k+1)

func pair(a:Vector3,b:Vector3,t:float,ink:Color,gain:=1.,phase:=0.)->void:
 var index:=points.size()
 vertex(a,Vector3.FORWARD,ink,Vector2(t,-1.),Vector2(gain,phase))
 vertex(b,Vector3.FORWARD,ink,Vector2(t,1.),Vector2(gain,phase))
 if t>0.:face(index-2,index)

func resource(paint:ShaderMaterial)->ArrayMesh:
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=points
 arrays[Mesh.ARRAY_NORMAL]=normals
 arrays[Mesh.ARRAY_COLOR]=colors
 arrays[Mesh.ARRAY_TEX_UV]=uv
 arrays[Mesh.ARRAY_TEX_UV2]=style
 arrays[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 mesh.surface_set_material(0,paint)
 return mesh
