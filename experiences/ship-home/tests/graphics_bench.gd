# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Use an isolated data home, a real GPU and no fixed timestep.
const FRAMES:=150
var ship
var out:=OS.get_environment("SHIP_CAPTURE_DIR")
var video

func _initialize() -> void:run.call_deferred()

func run() -> void:
 if DisplayServer.get_name()=="headless" or not OS.has_environment("SHIP_TEST_DESCRIPTOR") or FileAccess.file_exists("user://display.cfg"):
  push_error("Use a clean profile, test avatar and real display");quit(1);return
 video=root.get_node("GameDisplay")
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 var appearance=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR")))
 appearance["profile"]="performance-sample";ship._appearance(appearance);ship._pause(false)
 var f=ship.flight
 RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
 for i in 45:await RenderingServer.frame_post_draw
 print("INFO ",RenderingServer.get_video_adapter_name()," ",root.size," ",video.recommended," current=",video.preset())
 for pose in ["cabin","engineering","island","bridge"]:
  if pose=="engineering" and not ship.approach_station("switchboard"):
   push_error("Cannot reach service deck");quit(1);return
  if pose=="island":
   f.reset(1);ship._outside(true)
   ship.walker.position=Vector3(0,f.GROUND_Y+.1,-9);ship.walker.yaw=0.;ship.walker.pitch=-.12;ship.walker.velocity=Vector3.ZERO
  if pose=="bridge":
   ship.walker.position=Vector3(0,0.1,-2);ship._outside(false);f.reset(0);ship.walker.sit()
   f.mode=f.Mode.FLYING;f.location=Vector3(240,110,270);f.attitude=Basis.looking_at(Vector3(-.99,-.03,.085));f.sync_view()
  for i in 26:await RenderingServer.frame_post_draw
  if "--live" in OS.get_cmdline_user_args():
   await live(pose)
   continue
  for variant in ["default","off","default-repeat"]:
   # Only change in-memory values. Don't save or let scaling/caps mask a slow frame.
   video.values=video.defaults()
   video.values["Vertical sync"]="Off";video.values["Adaptive resolution"]="Off"
   if variant=="off":video.values.Shadows="Off"
   video.apply();Engine.max_fps=0
   for i in 30:await RenderingServer.frame_post_draw
   if pose=="island" and not ship.walker.is_on_floor():
    push_error("Pilot off terrain");quit(1);return
   await sample(pose,variant)
 ship.queue_free();await process_frame;print("DONE");quit()

func sample(pose:String,variant:String) -> void:
 var frames:=[];var gpu:=[];var draws:=[]
 var rid:=root.get_viewport_rid()
 var start:=Time.get_ticks_usec();var prior:=start
 for i in FRAMES:
  await RenderingServer.frame_post_draw
  if not root.has_focus() or paused:
   push_error("Lost focus");quit(1);return
  var now:=Time.get_ticks_usec()
  frames.append((now-prior)/1000.);prior=now
  gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
  draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
 frames.sort();gpu.sort();draws.sort()
 print("POSE %s %s %s %d fps=%.1f p50=%.2f p95=%.2f gpu=%.2f draws=%d"%[
  pose,variant,video.values.Shadows,video.percent,FRAMES*1000000./(prior-start),
  frames[FRAMES/2],frames[ceili(.95*FRAMES)-1],gpu[FRAMES/2],draws[FRAMES/2]])
 if variant=="default" and out!="":root.get_texture().get_image().save_jpg(out+"/"+pose+".jpg",.93)

# V-sync, game frame limiter and adaptive resolution remain active on this path.
func live(pose:String) -> void:
 print("INFO ",pose," max ",Engine.max_fps," vsync ",DisplayServer.window_get_vsync_mode())
 ship.walker.pitch=-.13
 var prior=Time.get_ticks_usec()
 for sec in 9:
  if paused or not root.has_focus():push_error("Lost focus");quit(1);return
  var n=0;var frames=[]
  var start=Time.get_ticks_usec();prior=start
  while prior-start<1000000:
   if pose!="bridge":ship.walker.yaw=sin((prior*0.000001)*.8)*.68
   await RenderingServer.frame_post_draw
   n+=1
   var now=Time.get_ticks_usec()
   frames.append((now-prior)/1000.);prior=now
  frames.sort()
  print("POSE %s %d scale=%d fps=%.1f p95=%.2f focus=%s"%[pose,sec,video.percent,n*1000000./(prior-start),frames[ceili(.95*n)-1],root.has_focus()])
 if out!="":root.get_texture().get_image().save_jpg(out+"/"+pose+".jpg",.92)
