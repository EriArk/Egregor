# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Repeatable Vulkan route probe. All coordinates use the actual sector catalogue.
var home
var out:=OS.get_environment("SHIP_CAPTURE_DIR")
func _initialize() -> void:run.call_deferred()

func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.appearance_changed.disconnect(home._appearance)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host();home.store.directory="user://frame-probe"
 home._load_profile("probe");home._pause(false);home.walker.sit();home.message_time=0
 var f=home.flight
 var a=f.avionics
 home.set_physics_process(false)
 Engine.max_fps=0
 RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 for pose in ["berth","cruise","source","approach","combat","transit"]:
  f.reset(2 if pose=="combat" else 0)
  if pose!="berth":f.mode=f.Mode.FLYING
  match pose:
   "cruise":
    a.cruise=true;f.location=Vector3(240,110,270);f.attitude=Basis.looking_at(Vector3(-.99,-.03,.085))
   "source":
    f.location=Vector3(3200,500,0);f.attitude=Basis.looking_at(-a.Regions.CENTRES[a.sector].normalized())
   "approach":
    f.location=f.BERTHS[1]+Vector3(0,14,38);a.select(a.Regions.BERTH_CONTACT[1])
   "combat":
    a.select(a.WARDEN);f.location=a.position_of(a.WARDEN)+Vector3(0,4,60)
    f.attitude=Basis.looking_at(a.position_of(a.WARDEN)-f.location)
    a.deployed=true;a.lock_id=a.WARDEN
   "transit":
    a.route=1;a.transit=1.0;f.location=Vector3(3200,500,0)
  f.sync_view()
  for i in 40:await RenderingServer.frame_post_draw
  var times:Array[float]=[];var gpu:Array[float]=[];var cpu:Array[float]=[];var calls:Array[int]=[]
  var start:=Time.get_ticks_usec()
  for i in 180:
   if pose=="cruise":
    f.location-=f.attitude.z*(a.Regions.CRUISE_SPEED/60.0);f.sync_view()
   await RenderingServer.frame_post_draw
   var now:=Time.get_ticks_usec()
   times.append((now-start)/1000.0);start=now
   gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
   cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
   calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
  times.sort();gpu.sort();cpu.sort();calls.sort()
  print("POSE ",JSON.stringify({"pose":pose,"ms":[times[90],times[171]],"gpu":[gpu[90],gpu[171]],"cpu":[cpu[90],cpu[171]],"draws":calls[90],"bytes":Performance.get_monitor(Performance.MEMORY_STATIC)}))
  if not out.is_empty():root.get_texture().get_image().save_jpg(out+"/"+pose+".jpg",.92)
 home.queue_free();await process_frame;quit()
