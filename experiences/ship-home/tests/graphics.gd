# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Isolated Ship Home session. The desktop title suite covers the same controls.
const Video=preload("res://scripts/game_display.gd")
var out:=OS.get_environment("SHIP_CAPTURE_DIR")
var failures:=0

func check(ok:bool,reason:String) -> void:
 if not ok:failures+=1;push_error(reason)

func tap(button:int) -> void:
 for pressed in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=button;event.pressed=pressed
  root.push_input(event,true)

func capture(id:String) -> void:
 if out=="" or DisplayServer.get_name()=="headless":return
 for i in 4:await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(out+"/"+id+".png")

func _initialize() -> void:run.call_deferred()

func run() -> void:
 var video=root.get_node("GameDisplay")
 if FileAccess.file_exists(video.FILE) or video.standalone or OS.get_environment("SHIP_TEST_DESCRIPTOR")=="":
  push_error("Use an empty Ship Home test profile and test descriptor");quit(1);return
 check(Video.hardware("Retroid Pocket Flip2",true)=="Low" and Video.hardware("AYN Odin 2",true)=="Medium","Reference devices")
 check(Video.hardware("AYN Odin 3",true)=="High" and Video.hardware("",false)=="","Future and unidentified hardware")
 var ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 var appearance=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR")))
 appearance["profile"]="video-sample";ship._appearance(appearance);ship._pause(false)
 for i in 16:await process_frame
 print("INFO ",video.recommended," ",video.preset()," ",video.profiles.keys())
 check(video.preset()==video.recommended and video.profiles.size()==(3 if video.handheld else 4),"Device recommendation")
 check((ship.art.sun.light_cull_mask & ship.Exterior.CABIN_LAYER)==0,"No through-hull sunlight")
 check(ship.art.cabin_contacts.texture.get_width()>0 and ship.art.service_contacts.texture.get_width()>0,"Contact maps")
 check(not ship.service_meshes.visible and not ship.studio.service_lights.is_empty(),"Upper deck occlusion")
 for lamp in ship.studio.service_lights:check(not lamp.visible,"No lower light spill")
 ship._service_visible(true)
 for lamp in ship.studio.service_lights:check(lamp.visible,"Service light restored with deck")
 ship._service_visible(false)
 if video.handheld:
  var recommended=video.values.duplicate()
  video.values["Render scale"]=0;video.values["Adaptive resolution"]="30 fps";video.apply()
  check(video.percent==75,"Auto warm start")
  for i in 6:video._sample(52)
  check(video.percent==100,"Auto spends bridge headroom")
  for i in 9:video._sample(20)
  check(video.percent==60,"Auto protects frame rate")
  video.values=recommended;video.apply()
 check(not ship.desktop_input,"Integrated game retains native bindings")
 tap(JOY_BUTTON_START);tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_B)
 var menu=ship.menu
 for i in menu.items.size()-2:tap(JOY_BUTTON_DPAD_DOWN)
 check(menu.items[menu.highlighted].text=="Graphics","Graphics reachable")
 tap(JOY_BUTTON_B);await process_frame
 var panel=menu.desktop_settings
 if not is_instance_valid(panel):push_error("Missing graphics menu");quit(1);return
 check(paused and panel.visible and not panel.tabs[4].visible,"Simple view")
 await capture("quick")
 for i in panel.fields[0].size()-1:tap(JOY_BUTTON_DPAD_DOWN)
 tap(JOY_BUTTON_B)
 check(video.values.Advanced and panel.tabs[5].visible,"Expand advanced via controller")
 await capture("advanced")
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 check(panel.tab==4 and panel.lines[0].has_focus(),"Image page")
 await capture("image")
 tap(JOY_BUTTON_DPAD_RIGHT if video.values["Render scale"]==0 else JOY_BUTTON_DPAD_LEFT)
 check(video.preset()=="Custom" and is_equal_approx(root.scaling_3d_scale,video.percent*.01),"Live 3D scale")
 var edited=video.percent
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 check(panel.tab==5 and ("Ambient occlusion" in panel.fields[5])==video.forward_plus,"Renderer capabilities")
 await capture("world")
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 panel.lines[panel.fields[0].size()-1].pressed.emit()
 var saved:=ConfigFile.new()
 check(saved.load(video.FILE)==OK and not saved.get_value("video","Advanced") and saved.get_value("video","Render scale")==edited,"Fold without resetting custom quality")
 check(not panel.tabs[5].visible and video.preset()=="Custom","Hide manual pages")
 panel.reset.pressed.emit()
 check(video.preset()==video.recommended and not video.values.Advanced,"Recommended")
 tap(JOY_BUTTON_A)
 check(menu.page=="settings" and menu.items[menu.highlighted].text=="Graphics","Back to same row")
 tap(JOY_BUTTON_A);tap(JOY_BUTTON_A)
 check(not paused,"Resume")
 ship.queue_free();await process_frame
 if failures==0:print("GRAPHICS: PASS")
 quit(int(failures>0))
