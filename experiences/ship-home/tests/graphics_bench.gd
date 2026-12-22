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
 var lift:bool="--lift" in OS.get_cmdline_user_args()
 var staged:bool=lift or "--staged" in OS.get_cmdline_user_args()
 ship=load("res://main.tscn").instantiate()
 if staged:
  if OS.has_environment("OCTOFOX_SHIP_LAUNCH"):
   push_error("Run without account services");quit(1);return
  ship.staged_start=true;ship.hide()
 root.add_child(ship)
 var deadline:=Time.get_ticks_msec()+180000
 while not ship.cabin_ready:
  if Time.get_ticks_msec()>=deadline:push_error("Boarding timeout");quit(1);return
  await process_frame
 ship.show()
 if staged and (ship.outside or ship.walker.camera!=root.get_camera_3d() or not is_equal_approx(root.scaling_3d_scale,video.percent*.01) or ship.wildlife.group!=null):
  push_error("Boarding leaked preview state");quit(1);return
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 var appearance=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR")))
 appearance["profile"]="performance-sample";ship._appearance(appearance);ship._pause(false)
 var f=ship.flight
 RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
 for i in 45:await RenderingServer.frame_post_draw
 print("INFO ",RenderingServer.get_video_adapter_name()," ",root.size," ",video.recommended," current=",video.preset())
 if "--harbor" in OS.get_cmdline_user_args():
  await harbor(f)
  finish();return
 if "--refit" in OS.get_cmdline_user_args() or "--finishes" in OS.get_cmdline_user_args() or "--coach" in OS.get_cmdline_user_args() or "--fittings" in OS.get_cmdline_user_args():
  await refit()
  finish();return
 if "--surfaces" in OS.get_cmdline_user_args():
  await surfaces(f)
  finish();return
 if "--marsh" in OS.get_cmdline_user_args():
  await marsh(f)
  finish();return
 var repeat_route:bool="--crossings" in OS.get_cmdline_user_args()
 if lift or repeat_route:
  if lift:await board(f)
  if repeat_route and not failed:await crossings(f)
  finish();return
 for pose in ["cabin","engineering","island","bridge"]:
  if pose=="engineering" and not ship.approach_station("switchboard"):
   push_error("Cannot reach service deck");failed=true;finish();return
  if pose in ["island","bridge"]:move_camera(f,pose=="island")
  for i in 26:await RenderingServer.frame_post_draw
  if "--live" in OS.get_cmdline_user_args():
   await live(pose)
   if failed:finish();return
   if pose=="engineering" and "--lighting" in OS.get_cmdline_user_args() and out!="":
    var lamp:OmniLight3D=ship.art.work_lamps[1]
    ship.walker.yaw=.17
    for lit in [true,false]:
     lamp.visible=lit
     for i in 6:await RenderingServer.frame_post_draw
     root.get_texture().get_image().save_jpg(out+("/lit.jpg" if lit else "/shade.jpg"),.95)
    lamp.visible=true
   continue
  for variant in ["default","off","default-repeat"]:
   # Only change in-memory values. Don't save or let scaling/caps mask a slow frame.
   video.values=video.defaults()
   video.values["Vertical sync"]="Off";video.values["Adaptive resolution"]="Off"
   if variant=="off":video.values.Shadows="Off"
   video.apply();Engine.max_fps=0
   for i in 30:await RenderingServer.frame_post_draw
   if pose=="island" and not ship.walker.is_on_floor():
    push_error("Pilot off terrain");failed=true;finish();return
   await sample(pose,variant)
   if failed:finish();return
 if "--lighting" in OS.get_cmdline_user_args():
  await sunlight(f)
  await marsh(f)
  f.update_air(Vector3(9e5,9e5,9e5))
 finish()

func finish() -> void:
 if not failed:print("DONE")
 # Retire the cameras and deferred GPU resources just as in a normal session.
 var closing=preload("res://scripts/ship_shutdown.gd").new()
 root.add_child(closing);closing.begin(ship,int(failed))

