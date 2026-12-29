# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Replant the *unused* part of the Landscape reservation with the native
## species. A narrow yard and a broad field share a seed, not a grid.
const Lod = preload("res://scripts/scenery_lod.gd")
const Plants = preload("res://scripts/biome_botany.gd")
const Stencil = preload("res://scripts/leaf_spray.gd")
const Survey = preload("survey.gd")
const Contact = preload("contact.gd")
const Atelier = preload("res://scripts/village/atelier.gd")
const CENTRES := [
 Vector2(21.46,-10.68),Vector2(21.73,-3.05),Vector2(25.83,-2.31),
 Vector2(22.38,4.83),Vector2(29.26,-2.77),Vector2(25.61,-10.55),
 Vector2(28.82,-10.98),Vector2(32.77,-2.69),Vector2(31.86,4.05),
 Vector2(35.66,-10.21),Vector2(37.76,3.91),Vector2(39.93,-4.18)]
var walls:Array[Rect2]=[]
var materials:Array[ShaderMaterial]=[]
var crowns:=PackedVector3Array()
var rng:=RandomNumberGenerator.new()
var s:Survey
var shade:Contact

func _space(p:Vector2) -> float:
 var edge:Vector2=(p-Survey.PARCEL.position).min(Survey.PARCEL.end-p)
 var clear:=minf(edge.x,edge.y)
 for box in walls:
  clear=minf(clear,p.distance_to(p.clamp(box.position,box.end)))
 return clear

func _lean(p:Vector2,step:float) -> Vector3:
 var dx:=s.ground(p.x-step,p.y)-s.ground(p.x+step,p.y)
 var dz:=s.ground(p.x,p.y-step)-s.ground(p.x,p.y+step)
 return Vector3(dx,2.*step,dz).normalized()

func _group(kit:Atelier,kind:String,frames:Array[Transform3D]) -> void:
 if frames.is_empty():return
 var tree:=kind=="tree"
 var material:=ShaderMaterial.new()
 material.shader=preload("res://shaders/biome_leaves.gdshader")
 material.set_shader_parameter("sprays",Stencil.blades() if kind=="meadow" else Stencil.texture())
 material.set_shader_parameter("ripples",preload("res://assets/pier03/coast/ripples.res"))
 material.set_shader_parameter("leaf_tint",Color(kit.climate.recipe.leaf))
 material.set_shader_parameter("orchard",tree and s.biome=="orchard")
 material.set_shader_parameter("small",not tree)
 if tree:Plants.timber(material,s.biome)
 materials.append(material)
 if tree:
  var form:=s.key.hash()&1
  var near:=Plants.model(s.biome,kind,0,form)
  var far:=Plants.model(s.biome,kind,1,form)
  var shape:=near.get_aabb().merge(far.get_aabb())
  var points:PackedVector3Array=near.get_meta(&"root_tips")
  var bounds:=AABB(frames[0].origin,Vector3.ZERO)
  var drops:=PackedFloat32Array()
  for frame in frames:
   var extra:=.0
   var h:=frame.basis.y.length()
   for toe in points:
    var p:=frame*toe
    extra=maxf(extra,p.y+.036-s.ground(p.x,p.z))
   drops.append(extra/h)
   var box:=frame*shape
   bounds=bounds.merge(box.expand(box.position-Vector3.UP*extra))
  # Two batches share one centre and switch together, even with reduced
  # view distance. The resident paths and trunk colliders stay in place.
  var full:=_batch("YardTree",near,frames,material,drops)
  var crown:=_batch("YardCanopy",far,frames,material,drops)
  Lod.band(full,bounds.grow(.24),0.,32.)
  Lod.band(crown,bounds.grow(.24),32.,128.)
  preload("../fruit_focus.gd").mark(full,frames,drops)
  kit.street.add_child(full)
  kit.street.add_child(crown)
 else:
  var draw:=_batch("Yard"+kind.capitalize(),Plants.model(s.biome,kind),frames,material)
  draw.visibility_range_end=56.
  kit.street.add_child(draw)

