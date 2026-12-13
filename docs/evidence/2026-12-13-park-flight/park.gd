# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
func _initialize():run.call_deferred()
func run():
 var scene=load("res://main.tscn").instantiate()
 root.add_child(scene)
 scene.smoke_mode=true
 scene.square.life.stop_sound()
 var w=scene.visitor
 await process_frame
 if scene.modal:scene.hide_menu()
 w.set_physics_process(false)
 w.anchor.hide()
 var cam=Camera3D.new()
 root.add_child(cam)
 cam.make_current()
 cam.fov=65
 cam.far=420
 Engine.max_fps=0
 for pose in ["court","fountain","festival","harbor","town"]:
  var view={"court":[Vector3(.6,2.5,14),Vector3(0,1.7,-5)],"fountain":[Vector3(3.1,1.7,4),Vector3(0,1.3,0)],"festival":[Vector3(2.6,2.4,27), Vector3(6,1.5,21)],"harbor":[Vector3(0,2.3,47),Vector3(0,1.2,60)],"town":[Vector3(40,2,-14),Vector3(47,1.8,-20)]}[pose]
  cam.position=view[0]
  cam.look_at(view[1])
  w.position=cam.position-Vector3.UP*2
  scene.population.update_activity()
  for i in 40:await RenderingServer.frame_post_draw
  var times=[]
  var calls=[]
  var verts=[]
  var start=Time.get_ticks_usec()
  for i in 120:
   await RenderingServer.frame_post_draw
   var now=Time.get_ticks_usec()
   times.append((now-start)/1000.0)
   start=now
   calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
   verts.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
  times.sort()
  calls.sort()
  verts.sort()
  print("POSE ", JSON.stringify({"pose":pose,"ms":[times[60],times[114]],"draws":calls[60],"primitives":verts[60]}))
  root.get_texture().get_image().save_png(OS.get_environment("SHIP_CAPTURE_DIR")+"/"+pose+".png")
 await scene.leave_bazaar(0)