func move_camera(f,shore:bool) -> void:
 var pilot=ship.walker
 if shore:
  pilot.stand(Vector3(0,.1,-2))
  f.reset(1);ship._outside(true)
  pilot.position=Vector3(0,f.GROUND_Y+.1,-9)
  pilot.velocity=Vector3.ZERO;pilot.yaw=0.;pilot.pitch=-.12
 else:
  pilot.position=Vector3(0,.1,-2);ship._outside(false);f.reset(0);pilot.sit()
  f.mode=f.Mode.FLYING;f.location=Vector3(240,110,270)
  f.attitude=Basis.looking_at(Vector3(-.99,-.03,.085));f.sync_view()

# Cross the atmosphere boundary repeatedly with both live cameras and the
# automatic scaler. This is a render stress test, not a docking simulation.
func crossings(f) -> void:
 for lap in 6:
  for shore in [true,false]:
   var pilot=ship.walker
   var start:=Time.get_ticks_usec()
   var last:=start
   var peak:=0
   var resizes:=0
   var scale:int=video.percent
   move_camera(f,shore)
   var n:=0
   while last-start<3000000:
    if shore:pilot.yaw=sin(n*.022)*.68
    await RenderingServer.frame_post_draw
    if paused or not root.has_focus() or root.get_camera_3d()!=(pilot.camera if shore else pilot.pilot_camera):
     push_error("Lost view during crossing");failed=true;return
    var now:=Time.get_ticks_usec()
    peak=maxi(peak,now-last);last=now;n+=1
    if scale!=video.percent:
     resizes+=1;scale=video.percent
   print("CROSS %d %s frames=%d fps=%.1f max=%.1f scale=%d changes=%d"%[lap,"shore" if shore else "bridge",n,n*1000000./(last-start),peak*.001,scale,resizes])

func sample(pose:String,variant:String) -> void:
 var frames:=[];var gpu:=[];var draws:=[]
 var rid:=root.get_viewport_rid()
 var start:=Time.get_ticks_usec();var prior:=start
 for i in FRAMES:
  await RenderingServer.frame_post_draw
  if not root.has_focus() or paused:
   push_error("Lost focus");failed=true;return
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
  if paused or not root.has_focus():push_error("Lost focus");failed=true;return
  var n=0;var frames=[]
  var start=Time.get_ticks_usec();prior=start
  while prior-start<1000000:
   if pose in ["cabin","engineering","island"]:ship.walker.yaw=sin((prior*0.000001)*.8)*.68
   await RenderingServer.frame_post_draw
   n+=1
   var now=Time.get_ticks_usec()
   frames.append((now-prior)/1000.);prior=now
  frames.sort()
  print("POSE %s %d scale=%d fps=%.1f p95=%.2f max=%.2f focus=%s"%[pose,sec,video.percent,n*1000000./(prior-start),frames[ceili(.95*n)-1],frames.back(),root.has_focus()])
 if out!="":root.get_texture().get_image().save_jpg(out+"/"+pose+".jpg",.92)

# Separate arriving at the berth from leaving it. Include the first frame,
# avoid any readback inside the measured interval and repeat at the same yaw.
var failed:=false
var times:Array[float]=[]
var prior_us:=0
var draws_at_start:=0
func begin_interval() -> void:
 times.clear()
 draws_at_start=int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))
 prior_us=Time.get_ticks_usec()

func record() -> void:
 var now:=Time.get_ticks_usec()
 times.append((now-prior_us)*.001)
 prior_us=now
 if not root.has_focus() or paused:failed=true

func report(label:String) -> void:
 if times.is_empty():failed=true;return
 var first:=times[0]
 times.sort()
 print("PHASE %s frames=%d first=%.1f p95=%.1f max=%.1f draws_compiled=%d scale=%d"%[
  label,times.size(),first,times[ceili(times.size()*.95)-1],times.back(),
  int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))-draws_at_start,video.percent])

