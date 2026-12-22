# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
## The sky, water and directional light share one bearing in sector coordinates.
## Project that light into the active view, including the photo camera. Avoid
## requesting a depth copy when the source is behind us or outside the window.
var filter:=ShaderMaterial.new()
var video
var source:DirectionalLight3D
var sun_colour:=Vector3.ONE
var strength:=0.
var field_gain:=1.
var flight_gain:=1.
var envelope:=0.
var detail:=0

func configure(sun:DirectionalLight3D) -> void:
 source=sun
 var plate:=QuadMesh.new()
 plate.size=Vector2(2,2)
 mesh=plate
 name="SolarShafts"
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 filter.shader=preload("res://shaders/solar_shafts.gdshader")
 filter.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 filter.render_priority=-7
 material_override=filter
 # The shader projects its own vertices, outside the mesh's local bounds.
 top_level=true;global_transform=Transform3D.IDENTITY
 custom_aabb=AABB(Vector3.ONE*-6000.,Vector3.ONE*12000.)
 ignore_occlusion_culling=true
 video=get_node_or_null("/root/GameDisplay")
 if video:video.changed.connect(refresh)
 refresh()
 hide()

func refresh() -> void:
 detail={"Basic":0,"Standard":1,"Full":2}[video.values.Lighting] if video else 1
 filter.set_shader_parameter("samples",14 if detail==2 else 8)

func illuminate(air:float,cover:float,twilight:float,haunted:bool) -> void:
 envelope=air
 var tint:=source.light_color.srgb_to_linear()
 sun_colour=Vector3(tint.r,tint.g,tint.b)
 strength=lerpf(.085,.28+.32*twilight,air)*(1.-cover)
 if haunted:strength*=.48

func _process(_delta:float) -> void:
 var camera:=get_viewport().get_camera_3d()
 var gain:=strength*flight_gain*lerpf(field_gain,1.,envelope)
 if not camera or not source.is_visible_in_tree() or detail==0 or gain<.001 or camera.projection!=Camera3D.PROJECTION_PERSPECTIVE:
  hide();return
 var bearing:=source.global_basis.z
 if -camera.global_basis.z.dot(bearing)<.12:
  hide();return
 var size:=get_viewport().get_visible_rect().size
 if size.x<=0. or size.y<=0.:hide();return
 var uv:=camera.unproject_position(camera.global_position+bearing*100.)/size
 var edge:=minf(minf(uv.x,1.-uv.x),minf(uv.y,1.-uv.y))
 if edge<=0.:
  hide();return
 gain*=smoothstep(.0,.10,edge)*sqrt(source.light_energy)
 filter.set_shader_parameter("center",uv)
 filter.set_shader_parameter("radius",Vector2(size.y/size.x,1.)*.70)
 filter.set_shader_parameter("radiance",sun_colour*gain)
 show()
