# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## All levels of an object share one local bound. The renderer measures
## distance from its centre, including on a rotating ship and in photo mode.
const GROUP:=&"scenery_lod"

# A custom-data stream with no colour stream can zero vertex pigment on
# GLES. Always give painted batches a white multiplier there. Vulkan needs
# neither the extra stream nor the writes for the individual instances.
static func painted(model:Mesh, count:int) -> MultiMesh:
 var data:=MultiMesh.new()
 data.transform_format=MultiMesh.TRANSFORM_3D
 data.use_custom_data=true
 data.use_colors=RenderingServer.get_current_rendering_method()=="gl_compatibility"
 data.mesh=model
 data.instance_count=count
 if data.use_colors:
  for i in count:data.set_instance_color(i,Color.WHITE)
 return data

static func band(view:GeometryInstance3D,bounds:AABB,first:float,last:float) -> void:
 view.custom_aabb=bounds
 view.visibility_range_begin=first
 view.visibility_range_end=last
 view.add_to_group(GROUP)

static func terrain(ground:MeshInstance3D,radius:float) -> void:
 var levels:Array=ground.mesh.get_meta(&"relief_levels",[])
 if levels.is_empty():return
 # Even on Near the pilot must be well above the navigable land and
 # clear of the waterfall rims before the first change in geometry.
 var d:=maxf(410.,radius*4.3)
 var bounds:=ground.mesh.get_aabb()
 band(ground,bounds,0.,d)
 for i in levels.size():
  var proxy:=MeshInstance3D.new()
  proxy.name="Shelf" if i==0 else "Horizon"
  proxy.mesh=levels[i]
  proxy.material_override=ground.mesh.surface_get_material(0)
  proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  band(proxy,bounds,d if i==0 else d*3.,d*3. if i==0 else 0.)
  ground.get_parent().add_child(proxy)

static func instances(parent:Node3D,mesh:Mesh,frames:Array,bounds:AABB,first:float,last:float) -> MultiMeshInstance3D:
 var data:=MultiMesh.new()
 data.transform_format=MultiMesh.TRANSFORM_3D
 data.mesh=mesh
 data.instance_count=frames.size()
 for i in frames.size():data.set_instance_transform(i,frames[i])
 var view:=MultiMeshInstance3D.new()
 view.multimesh=data
 view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 band(view,bounds,first,last)
 parent.add_child(view)
 return view

# A single island-sized multimesh would keep every twig alive while standing
# near one tree. Cells own visuals only. Trunks and scan targets never move.
static func grove(parent:Node3D,models:Array,frames:Array,ends:Array,span:=72.) -> void:
 var cells:={}
 for pose:Transform3D in frames:
  var key:=Vector2i(floori(pose.origin.x/span),floori(pose.origin.z/span))
  if not cells.has(key):cells[key]=[]
  cells[key].append(pose)
 var envelope:AABB=models[0].get_aabb()
 for mesh:Mesh in models:envelope=envelope.merge(mesh.get_aabb())
 for group:Array in cells.values():
  var bounds:=AABB(group[0].origin,Vector3.ZERO)
  for pose:Transform3D in group:bounds=bounds.merge(pose*envelope)
  bounds=bounds.grow(.35)
  for i in models.size():
   instances(parent,models[i],group,bounds,0. if i==0 else ends[i-1],ends[i])

# Keep the actual rooflines, massing, long beams and lit windows of the town.
# Small trim is expensive on the canals. Only the full model needs wood grain.
static func skyline(parent:Node3D,near:MultiMeshInstance3D,parts:Array) -> void:
 var source:=near.multimesh
 var unit:=source.mesh.get_aabb()
 var bounds:=AABB()
 var keep:Array[int]=[]
 for i in parts.size():
  var pose:Transform3D=parts[i][0]
  var box:=pose*unit
  bounds=box if i==0 else bounds.merge(box)
  var size:=pose.basis.get_scale().abs()*unit.size
  var longest:=size[size.max_axis_index()]
  var middle:=size.x+size.y+size.z-longest-size[size.min_axis_index()]
  if longest>=2.4 or (longest>=.94 and middle>=.28) or (not source.use_colors and longest>=.43):
   keep.append(i)
 var limit:=maxf(near.visibility_range_end, maxf(165.,bounds.size.length()*1.45+36.))
 band(near,bounds,0.,limit)
 if keep.is_empty():return
 var data:=MultiMesh.new()
 data.transform_format=MultiMesh.TRANSFORM_3D
 data.mesh=source.mesh
 data.use_colors=source.use_colors
 data.instance_count=keep.size()
 for i in keep.size():
  var part:Array=parts[keep[i]]
  data.set_instance_transform(i,part[0])
  if data.use_colors:data.set_instance_color(i,part[1])
 var far:=MultiMeshInstance3D.new()
 far.multimesh=data
 far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 far.material_override=near.material_override
 if data.use_colors:
  var matte:=near.material_override.duplicate() as StandardMaterial3D
  matte.albedo_texture=null
  far.material_override=matte
 band(far,bounds,limit,maxf(1700.,limit*2.))
 parent.add_child(far)