func board(f) -> void:
 var w=ship.walker
 begin_interval()
 f.reset(1)
 for i in 70:
  await RenderingServer.frame_post_draw
  record()
 report("arrival")
 for pass_index in 2:
  if pass_index==0 and not ship.approach_station("dock_lift"):
   push_error("Dock lift unavailable");failed=true;return
  for leg in ["down","up"]:
   w.position=ship.studio.exit_lift.position+Vector3.UP*.06
   w.velocity=Vector3.ZERO;w.yaw=0.;w.pitch=-.13
   for i in 12:await RenderingServer.frame_post_draw
   if ship._station()!="dock_lift":
    push_error("Lost lift interaction");failed=true;return
   begin_interval()
   ship._interact()
   while ship.riding and times.size()<500:
    await RenderingServer.frame_post_draw
    record()
   report(leg+str(pass_index))
   if ship.riding or ship.outside!=(leg=="down"):
    push_error("Lift did not complete");failed=true;return
   if leg=="up":continue
   for sec in 7:
    begin_interval()
    var start:=prior_us
    while prior_us-start<1000000:
     w.yaw=sin((sec+(prior_us-start)*.000001)*.8)*1.25
     await RenderingServer.frame_post_draw
     record()
    report("shore%d.%d"%[pass_index,sec])
   if out!="":root.get_texture().get_image().save_jpg(out+"/shore"+str(pass_index)+".jpg",.92)

# Keep the same forest, weather, viewpoint and resolution while switching
# just the bank layer. This isolates its cost from the canopy and terrain.
func marsh(f) -> void:
 var contact:=9
 ship._set_ship_view(true)
 var camera:=Camera3D.new()
 ship.add_child(camera)
 camera.far=3000
 ship.set_physics_process(false)
 f.reset(f.Regions.CONTACTS[contact].site)
 var climate=f.climates[contact]
 var zone:Vector4=f.air_zones[f.island_ids.find(contact)]
 var center:=Vector3(zone.x,zone.y,zone.z)
 var eye:=Vector3(-30.,2.5,6.)
 f.avionics.orbit_time=fposmod(12.-climate.phase,24.)*climate.period/24.
 f.update_air(center+eye)
 camera.global_position=f.to_global(center+eye)
 camera.look_at(f.to_global(center+Vector3(-33.,3.6,-23.)))
 camera.make_current()
 video.values["Adaptive resolution"]="Off";video.apply()
 var banks=ship.find_children("MarshVapour","MultiMeshInstance3D",true,false)
 var patch:MultiMeshInstance3D
 for bank in banks:
  if bank.multimesh.mesh.material==climate.vapour:patch=bank
 if not patch or climate.vapour.get_shader_parameter("presence")<.99:
  push_error("Missing fen vapour");failed=true;return
 print("INFO marsh count ",patch.multimesh.visible_instance_count," / ",patch.multimesh.instance_count)
 for i in 48:await RenderingServer.frame_post_draw
 for label in ["marsh","clear","repeat"]:
  patch.visible=label!="clear"
  for i in 12:await RenderingServer.frame_post_draw
  await live(label)

# Occlude the projected solar disk with a real opaque test panel. Keep the
# camera, local time, scale and exposure unchanged throughout the comparison.
func sunlight(f) -> void:
 for layer in ship.find_children("*","CanvasLayer",true,false):layer.hide()
 ship.walker.stand(Vector3(0,.1,-2))
 ship.set_physics_process(false)

 ship._set_ship_view(true)
 var contact:=1
 f.reset(f.Regions.CONTACTS[contact].site)
 var zone:Vector4=f.air_zones[f.island_ids.find(contact)]
 var climate=f.climates[contact]
 var center:=Vector3(zone.x,zone.y,zone.z)
 var eye:=Vector3(87.,3.,-19.)
 f.avionics.orbit_time=fposmod(18.-climate.phase,24.)*climate.period/24.
 f.update_air(center+eye)
 var camera:=Camera3D.new()
 ship.add_child(camera);camera.far=3000
 camera.global_position=f.to_global(center+eye)
 camera.look_at(f.to_global(center+Vector3(139.,4.,-47.)))
 camera.make_current()
 video.values["Adaptive resolution"]="Off";video.apply()
 for i in 30:await RenderingServer.frame_post_draw
 if not f.shafts.visible:
  push_error("Missing solar light");failed=true;return
 await live("sun")
 var blocker:=MeshInstance3D.new()
 var slab:=BoxMesh.new();slab.size=Vector3(1.33,4.6,.44);blocker.mesh=slab
 var paint:=StandardMaterial3D.new();paint.albedo_color=Color("222f40")
 blocker.material_override=paint;ship.add_child(blocker)
 blocker.global_position=camera.global_position+f.art.sun.global_basis.z*7.
 blocker.global_basis=camera.global_basis
 for i in 6:await RenderingServer.frame_post_draw
 if out!="":root.get_texture().get_image().save_jpg(out+"/occluded.jpg",.95)
 blocker.queue_free()
 f.shafts.set_process(false);f.shafts.hide()
 for i in 10:await RenderingServer.frame_post_draw
 await live("no-rays")
 f.shafts.set_process(true);camera.queue_free()

