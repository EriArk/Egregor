# SPDX-License-Identifier: GPL-3.0-or-later
## Immediate Play through the real transit scene. Supply a local test avatar
## and an isolated XDG data home. Pass -- denied to withhold admission,
## or -- slow to simulate a long first draw before the SDK response.
extends SceneTree
var denied:="denied" in OS.get_cmdline_user_args()
var slow:="slow" in OS.get_cmdline_user_args()
var server:=TCPServer.new()
var clients:=[]
var buffers:={}
var model:Dictionary

func _initialize():
 OS.set_environment("OCTOFOX_SHIP_LAUNCH","boarding-test")
 run.call_deferred()

func write(path:String,data:Dictionary):
 var file:=FileAccess.open(path,FileAccess.WRITE)
 file.store_string(JSON.stringify(data))
 file.close()

func answer():
 while server.is_connection_available():
  var c=server.take_connection()
  clients.append(c);buffers[c]=""
 for c in clients:
  c.poll()
  if c.get_status()!=StreamPeerTCP.STATUS_CONNECTED:continue
  var n=c.get_available_bytes()
  if n:buffers[c]+=c.get_utf8_string(n)
  while "\n" in buffers[c]:
   var pair=buffers[c].split("\n",true,1)
   buffers[c]=pair[1]
   var req=JSON.parse_string(pair[0])
   var info:Dictionary={}
   if req.method=="hello":
    var account:={"state":"signed_in","player_id":"test"} if not denied else {}
    info={"capabilities":{"avatar.local":1,"ship.workshop":1},"context":{"profile":model.profile,"account":account}}
   if req.method=="avatar.subscribe":info={"avatar":model}
   c.put_data((JSON.stringify({"id":req.id,"result":info})+"\n").to_utf8_buffer())

func run():
 var sandbox:=OS.get_environment("EGREGORE_TEST_DIR")
 if not sandbox.is_absolute_path() or not OS.get_user_data_dir().begins_with(sandbox.trim_suffix("/")+"/"):
  push_error("Use an isolated data home under EGREGORE_TEST_DIR");quit(1);return
 if server.listen(0,"127.0.0.1")!=OK:quit(1);return
 var prefix:="user://boarding-%d-"%OS.get_process_id()
 var path:=ProjectSettings.globalize_path(prefix+"endpoint.json")
 write(path,{"protocol":1,"host":"127.0.0.1","port":server.get_local_port(),"token":"test"})
 OS.set_environment("TRAINEROS_SDK_ENDPOINT",path)
 model=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR")))
 model.profile="board-test-%d"%OS.get_process_id()
 var data:Dictionary=model.duplicate(true);data.erase("profile")
 var start:=Time.get_ticks_msec()
 var title=load("res://title/main.tscn").instantiate()
 title.status_file=prefix+"title.json"
 write(title.status_file,{"state":"signed_out","name":"Pilot","ready":false,"busy":false,"detail":""})
 root.add_child(title);current_scene=title
 if DisplayServer.get_name()=="headless":title._first_frame()
 else:await RenderingServer.frame_post_draw
 await process_frame
 var play:=Time.get_ticks_msec()
 write(title.status_file,{"state":"connected","name":"Pilot","play":true,"settingsKey":model.profile.sha256_text(),"boardingModel":data})
 title._read()
 await scene_changed
 var transit=current_scene
 while not transit.game:
  if transit.phase=="error":quit(1);return
  await process_frame;OS.delay_msec(1)
 var h=transit.game
 var attach:=Time.get_ticks_msec()
 while not h.cabin_ready:
  await process_frame
 var ready:=Time.get_ticks_msec()
 if not h.transit_locked:
  push_error("Input available before account confirmation");quit(1);return
 var job=root.get_node_or_null("GameDisplay/BoardingModel")
 var expected=job.prepared if job else null
 var held:=0
 while h.transit_locked and transit.phase!="boarding-error" and Time.get_ticks_msec()-ready<120000:
  if slow and transit.cabin_attached:
   # The old timeout expired before the avatar request had even been sent.
   transit.attached_at=Time.get_ticks_msec()-15000
   transit.since=Time.get_ticks_msec()-2000
  if slow and h.transit_boarding_ready() and held<5:
   held+=1
   # Simulate a render stall after admission, with avatar.subscribe
   # queued. The placeholder must stay behind the arrival artwork.
   if held>=2 and h.avatar_client.awaiting_avatar():
    transit.avatar_wait_started=maxi(0,Time.get_ticks_msec()-11000)
   if transit.revealing:
    push_error("Revealed before the subscription replied");quit(1);return
  else:answer()
  await process_frame;OS.delay_msec(1)
 var ok:bool=h.transit_avatar_ready() and h.transit_boarding_ready() and not h.transit_locked
 var matched:bool=is_instance_valid(expected) and expected==h.walker.visual
 if denied:
  ok=h.transit_locked and not h.transit_boarding_ready() and not matched and transit.phase=="boarding-error"
 else:
  ok=ok and matched and h.walker.avatar_owner==model.profile and h.walker.motion.ready_to_animate
  if slow:ok=ok and held==5
 if not ok:
  print("Locked ",h.transit_locked," · admitted ",h.transit_boarding_ready()," · avatar ",h.transit_avatar_ready(),
   " · matched ",matched," · owner ",h.walker.avatar_owner==model.profile," · held ",held)
 var finish:=Time.get_ticks_msec()
 print("Boarding ms · title ",play-start," · scene ",attach-play," · cabin ",ready-attach,
  " · SDK + reveal ",finish-ready," · total ",finish-start)
 print("SDK REFUSAL" if denied else "WARM BOARDING",": ","PASS" if ok else "FAIL")
 DirAccess.remove_absolute(path)
 DirAccess.remove_absolute(ProjectSettings.globalize_path(prefix+"title.json"))
 # Let the same exit path as a live pilot retire the SDK preview, the
 # active render resources and the outstanding work before Godot quits.
 h._finish_exit(int(not ok))
