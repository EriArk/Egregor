# SPDX-License-Identifier: GPL-3.0-or-later
extends MultiMeshInstance3D
## One camera-centred volume, with seed positions fixed in the sector axes.
## Only translation advects it. Yawing in place must not suggest forward thrust.
var material:=ShaderMaterial.new()
var travel:=Vector3.ZERO
var previous:=Vector3.ZERO
var remote_motion:=Vector3.ZERO
var source:Node3D
var last_sector:=-1

func _init():
 hide()
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_to_group("sky_particles")
 var shader:=Shader.new()
 shader.code="""
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, blend_add, fog_disabled;
uniform vec3 travel;
uniform vec3 wake;
uniform float strength;
varying float intensity;
void vertex() {
 vec3 seed = INSTANCE_CUSTOM.xyz;
 vec3 p = mod(104.0*seed-travel+52.0,104.0)-52.0;
 float r = length(p);
 float variation = INSTANCE_CUSTOM.w;
 // Sparse glints moving with the local current rather than a constant veil.
 float light = .16+.58*variation*variation;
 intensity = strength * light * smoothstep(8.0,15.0,r) * (1.0-smoothstep(35.0,51.0,r));
 vec3 view = mat3(MODELVIEW_MATRIX)*p;
 vec3 tail = mat3(MODELVIEW_MATRIX)*wake;
 // Expand across the projected motion. Even a head-on speck keeps a small round tip.
 vec3 ray = view / max(r,0.001);
 vec3 tangent = tail-ray*dot(ray,tail);
 float extent = length(tangent);
 vec3 along = extent>0.0001 ? tangent/extent : vec3(0.0,1.0,0.0);
 float width = (0.0010 + 0.0011*variation)*r;
 VERTEX = view + along*(VERTEX.y*(width+extent)) + cross(ray,along)*VERTEX.x*width;
}
void fragment() {
 float edge = max(0.0,1.0-abs(UV.x*2.0-1.0));
 ALBEDO = vec3(0.69,0.88,1.0);
 ALPHA = intensity * edge * smoothstep(0.0,0.82,UV.y) * (1.0-smoothstep(0.82,1.0,UV.y));
}
"""
 material.shader=shader
 material_override=material
 var batch:=MultiMesh.new()
 batch.transform_format=MultiMesh.TRANSFORM_3D
 batch.use_custom_data=true
 batch.mesh=QuadMesh.new()
 batch.instance_count=720
 var rng:=RandomNumberGenerator.new()
 rng.seed=7011
 for i in batch.instance_count:
  batch.set_instance_transform(i,Transform3D.IDENTITY)
  batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
 multimesh=batch
 custom_aabb=AABB(Vector3.ONE*-54.,Vector3.ONE*108.)

func update_view(ship,dt:float) -> void:
 var flight=ship.flight
 var remote_kite:bool=ship.crew.panel.camera_view
 var kite:bool=ship.fighter.active or remote_kite
 var camera:=get_viewport().get_camera_3d()
 if not camera or (not kite and (not (ship.walker.seated or ship.crew.seat>0) or flight.mode!=flight.Mode.FLYING or flight.avionics.transit>0.)):
  source=null;hide();return
 var vehicle:Node3D=ship.crew.wing if remote_kite else (ship.fighter if kite else flight)
 var at:Vector3=vehicle.position if kite else (flight.expedition.point if flight.expedition.away() else flight.location)
 var speed:Vector3=ship.fighter.speed if kite else flight.velocity
 if remote_kite or (not kite and flight.remote_helm):
  # Crew snapshots carry interpolated positions. Exclude boarding and jumps.
  if vehicle!=source or last_sector!=flight.avionics.sector or previous.distance_squared_to(at)>6400.:
   remote_motion=Vector3.ZERO
  elif dt>0.:
   remote_motion=remote_motion.lerp((at-previous)/dt,1.-exp(-dt*10.))
  speed=remote_motion
 previous=at;source=vehicle;last_sector=flight.avionics.sector
 var rate:=speed.length()
 if rate<.45:hide();return
 # Compress cruise speeds so trails remain short on slower displays.
 var flow:=speed.normalized()*minf(rate,14.+sqrt(rate)*2.5)
 travel=(travel+flow*dt).posmod(104.)
 global_transform=Transform3D(flight.attitude.transposed(),camera.global_position)
 material.set_shader_parameter("travel",travel)
 material.set_shader_parameter("wake",flow*(.016+.008*smoothstep(22.,130.,rate)))
 material.set_shader_parameter("strength",smoothstep(.45,8.,rate)*(1.-clampf(flight.local_air,0.,1.)))
 show()