func harbor(f) -> void:
 ship.set_physics_process(false)
 var contact:int=f.Regions.BAZAAR_CONTACT
 f.reset(f.Regions.CONTACTS[contact].site)
 if not f.skyport:
  push_error("Stage the Crates bundle before capturing the harbor");failed=true;return
 # Depart, approach from the east over the boardwalk and use island clearance.
 f.assisted=true
 f.interact();f.tick(2.,Vector2.ZERO,0.,0.,Vector2.ZERO,false)
 if f.mode!=f.Mode.FLYING:push_error("Could not depart Bazaar pad");failed=true;return
 var pad:Vector3=f.landing_point(f.Regions.CONTACTS[contact].site)
 f.location=pad+Vector3(59,28,9);f.avionics.select(contact);f.sync_view()
 f.interact()
 if f.mode!=f.Mode.LANDING:push_error("Bazaar approach failed: "+f.clearance());failed=true;return
 for i in 125:
  if f.mode==f.Mode.BERTH:break
  f.tick(.1,Vector2.ZERO,0.,0.,Vector2.ZERO,false)
 if f.mode!=f.Mode.BERTH or f.location.distance_to(pad)>.05:
  push_error("Did not settle on the Bazaar pad");failed=true;return
 print("CHECK Bazaar Island: takeoff, assisted approach, touchdown ",f.berth)
 var league:bool="--league" in OS.get_cmdline_user_args()
 if league:
  var pc=ship.computer
  pc.open_terminal()
  await live("district")
  pc.open_service("news")
  var peer:int=pc.items.find_custom(func(x):return x.id=="trade-link")
  if peer<0:push_error("No local trade link");failed=true;return
  pc.select(peer)
  await live("directory")
  pc.close()
 ship._outside(true)
 for layer in ship.find_children("*","CanvasLayer",true,false):layer.hide()
 ship.walker.hide()
 var port:Node3D=f.skyport
 var climate=f.climates[contact]
 f.avionics.orbit_time=fposmod(14.-climate.phase,24.)*climate.period/24.
 f.update_air(f.to_local(port.global_position))
 var camera:=Camera3D.new()
 ship.add_child(camera);camera.far=3000;camera.fov=60
 camera.make_current()
 video.values["Adaptive resolution"]="Off";video.apply()
 if league:
  var quay:Node3D=f.harbor
  for shot in [["apron",Vector3(-29,20,9),Vector3(2,1.5,1)],["east",Vector3(-33,21,-17),Vector3(4,2,3)],["crew",Vector3(5.8,1.42,5.6),Vector3(10,1.25,7.6)],["tower",Vector3(-1,4.2,13),Vector3(12.5,2.5,7)],["cargo",Vector3(-2,2.2,-7),Vector3(-11,1,-12)],["shuttle",Vector3(10.4,2.28,10.25),Vector3(4.5,1,19)]]:
   await plate(camera,quay.to_global(shot[1]),quay.to_global(shot[2]),shot[0])
 else:
  for shot in [["pad",Vector3(-9,13,-94),Vector3(9,0,-60)],["berth",Vector3(28,10,-92),Vector3(8,0,-61)],["route",Vector3(-17,37,-106),Vector3(6,1,-40)],["harbor",Vector3(39,25,-46),Vector3(0,6,1)],["beacon",Vector3(-41,21,50),Vector3(0,5,-6)],["promenade",Vector3(1,2.1,-24),Vector3(0,6,7)],["arrival",Vector3(-38,34,-81),Vector3(0,4,-12)]]:
   await plate(camera,port.to_global(shot[1]),port.to_global(shot[2]),shot[0])
 camera.queue_free()
 ship._outside(false)
 f.reset(0)
 for i in 4:await RenderingServer.frame_post_draw

