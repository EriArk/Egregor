# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Capture the production look first. Compare the same pilot with the imported
## surfaces and a wider band. Leave world materials fixed for every shot.
const Story=preload("res://scripts/story_finish.gd")
var surfaces:=[]
var sun:DirectionalLight3D
var env:Environment
var patch:MeshInstance3D
var contacts:Material
var shadows:bool
var ao:bool

func stage(scene,walker) -> void:
 sun=scene.art.sun
 env=scene.art.sky_environment
 patch=walker.shadow
 contacts=patch.material_override
 shadows=sun.shadow_enabled
 ao=env.ssao_enabled
 for part:MeshInstance3D in walker.visual.find_children("*","MeshInstance3D",true,false):
  if not part.mesh:continue
  for i in part.mesh.get_surface_count():
   var mat:=part.get_surface_override_material(i) as ShaderMaterial
   if mat and mat.shader in [Story.SOLID,Story.TWO_SIDED]:
    surfaces.append([part,i,mat,mat.get_shader_parameter("strength")])

func apply(code:String) -> void:
 sun.shadow_enabled=shadows and code!="A"
 if ao:env.ssao_enabled=code!="A"
 patch.material_override=null if code=="A" else contacts
 for entry in surfaces:
  var mat:ShaderMaterial=entry[2]
  mat.set_shader_parameter("strength",.36 if code=="B" else entry[3])
  entry[0].set_surface_override_material(entry[1],null if code in ["A","S"] else mat)
