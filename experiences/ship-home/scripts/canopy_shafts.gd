# SPDX-License-Identifier: GPL-3.0-or-later
extends MultiMeshInstance3D
## One draw per resident grove. The instances are fixed in island space,
## thinning out with distance in the shader. They never cast shadows.
var veil:=ShaderMaterial.new()

func plant(shore:Node3D,trees:Array[Transform3D],fen:bool) -> void:
 var stride:=3 if fen else 2
 var batch:=MultiMesh.new()
 batch.transform_format=MultiMesh.TRANSFORM_3D
 batch.use_custom_data=true
 batch.mesh=QuadMesh.new()
 batch.instance_count=ceili(trees.size()/float(stride))
 var bounds:=AABB(trees[0].origin-shore.position,Vector3.ZERO)
 for i in batch.instance_count:
  var tree:=trees[i*stride]
  var seed:=fposmod(.618034*i,.999)
  var height:=tree.basis.y.length()*(.82 if fen else .94)
  var gap:=Vector3(cos(seed*TAU)*.24,1.,sin(seed*TAU)*.24)
  var top:=tree.origin-shore.position+gap*height
  batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,top))
  batch.set_instance_custom_data(i,Color(height,seed,0,0))
  bounds=bounds.expand(top)
 batch.custom_aabb=bounds.grow(32.)
 multimesh=batch
 veil.shader=preload("res://shaders/canopy_shafts.gdshader")
 veil.set_shader_parameter("eddies",preload("field_noise.gd").texture())
 material_override=veil
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 name="CanopyShafts"
 hide()
 shore.add_child(self)

func illuminate(s:Dictionary,detail:int,amount:float,cloud:float) -> void:
 var power:float=amount*s.day*smoothstep(.22,.54,s.ray.y)*(1.-smoothstep(.47,.92,cloud))
 visible=power>.015 and detail>0
 if not visible:return
 var tint:Color=s.sun.srgb_to_linear()
 veil.set_shader_parameter("ray",s.ray)
 veil.set_shader_parameter("radiance",Vector3(tint.r,tint.g,tint.b)*power*(.24 if s.haunted else .34))
 veil.set_shader_parameter("reach",58. if detail==2 else 36.)