func plate(camera:Camera3D,eye:Vector3,aim:Vector3,label:String) -> void:
 camera.global_position=eye;camera.look_at(aim)
 for i in 6:await RenderingServer.frame_post_draw
 if not root.has_focus() or paused:
  push_error("Lost focus in "+label);failed=true;return
 if out!="":
  var status:=root.get_texture().get_image().save_jpg(out+"/"+label+".jpg",.96)
  if status!=OK:push_error("Capture failed "+label);failed=true

func surfaces(f) -> void:
 ship.set_physics_process(false);ship.set_process(false)
 for layer in ship.find_children("*","CanvasLayer",true,false):layer.hide()
 ship.walker.hide()
 video.values["Adaptive resolution"]="Off";video.apply()
 var camera:=Camera3D.new()
 ship.add_child(camera);camera.near=.06;camera.far=2900
 ship.Exterior.configure_camera(camera,true)
 camera.make_current()
 # Use a disposable stock sample. No save or inventory transaction.
 var tank:Node3D=ship.studio.aquarium
 var stock:=[]
 for i in 5:
  stock.append({"place":"tank","species":["glassfin","ribbon","loach"][i%3],"id":"%08x-8114-4491-9011-855c5818cffa"%(159347*i+210)})
 ship.studio.set_fish(stock)
 ship.studio.time=3.2;ship.studio.animate(.0)
 await plate(camera,tank.to_global(Vector3(-.90,1.30,1.99)),tank.to_global(Vector3(.0,1.1,.1)),"aquarium")
 await plate(camera,tank.to_global(Vector3(.75,1.32,1.91)),tank.to_global(Vector3(.06,1.27,.3)),"aquarium2")
 await plate(camera,Vector3(-.8,1.18,.8),Vector3(.47,.42,-3.21),"lounge")
 await plate(camera,Vector3(-.24,.63,-1.2),Vector3(-2.18,.01,-2.15),"walnut")
 await plate(camera,Vector3(1.42,.89,1.1),Vector3(3.53,.33,1.62),"walnut2")
 await plate(camera,Vector3(2.63,1.42,-1.74),Vector3(5.22,1.46,-1.94),"port")
 ship._service_visible(true)
 var floor_y:float=ship.Art.LOWER_Y
 await plate(camera,Vector3(.49,floor_y+1.16,2.15),Vector3(-.62,floor_y+.24,-2.64),"plating")
 await plate(camera,Vector3(-1.32,floor_y+.47,1.58),Vector3(.58,floor_y,-1.38),"plating2")
 await plate(camera,Vector3(.26,floor_y+.3,-.7),Vector3(-1.48,floor_y,1.18),"plating3")
 ship.Exterior.configure_camera(camera,false)
 ship._set_ship_view(true)
 f.reset(1)
 var climate=f.climates[1]
 var zone:Vector4=f.air_zones[f.island_ids.find(1)]
 var center:=Vector3(zone.x,zone.y,zone.z)
 f.avionics.orbit_time=fposmod(16.8-climate.phase,24.)*climate.period/24.
 for idx in 3:
  var angle:float=[.01,.18,.41][idx]
  var edge:Vector2=f.coast.polar(angle,f.coast.headland(angle,0.)*zone.w)
  var eye:=Vector3(edge.x-3.5,1.2,edge.y+2.7)
  f.update_air(center+eye)
  var aim:=Vector3(edge.x,.04,edge.y-.6)
  await plate(camera,f.to_global(center+eye),f.to_global(center+aim),"shore%d"%idx)
 camera.queue_free()

