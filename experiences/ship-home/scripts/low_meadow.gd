# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Cosmetic detail sticks to the actual face it was seeded on. Never query
## world physics or spawn a node per blade. Settings thin the same field.
const Plan=preload("island_plan.gd")
const UP=Vector3.UP
const CELL=32.
static var tuft:Mesh

static func blades()->Mesh:
 if tuft:return tuft
 var pen:=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 # Twenty fans of fine tapered blades. Give neighbouring fans different
 # rake and height to avoid a wall of parallel strokes at eye level.
 for j in 20:
  var d:=Vector3.RIGHT.rotated(UP,2.39996*j)
  var p:=d*(.07+sqrt(j/20.)*.92)-UP*.06
  var w:=d.rotated(UP,sin(5.76*j)*1.26).cross(UP)*(.216+.057*sin(j*2.))
  var top:=p+d*(.055+.049*sin(j*4.3))+UP*(.32+.13*sin(j*4.11))
  for k in [0,1,2,2,1,3]:
   var edge:=1. if k%2 else -1.
   pen.set_uv(Vector2(.5+edge*.5,1. if k>=2 else 0.))
   pen.add_vertex(top+w*edge if k>=2 else p+w*edge*.71)
 pen.generate_normals()
 var mat:=ShaderMaterial.new()
 mat.shader=preload("res://shaders/sward.gdshader")
 mat.set_shader_parameter("blades",preload("leaf_spray.gd").blades())
 pen.set_material(mat)
 tuft=pen.commit()
 return tuft

static func plan(faces:PackedVector3Array,habitat,layout:Dictionary,cut:Rect2) -> Array:
 var rng:=RandomNumberGenerator.new()
 rng.seed=habitat.tile_seed+917
 var meadow:Color=Color(habitat.recipe.ground).lerp(Color(habitat.recipe.leaf),.33)
 var pale:=meadow.lerp(Color("f1d880"),.47)
 if habitat.id in ["prism","fen"]:pale=meadow.lerp(Color("9eddd0"),.39)
 var density:float={"fen":.61,"ember":.14,"steppe":.51,"prism":.42}.get(habitat.id,.91)
 var cells:={}
 var gate:=cut.grow(10.)
 # Keep the coverage uniform even at the narrow inner end of a polar cell.
 for i in range(0,faces.size(),3):
  var a:=faces[i]
  var b:=faces[i+1]-a
  var c:=faces[i+2]-a
  var face:=c.cross(b)
  if face.y<.08 or a.y<-.68:continue
  var n:=face.normalized()
  if n.y<.73:continue
  var count:=mini(3,floori(rng.randf()+.132*face.y*density))
  for j in count:
   var r:=sqrt(rng.randf())
   var v:=rng.randf()*r
   var at:=a+b*(r-v)+c*v
   if at.y<-.56:continue
   var p:=Vector2(at.x,at.z)
   if cut.has_area() and gate.has_point(p):continue
   if p.distance_squared_to(Plan.PAD)<100. or (p.y>53. and absf(p.x+30.)<2.8):continue
   var lush:=.55+.24*sin(p.x*.29+.61*sin(p.y))+.19*cos(p.y*.57+p.x*.13)
   if lush<.32 or Plan.occupied(layout,p,1.06):continue
   var cell:=Vector2i((p/CELL).floor())
   if not cells.has(cell):cells[cell]=[]
   var s:=rng.randf_range(.62,1.24)*(.48+lush)
   var size:=Vector3(1.16,s*(1.51 if habitat.id=="reed" else 1.05),.94)
   var basis:=Basis(Quaternion(UP,n))*Basis(UP,rng.randf()*TAU)
   var color:=meadow.lerp(pale,rng.randf()*.48+(.99-lush)*.51)
   cells[cell].append([Transform3D(basis.scaled_local(size),at-n*.025),color])
 for rows:Array in cells.values():
  for j in rows.size():
   var swap:=rng.randi_range(j,rows.size()-1)
   var row=rows[swap];rows[swap]=rows[j];rows[j]=row
 return cells.values()

static func mount(parent:Node3D,cells:Array,ground:ShaderMaterial=null) -> ShaderMaterial:
 var material:=blades().surface_get_material(0).duplicate() as ShaderMaterial
 var uv_scale:=0.
 if ground and ground.get_shader_parameter("occlusion"):
  material.set_shader_parameter("shade_map",ground.get_shader_parameter("occlusion"))
  uv_scale=ground.get_shader_parameter("shade_scale")
 for rows:Array in cells:
  var batch:=MultiMesh.new()
  batch.transform_format=MultiMesh.TRANSFORM_3D
  batch.mesh=blades();batch.use_colors=true;batch.use_custom_data=true;batch.instance_count=rows.size()
  for j in rows.size():
   batch.set_instance_transform(j,rows[j][0]);batch.set_instance_color(j,rows[j][1])
   var at:Vector3=rows[j][0].origin
   batch.set_instance_custom_data(j,Color(.5+at.x*uv_scale,.5+at.z*uv_scale,0.,0.))
  var clump:=MultiMeshInstance3D.new()
  clump.name="Sward"
  clump.multimesh=batch;clump.visibility_range_end=53.
  clump.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  clump.add_to_group("ground_cover")
  clump.material_override=material
  parent.add_child(clump)
 return material
