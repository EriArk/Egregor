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
 for j in 48:
  var d:=Vector3.RIGHT.rotated(UP,2.39996*j)
  var p:=d*(.09+sqrt(j/48.)*.89)
  var w:=d.rotated(UP,sin(5.76*j)*1.26).cross(UP)*(.028+.013*sin(j*2.))
  var top:=p+d*(.08+.08*cos(j*4.3))+UP*(.23+.117*sin(j*4.11))
  pen.set_uv(Vector2.ZERO)
  pen.add_vertex(p-w-UP*.055)
  pen.add_vertex(p+w-UP*.055)
  pen.set_uv(Vector2.ONE)
  pen.add_vertex(top)
 pen.generate_normals()
 var mat:=ShaderMaterial.new()
 mat.shader=preload("res://shaders/sward.gdshader")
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

static func mount(parent:Node3D,cells:Array) -> ShaderMaterial:
 var material:=blades().surface_get_material(0).duplicate() as ShaderMaterial
 for rows:Array in cells:
  var batch:=MultiMesh.new()
  batch.transform_format=MultiMesh.TRANSFORM_3D
  batch.mesh=blades();batch.use_colors=true;batch.instance_count=rows.size()
  for j in rows.size():
   batch.set_instance_transform(j,rows[j][0]);batch.set_instance_color(j,rows[j][1])
  var clump:=MultiMeshInstance3D.new()
  clump.name="Sward"
  clump.multimesh=batch;clump.visibility_range_end=53.
  clump.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  clump.add_to_group("ground_cover")
  clump.material_override=material
  parent.add_child(clump)
 return material