# Same camera path and internal resolution across revisions. Measurements
# include the avatar, instruments and HUD. Only photographs hide them.
func refit() -> void:
 video.values["Adaptive resolution"]="Off"
 video.values["Render scale"]=75 if video.recommended=="Low" else 100
 video.apply()
 var rid:=root.get_viewport_rid()
 for id in ["workbench","switchboard","fighter-bay","shield-core"]:
  if not ship.approach_station(id):
   push_error("Cannot reach "+id);failed=true;return
  var yaw:float=ship.walker.yaw
  for i in 36:await RenderingServer.frame_post_draw
  for lap in 2:
   var gpu:=[];var calls:=[];var triangles:=[]
   begin_interval()
   for i in 120:
    ship.walker.yaw=yaw+sin(i*TAU/120.)*.68
    await RenderingServer.frame_post_draw
    record()
    gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
    calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
    triangles.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
   gpu.sort();calls.sort();triangles.sort();times.sort()
   print("POSE %s %d scale=%d fps=%.2f p95=%.2f gpu=%.2f draws=%d primitives=%d"%[id,lap,video.percent,120000./times.reduce(func(a,b):return a+b),times[113],gpu[60],calls[60],triangles[60]])
   if failed:return
 if out=="":return
 ship.set_physics_process(false);ship.set_process(false)
 for layer in ship.find_children("*","CanvasLayer",true,false):layer.hide()
 ship.walker.hide()
 var camera:=Camera3D.new()
 ship.add_child(camera);camera.near=.06;camera.far=2900
 ship.Exterior.configure_camera(camera,true);camera.make_current()
 ship._service_visible(true)
 # The free camera can see through the lift even if the walker faced away.
 ship._salon_visible(true)
 if "--coach" in OS.get_cmdline_user_args():
  camera.fov=68.
  await plate(camera,Vector3(0,2.25,4.4),Vector3(0,.56,-1.9),"coach")
  await plate(camera,Vector3(-.55,1.55,.85),Vector3(-4.6,1,1.42),"fabrication")
  await plate(camera,Vector3(.22,1.5,-1.22),Vector3(-2.27,.97,-3.75),"desk")
  await plate(camera,Vector3(-1.3,1.51,2.4),Vector3(-4.4,.95,3.01),"galley")
  await plate(camera,Vector3(.15,1.76,-2.97),Vector3(.0,.92,3.97),"studio")
  await plate(camera,Vector3(-.62,1.46,-.85),Vector3(-4.01,.73,-1.82),"saloon")
  camera.queue_free();return
 if "--fittings" in OS.get_cmdline_user_args():
  await fittings(camera)
  camera.queue_free();return
 if "--finishes" in OS.get_cmdline_user_args():
  await finishes(camera)
  camera.queue_free();return
 var deck:float=ship.Art.LOWER_Y
 await plate(camera,Vector3(.49,deck+1.16,2.15),Vector3(-.62,deck+1.18,-2.64),"workshop")
 await plate(camera,Vector3(-1.72,deck+1.05,-.85),Vector3(.5,deck+1.45,3.05),"hangar")
 for id in ["switchboard","shield-core","port-drive","fuel-loop"]:
  var panel:Node3D=ship.studio.machines.panels[id]
  await plate(camera,panel.to_global(Vector3(-.65,1.32,1.89)),panel.to_global(Vector3(.04,1.32,.06)),id)
 await plate(camera,Vector3(-1.72,deck+1.19,1.4),Vector3(-4.97,deck+1.18,3.45),"cores")
 await plate(camera,Vector3(-.63,deck+1.40,2.92),Vector3(.22,deck+1.30,5.88),"bus")
 var machinery=ship.studio.machines
 var enabled:bool=ship.flight.avionics.enabled[1]
 ship.flight.avionics.enabled[1]=false
 machinery.animate(.15,ship.flight.avionics,ship.exterior)
 await plate(camera,Vector3(-1.72,deck+1.19,1.4),Vector3(-4.97,deck+1.18,3.45),"isolated")
 ship.flight.avionics.enabled[1]=enabled
 machinery.animate(.15,ship.flight.avionics,ship.exterior)
 await plate(camera,Vector3(-.28,1.35,.89),Vector3(3.6,2.57,-1.80),"dome")
 await plate(camera,Vector3(2.27,1.22,-1.12),Vector3(4.92,1.74,-2.18),"saloon")
 await plate(camera,Vector3(0,1.25,.8),Vector3(.47,1.55,-3.21),"forward")
 await plate(camera,Vector3(.52,1.21,-1.54),Vector3(.35,1.38,3.15),"aft")
 await plate(camera,Vector3(2.63,1.42,-1.74),Vector3(5.22,1.46,-1.94),"port")
 camera.queue_free()

