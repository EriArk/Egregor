# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
## A distant, broken belt around the Source, in atlas units. These silhouettes
## are outside the playable clusters. All sectors see the same landmarks.
static var belt:ArrayMesh
var ink:=ShaderMaterial.new()

func _init() -> void:
 name="CradleBelt"
 if not belt:belt=_rocks()
 mesh=belt
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 ink.shader=preload("res://shaders/cradle_belt.gdshader")
 ink.render_priority=-10
 material_override=ink

static func _rocks() -> ArrayMesh:
 var rng:=RandomNumberGenerator.new()
 rng.seed=721906
 var shape:=SphereMesh.new()
 shape.radial_segments=6
 shape.rings=2
 var data:=shape.get_mesh_arrays()
 var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
 var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var base:=0
 for family in 45:
  var angle:=rng.randf_range(-PI,PI)
  var orbit:=rng.randf_range(6.8,14.5)
  var height:=rng.randfn(0.,.48)
  for member in rng.randi_range(4,9):
   var azimuth:=angle+rng.randfn(0.,.085)
   var r:=orbit+rng.randfn(0.,.50)
   var p:=Vector3(cos(azimuth)*r,height+rng.randfn(0.,.33),sin(azimuth)*r)
   p.y+=.14*p.x-.115*p.z+.42*sin(3.*azimuth)
   var size:=rng.randf_range(.094,.237) if member==0 else .025+.076*pow(rng.randf(),2.)
   var stretch:=Vector3(rng.randf_range(1.2,2.2),rng.randf_range(.59,1.4),1.)*size
   var frame:=Basis.from_euler(Vector3(rng.randf(),azimuth,rng.randf_range(-.63,.63)))
   for v in vertices:
    var n:=v.normalized()
    var rough:=1.+.23*sin(4.*n.x+5.*n.z+angle)+.12*cos(7.*n.y+3.*n.z)
    st.set_normal((frame*(n/stretch)).normalized())
    st.add_vertex(p+frame*(n*stretch*rough))
   for index in indices:st.add_index(base+index)
   base+=vertices.size()
 return st.commit()
