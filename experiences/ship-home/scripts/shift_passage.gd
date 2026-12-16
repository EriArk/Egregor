# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
## Ship-local volume. Its aperture closes before the scenery changes and
## reopens after the destination's first draw, including when a job runs late.
const CLOSED:=.24
const REVEAL:=.60
var ink:=ShaderMaterial.new()
var covered:=false
var departure:Color
var arrival:Color
var tint:Color
var reflection:=0.
var bearing:=Vector3.ZERO

func _init() -> void:
 name="ShiftPassage"
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var shell:=BoxMesh.new()
 shell.size=Vector3.ONE*46.
 mesh=shell
 ink.shader=preload("res://shaders/shift_passage.gdshader")
 ink.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 ink.render_priority=-5
 material_override=ink
 add_to_group("field_streams")
 hide()

func sync(f) -> void:
 var a=f.avionics
 if a.route<0 or (a.charge<=0. and a.transit<=0.):
  if visible:hide()
  covered=false
  reflection=0.
  return
 if not visible:
  ink.set_shader_parameter("departure_axis",f.attitude.transposed()*a.jump_axis())
  departure=a.Regions.TINTS[a.sector]
  arrival=a.Regions.TINTS[a.route]
  ink.set_shader_parameter("departure",departure)
  ink.set_shader_parameter("arrival",arrival)
  show()
 var progress:float=0. if a.charge>0. else 1.-a.transit/a.SHIFT_TIME
 var cover:=smoothstep(0.,CLOSED,progress)*(1.-smoothstep(REVEAL,1.,progress))
 covered=progress>=CLOSED and progress<=REVEAL
 # The charged filaments recede into the passage without a blank frame.
 var charge:float=a.charge/3. if a.charge>0. else 1.-smoothstep(0.,.22,progress)
 var elapsed:float=a.shift_elapsed if a.transit>0. else a.charge-3.
 tint=departure.lerp(arrival,smoothstep(.12,.88,progress))
 reflection=lerpf(.13*charge*charge,.34+.07*sin(elapsed*3.),cover)
 bearing=Vector3(.56*sin(elapsed*1.7),.62,-.48)
 ink.set_shader_parameter("charge",charge)
 ink.set_shader_parameter("progress",progress)
 ink.set_shader_parameter("cover",cover)
 ink.set_shader_parameter("elapsed",elapsed)
