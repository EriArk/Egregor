# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The pier is fixed in island coordinates. Neither a travelling passenger
## nor a turning cabin camera can move the sky, wind or water with the ship.
const Plan=preload("plan.gd")
const SEA:=-.95
const MIRROR_LAYER:=1<<12
const ASSETS:="res://assets/pier03/coast/"
const FLIP:=Basis(Vector3.RIGHT,Vector3.DOWN,Vector3.BACK)
var lagoon:=ShaderMaterial.new()
var mirror:SubViewport
var reflected:Camera3D
var sky:ShaderMaterial
var craft:Node3D
var quality:=0
var flight
var village:ShaderMaterial
var cedar:ShaderMaterial

# The detailed shore is unloaded independently of the atlas coast. Bind
# its new meshes on every visit, also when the reflection camera exists.
func bind_quay(wharf:Node3D)->void:
 cedar=wharf.cedar
 include_meshes(wharf)

func install(f,ground:MeshInstance3D,climate)->void:
 flight=f
 var island:=ground.get_parent()
 island.add_child(self)
 name="OrchardWeather"
 var soil:ShaderMaterial=climate.ground
 soil.shader=preload("res://shaders/pier03/land.gdshader")
 for pair in [["sod","turf"],["soil","loam"],["crag","granite"],["veins","fault"],["eddies","ripples"]]:
  soil.set_shader_parameter(pair[0],load(ASSETS+pair[1]+".res"))
 soil.set_shader_parameter("tracks",ImageTexture.create_from_image(preload("lanes.gd").FIELD))
 var clouds=load(ASSETS+"cumulus.res")
 sky=f.art.sky_environment.sky.sky_material
 sky.set_shader_parameter("apple_bank",clouds)
 lagoon.shader=preload("res://shaders/pier03/lagoon.gdshader")
 lagoon.set_shader_parameter("apple_bank",clouds)
 lagoon.set_shader_parameter("ripple",load(ASSETS+"ripples.res"))
 var water:=island.get_node("Water") as MeshInstance3D
 water.mesh.surface_set_material(0,lagoon)
 set_process(false)

func set_weather(active:bool,light:Dictionary={},air:=0.,level:=0,observer:=Vector3.ZERO)->void:
 sky.set_shader_parameter("over_orchard",active)
 if not active:
  set_process(false)
  pause_mirror()
  return
 if village:village.set_shader_parameter("daylight",light.day)
 if cedar:
  var sun:Vector3=Plan.LOCAL.basis.inverse()*light.ray
  var offset:Vector3=-sun*4.15/maxf(.31,sun.y)
  var strength:float=smoothstep(.06,.43,sun.y)*light.day*(1.-flight.climates[1].weather.rain*.75)
  cedar.set_shader_parameter("canopy",Vector3(offset.x,offset.z,strength))
 quality=level
 lagoon.set_shader_parameter("quality",quality)
 lagoon.set_shader_parameter("vault_light",light.ray)
 lagoon.set_shader_parameter("day_factor",light.day)
 lagoon.set_shader_parameter("twilight",light.edge)
 lagoon.set_shader_parameter("rain",flight.climates[1].weather.rain)
 var tint:=Vector3.ONE.lerp(light.light,air)
 lagoon.set_shader_parameter("light_filter",tint)
 var climate=flight.climates[1]
 climate.Weather.reflect_lamps(lagoon,climate.porches,observer,to_global(observer),global_basis,level)
 set_process(DisplayServer.get_name()!="headless")

# Only a small set of real objects from the cove is visible in the
# reflection camera. The water itself, sky effects, HUD and the ship's
# interior stay out. Use the analytical sky outside the cove or on Basic.
func include_meshes(root:Node)->void:
 if not root:return
 for child:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  if child.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or child.name==&"Saloon":continue
  child.layers|=MIRROR_LAYER

func start_mirror()->void:
 mirror=SubViewport.new()
 mirror.disable_3d=false
 mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
 mirror.msaa_3d=Viewport.MSAA_DISABLED
 mirror.world_3d=get_world_3d()
 mirror.mesh_lod_threshold=3.
 mirror.positional_shadow_atlas_size=0
 add_child(mirror)
 reflected=Camera3D.new()
 mirror.add_child(reflected)
 reflected.cull_mask=MIRROR_LAYER
 reflected.near=.046;reflected.far=58.
 reflected.current=true
 var fill:Environment=flight.art.sky_environment.duplicate(false)
 fill.ssao_enabled=false;fill.ssil_enabled=false;fill.glow_enabled=false;fill.volumetric_fog_enabled=false
 fill.fog_enabled=false
 reflected.environment=fill
 if craft:include_meshes(craft)
 lagoon.set_shader_parameter("mirror",mirror.get_texture())

func pause_mirror()->void:
 if not mirror:return
 if mirror.render_target_update_mode!=SubViewport.UPDATE_DISABLED:
  mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
 lagoon.set_shader_parameter("reflection",0.)

func _process(_delta:float)->void:
 if not is_visible_in_tree():
  pause_mirror();return
 var camera:=get_viewport().get_camera_3d()
 if not camera:return
 var frame:=global_transform.affine_inverse()*camera.get_camera_transform()
 lagoon.set_shader_parameter("flow_time",flight.coast.clock)
 var centre:=Plan.LOCAL*Plan.BERTH
 if not craft:
  var home=flight.get_parent()
  if home and "lines" in home and home.lines.size()>1:craft=home.lines[1]
 if craft:
  var here:=to_local(craft.global_position)
  lagoon.set_shader_parameter("alongside",1.-smoothstep(1.,6.5,here.distance_to(centre)))
 var range_to_water:=frame.origin.distance_to(centre)
 if quality==0 or range_to_water>31. or frame.origin.y<SEA+.02 or camera.projection!=Camera3D.PROJECTION_PERSPECTIVE:
  pause_mirror();return
 if not mirror:start_mirror()
 var size:=get_viewport().get_visible_rect().size
 var width:=512 if quality>1 else 320
 var target:=Vector2i(width,maxi(64,roundi(width*size.y/maxf(1.,size.x))))
 if mirror.size!=target:mirror.size=target
 var fill:=reflected.environment
 fill.sky_rotation=flight.art.sky_environment.sky_rotation
 fill.ambient_light_color=flight.art.sky_environment.ambient_light_color
 fill.ambient_light_energy=flight.art.sky_environment.ambient_light_energy
 frame.origin.y=SEA*2.-frame.origin.y
 frame.basis=FLIP*frame.basis*FLIP
 reflected.global_transform=global_transform*frame
 reflected.keep_aspect=camera.keep_aspect
 reflected.fov=camera.fov
 mirror.render_target_update_mode=SubViewport.UPDATE_ONCE
 lagoon.set_shader_parameter("reflection",1.-smoothstep(19.,31.,range_to_water))