func _batch(label:String,model:Mesh,frames:Array[Transform3D],material:ShaderMaterial,
 drops:=PackedFloat32Array())->MultiMeshInstance3D:
 var group:=MultiMesh.new()
 group.transform_format=MultiMesh.TRANSFORM_3D
 group.use_custom_data=true
 group.use_colors=RenderingServer.get_current_rendering_method()=="gl_compatibility"
 group.mesh=model
 group.instance_count=frames.size()
 for i in frames.size():
  var f:=frames[i]
  var p:=f.origin
  group.set_instance_transform(i,f)
  if group.use_colors:group.set_instance_color(i,Color.WHITE)
  group.set_instance_custom_data(i,Color(p.x,p.y if drops.is_empty() else drops[i],p.z,atan2(f.basis.z.x,f.basis.z.z)))
 var draw:=MultiMeshInstance3D.new()
 draw.name=label
 draw.multimesh=group
 draw.material_override=material
 draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 return draw

func _trees(kit:Atelier) -> void:
 var trees:Array[Transform3D]=[]
 var radius:=Plants.width(s.biome,"tree")
 var count:=4 if s.biome in ["ember","steppe"] else 7
 for site:Vector2 in CENTRES:
  var p:=site+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.08,.53)
  var clear:=_space(p)-.18
  for c in crowns:clear=minf(clear,p.distance_to(Vector2(c.x,c.z))-c.y*.72)
  var height:=minf(clear/radius,rng.randf_range(2.71,4.78))
  if height<1.72:continue
  var y:=s.ground(p.x,p.y)
  if y<-.39 or _lean(p,.34).y<.69:continue
  var f:=Basis(Vector3.UP,TAU*rng.randf()).scaled(Vector3.ONE*height)
  var centre:=Vector3(p.x,y-.04,p.y)
  trees.append(Transform3D(f,centre))
  crowns.append(Vector3(p.x,height*radius,p.y))
  var trunk:=CylinderShape3D.new()
  trunk.radius=height*.069
  trunk.height=height*.58
  var id:=kit.body.create_shape_owner(kit.body)
  kit.body.shape_owner_add_shape(id,trunk)
  kit.body.shape_owner_set_transform(id,Transform3D(Basis.IDENTITY,centre+Vector3.UP*height*.19))
  shade.stamp(p,Vector2.ONE*.18,height*.57,.59)
  shade.stamp(p,Vector2.ONE*(height*radius*.24),height*radius*.58,.65,3)
  if trees.size()>=count:break
 _group(kit,"tree",trees)

func _tufts(kit:Atelier) -> void:
 var thickets:Array[Transform3D]=[]
 var grass:Array[Transform3D]=[]
 var small:=Plants.width(s.biome,"meadow")
 var tall:=Plants.width(s.biome,"bank")
 var size:=.72 if s.biome in ["ember","steppe"] else 1.
 var centres:=CENTRES.duplicate()
 for crown in crowns:centres.push_front(Vector2(crown.x,crown.z))
 for lot in s.plots:
  var p:=Survey.walls(lot)
  centres.append(p.end)
  centres.append(p.position)
 for site:Vector2 in centres:
  for j in 9:
   var u:=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.38,2.27)
   var p:=site+u
   var h:=rng.randf_range(.49,1.06)*size
   var high:=j<2
   if _space(p)<(tall if high else small)*h+.096:continue
   var y:=s.ground(p.x,p.y)
   if y<-.62:continue
   var normal:=_lean(p,h*.37)
   if normal.y<.67:continue
   var f:=Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,rng.randf()*TAU)
   var patch:=Transform3D(f.scaled_local(Vector3.ONE*h),Vector3(p.x,y-.063*h,p.y))
   if high:thickets.append(patch)
   else:grass.append(patch)
 _group(kit,"bank",thickets)
 _group(kit,"meadow",grass)

func plant(plan:Survey,kit:Atelier,contacts:Contact) -> void:
 s=plan
 shade=contacts
 rng.seed=(s.key+"/courtyard").hash()
 for span in s.spans:walls.append(Survey.bounds(span))
 for lot in s.plots:walls.append(Survey.walls(lot).grow(.24))
 _trees(kit)
 _tufts(kit)
