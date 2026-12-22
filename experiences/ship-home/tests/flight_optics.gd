# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Matched flight-deck, directional field and translation captures. Uses a disposable profile.
var out:=OS.get_environment("SHIP_CAPTURE_DIR")
var home
var camera:=Camera3D.new()
func _initialize() -> void:run.call_deferred()

func shot(label:String) -> void:
 for i in 3:await process_frame
 await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_jpg(out+"/"+label+".jpg",0.92)==OK)

func run() -> void:
 assert(not out.is_empty())
 DirAccess.make_dir_recursive_absolute(out)
 home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.appearance_changed.disconnect(home._appearance)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host()
 home.store.directory="user://optics"
 home._load_profile("flight-optics")
 home._pause(false)
 home.walker.sit()
 home.message_time=0
 var f=home.flight
 var nav=f.avionics
 f.mode=f.Mode.FLYING
 f.location=Vector3(3500,420,3000)
 f.attitude=Basis.IDENTITY
 f.sync_view()
 for i in 35:await process_frame
 await shot("forward")
 var samples:Array[float]=[]
 var cpu:Array[float]=[]
 var gpu:Array[float]=[]
 var draws:Array[int]=[]
 Engine.max_fps=0
 RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
 await create_timer(.75).timeout
 var previous:=Time.get_ticks_usec()
 for i in 360:
  await RenderingServer.frame_post_draw
  var now:=Time.get_ticks_usec()
  samples.append((now-previous)/1000.0)
  cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
  gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
  draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
  previous=now
 samples.sort();cpu.sort();gpu.sort();draws.sort()
 print("FLIGHT PROFILE ",JSON.stringify({"ms_p50":samples[180],"ms_p95":samples[342],"draws":draws[180],"memory_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"cpu_p50":cpu[180],"cpu_p95":cpu[342],"gpu_p50":gpu[180],"gpu_p95":gpu[342]}))
 home.instruments.open("Power")
 await create_timer(.75).timeout
 await shot("power")
 home.instruments.open("")
 # A separate world uses the identical flight environment without cockpit/celestial occlusion.
 var view:=SubViewport.new()
 view.size=Vector2i(800,450)
 view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 view.world_3d=World3D.new()
 root.add_child(view)
 view.world_3d.environment=home.art.sky_environment
 view.add_child(camera)
 camera.current=true
 home.set_process(false)
 home.set_physics_process(false)
 var material:ShaderMaterial=home.art.sky_environment.sky.sky_material
 material.set_shader_parameter("field_time",12.0)
 var video:=OS.get_environment("SHIP_OPTICS_MOTION")=="1"
 for region in [0,1,2,3]:
  nav.sector=region
  f.location=nav.ORIGINS[region]+Vector3(3500,420,3000)
  f.sync_view()
  camera.rotation=Vector3(-0.14,0,0)
  await sky_shot(view,"region-%d-wrap"%region)
  # Compare the old wrap with its one-pixel neighbours. A true line has a local
  # gradient on both sides; a chart-cut jump adds an isolated centre-column step.
  var frame:=view.get_texture().get_image()
  var mid:=frame.get_width()/2
  var peak:=0.0
  for y in frame.get_height():
   var l:=frame.get_pixel(mid-1,y)
   var r:=frame.get_pixel(mid,y)
   var excess:=absf(l.get_luminance()-r.get_luminance())-maxf(absf(l.get_luminance()-frame.get_pixel(mid-2,y).get_luminance()),absf(r.get_luminance()-frame.get_pixel(mid+1,y).get_luminance()))
   peak=maxf(peak,excess)
  print("WRAP ",region," peak excess ",peak)
  if OS.get_environment("SHIP_ASSERT_CONTINUITY")=="1" and peak>.04:
   push_error("Longitude wrap discontinuity in region %d"%region)
   quit(1);return
  camera.look_at(camera.position-nav.Regions.CENTRES[region].normalized(),Vector3.UP)
  await sky_shot(view,"region-%d-source"%region)
  camera.rotate_object_local(Vector3.UP,PI)
  await sky_shot(view,"region-%d-quiet"%region)
 nav.sector=0
 for i in (96 if video else 2):
  var t:=float(i)/(95 if video else 1)
  f.location=Vector3(0,0,0).lerp(Vector3(10000,1700,-3200),t)
  f.sync_view()
  camera.rotation=Vector3(-0.14,0,0)
  await sky_shot(view,"move-%03d"%i)
  camera.rotation=Vector3(1.57*sin(TAU*t),TAU*t,0.75*sin(TAU*t))
  await sky_shot(view,"turn-%03d"%i)
 view.queue_free();home.queue_free()
 await process_frame
 print("FLIGHT OPTICS CAPTURED")
 quit()

func sky_shot(view:SubViewport,label:String) -> void:
 await RenderingServer.frame_post_draw
 assert(view.get_texture().get_image().save_jpg(out+"/"+label+".jpg",0.92)==OK)
