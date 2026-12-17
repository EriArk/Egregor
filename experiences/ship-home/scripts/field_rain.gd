# SPDX-License-Identifier: GPL-3.0-or-later
extends MultiMeshInstance3D
## A camera-local volume with island-space motion. All drops share one draw.
## The ground depth clips the fall. Never start the volume inside a building.
const BUDGET=[240,520,920]
var ink:ShaderMaterial
var check_at:=Vector3.INF
var indoors:=false

func build(seed_id:int)->void:
 var rng:=RandomNumberGenerator.new()
 rng.seed=seed_id
 var plane:=QuadMesh.new()
 ink=ShaderMaterial.new()
 ink.shader=preload("field_rain.gdshader")
 plane.material=ink
 var cluster:=MultiMesh.new()
 cluster.transform_format=MultiMesh.TRANSFORM_3D
 cluster.use_custom_data=true
 cluster.mesh=plane;cluster.instance_count=BUDGET[-1]
 for i in cluster.instance_count:
  cluster.set_instance_transform(i,Transform3D.IDENTITY)
  cluster.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
 multimesh=cluster
 custom_aabb=AABB(Vector3(-10.,-7.,-10.),Vector3(20.,14.,20.))
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func follow(land,detail:int,now:float)->void:
 var r=land.rhythm
 if r.rain<.025:
  hide();return
 var cam:=get_viewport().get_camera_3d()
 if not cam:hide();return
 var eye:Vector3=land.to_local(cam.global_position)
 if eye.distance_squared_to(check_at)>.16:
  check_at=eye
  var p:=Vector2(eye.x,eye.z)
  indoors=land.plan.Plan.occupied(land.plan.layout,p,.65) or land.plan.cut.has_point(p)
  if land.plan.square:
   for plot:Rect2 in land.plan.Coast.MARKET_PLOTS:
    if plot.grow(.65).has_point(p):indoors=true;break
 if indoors:hide();return
 if not multimesh:build(land.climate.tile_seed)
 position=eye
 multimesh.visible_instance_count=ceili(BUDGET[clampi(detail,0,2)]*r.rain)
 var offset:Vector2=land.weather.offset*3.
 var drift:=Vector3(offset.x,fposmod(-now*10.,12.),offset.y)-eye
 ink.set_shader_parameter("drift",drift)
 ink.set_shader_parameter("breeze",land.weather.velocity)
 ink.set_shader_parameter("strength",smoothstep(.02,.3,r.rain))
 var cover:=Vector3.UP*100.
 if r.bower>=0:cover=land.model.points[r.bower]-eye
 ink.set_shader_parameter("canopy",cover)
 show()