# Keep the same seat, lamp and viewing angles across material revisions.
func finishes(camera:Camera3D) -> void:
 var cabin:Node3D=ship.studio.mission_deck.saloon
 var pilot:Node3D=ship.art.helm_root
 var tank:Node3D=ship.studio.aquarium
 var drive:Node3D=ship.studio.machines.panels["port-drive"]
 var fuel:Node3D=ship.studio.machines.panels["fuel-loop"]
 camera.fov=56.
 await plate(camera,cabin.to_global(Vector3(-1.85,1.31,.18)),cabin.to_global(Vector3(.2,.72,-.45)),"booth")
 await plate(camera,cabin.to_global(Vector3(-.56,1.10,.33)),cabin.to_global(Vector3(.21,.69,-.90)),"cloth")
 await plate(camera,cabin.to_global(Vector3(-.77,1.21,.40)),cabin.to_global(Vector3(.29,.66,.04)),"table")
 await plate(camera,pilot.to_global(Vector3(.68,1.13,-.55)),pilot.to_global(Vector3(0,.76,.50)),"chair")
 await plate(camera,Vector3(-.8,1.18,.8),Vector3(.47,.42,-3.21),"lounge")
 await plate(camera,Vector3(-.58,1.15,3.28),Vector3(0,.99,5.6),"berth")
 await plate(camera,Vector3(2.63,1.42,-1.74),Vector3(5.22,1.46,-1.94),"glass")
 await plate(camera,tank.to_global(Vector3(-1.22,1.39,2.15)),tank.to_global(Vector3(.0,1.13,.20)),"tank")
 await plate(camera,drive.to_global(Vector3(.89,1.51,1.97)),drive.to_global(Vector3(-.07,1.17,.4)),"rotor")
 await plate(camera,fuel.to_global(Vector3(-.46,1.26,1.84)),fuel.to_global(Vector3(.02,1.04,.18)),"fuel")
 await plate(camera,Vector3(-.63,-1.25,2.92),Vector3(.22,-1.35,5.88),"engines")

# Fixed deck-relative views, independent of ship orientation and save data.
func fittings(camera:Camera3D) -> void:
 var pilot:Node3D=ship.art.helm_root
 var drive:Node3D=ship.studio.machines.panels["port-drive"]
 var bus:Node3D=ship.studio.machines.panels["switchboard"]
 var fuel:Node3D=ship.studio.machines.panels["fuel-loop"]
 camera.fov=56.
 await plate(camera,drive.to_global(Vector3(.89,1.51,1.97)),drive.to_global(Vector3(-.07,1.17,.4)),"rotor")
 await plate(camera,drive.to_global(Vector3(-.86,1.45,1.18)),drive.to_global(Vector3(-.49,1.26,.48)),"feed")
 await plate(camera,bus.to_global(Vector3(.30,1.23,1.56)),bus.to_global(Vector3(0,1.03,.32)),"board")
 await plate(camera,bus.to_global(Vector3(-.35,.77,.97)),bus.to_global(Vector3(0,.9,.39)),"rockers")
 await plate(camera,fuel.to_global(Vector3(-.46,1.26,1.84)),fuel.to_global(Vector3(.02,1.04,.18)),"fuel")
 await plate(camera,Vector3(-.63,-1.25,2.92),Vector3(.22,-1.35,5.88),"engines")
 await plate(camera,pilot.to_global(Vector3(.68,1.13,-.55)),pilot.to_global(Vector3(0,.76,.50)),"chair")
 await plate(camera,pilot.to_global(Vector3(.88,1.14,1.63)),pilot.to_global(Vector3(0,.69,.46)),"boarding")
 await plate(camera,pilot.to_global(Vector3(.98,.60,.77)),pilot.to_global(Vector3(.22,.52,.46)),"hinge")
