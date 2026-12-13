# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Local presentation. position follows the habitat floor. The rigs face +Z.
const SHADOW=preload("shadow.gdshader")
const COAT=preload("coat.gdshader")
const BODIES=["fox","crow","snake","spider","fish"]
const HEIGHT={"fox":.42,"fish":1.14,"crow":.29,"spider":.115,"snake":.085}
var rig:Skeleton3D
var gait:AnimationPlayer
var genes:Dictionary
var pace:float
var eye_level:float
var behavior:="Foraging"
var phase:=0.

func configure(dna:Dictionary,scene:PackedScene)->void:
 genes=dna
 var ground:=MeshInstance3D.new()
 var disc:=PlaneMesh.new()
 disc.size=Vector2(.85,1.51) if dna.rig=="fox" else Vector2(.68,.83)
 if dna.rig=="snake":disc.size=Vector2(.31,1.45)
 var shade:=ShaderMaterial.new()
 shade.shader=SHADOW
 disc.material=shade
 ground.mesh=disc
 ground.scale=Vector3.ONE*float(dna.body.growth)
 ground.position.y=.026
 ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(ground)
 rig=scene.instantiate()
 add_child(rig)
 var shape:Dictionary=dna.body
 rig.scale=Vector3(shape.width,shape.height,shape.length)*float(shape.growth)
 pace=rig.get_meta("pace")*rig.scale.z
 eye_level=HEIGHT[dna.rig] if dna.rig=="fish" else HEIGHT[dna.rig]*rig.scale.y
 if dna.rig=="fish":rig.position.y=eye_level
 var material:=ShaderMaterial.new()
 material.shader=COAT
 var fur:Dictionary=dna.coat
 material.set_shader_parameter("pigment",fur.tone)
 material.set_shader_parameter("glow",fur.shine)
 material.set_shader_parameter("phase",fur.phase)
 material.set_shader_parameter("bands",fur.bands)
 material.set_shader_parameter("flecks",fur.pattern=="flecks")
 material.set_shader_parameter("crest",shape.crest)
 rig.get_node("Surface").material_override=material
 gait=rig.get_node("Gait")
 gait.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 phase=fur.phase
 gait.play("rest")
 gait.seek(fposmod(phase,gait.current_animation_length),true)

func animate(dt:float,distance:float)->void:
 phase+=dt
 var stepping:=distance>.00001
 var next:="move" if stepping else "rest"
 if behavior=="Feeding" and gait.has_animation("feed"):next="feed"
 if gait.current_animation!=next:gait.play(next,.16)
 gait.speed_scale=clampf(distance/maxf(.00001,dt*pace),.3,2.4) if stepping else .87+genes.activity*.18
 gait.advance(dt)
 if genes.rig=="fish":
  rig.position.y=eye_level+.075*sin(phase*2.25)
  rig.rotation.z=.075*sin(phase*3.)
