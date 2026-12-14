# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run with XDG_DATA_HOME pointing to a fresh test directory.
const Preferences=preload("res://scripts/ship_preferences.gd")
var failures:Array[String]=[]

func check(ok:bool,label:String) -> void:
 if not ok:
  push_error(label)
  failures.append(label)

func tap(button:JoyButton) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=button;event.pressed=down
  root.push_input(event,true)

func _initialize() -> void:
 run.call_deferred()

func run() -> void:
 if OS.get_environment("EGREGORE_TEST_DIR")!=OS.get_environment("XDG_DATA_HOME") or OS.get_environment("EGREGORE_TEST_DIR").is_empty():
  push_error("Select an isolated test directory")
  quit(1);return
 var title=load("res://title/main.tscn").instantiate()
 title.status_file="user://status.json"
 var file:=FileAccess.open(title.status_file,FileAccess.WRITE)
 file.store_string(JSON.stringify({"state":"signed_out","detail":"","ready":false}));file.close()
 root.add_child(title);current_scene=title
 await process_frame
 var s=title.settings
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_B)
 await process_frame
 check(s.visible and s.tab==0 and s.lines[0].has_focus(),"Open settings before sign-in")
 check(title.flight.stretch_shrink==1 and title.flight.space.msaa_3d==Viewport.MSAA_4X,"Sharp 3D default")
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_DPAD_LEFT)
 check(is_equal_approx(title.flight.space.scaling_3d_scale,.85),"Live 3D preview")
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_DPAD_LEFT)
 check(root.msaa_3d==Viewport.MSAA_2X and title.flight.space.msaa_3d==Viewport.MSAA_2X,"Shared viewport AA")
 s._step(4,1)
 check(Engine.max_fps==90,"Frame cap")
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 check(s.tab==1,"Audio tab")
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_DPAD_LEFT)
 check(s.prefs.values.Music==60 and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))),.6),"Music preview")
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 s._step(0,1)
 for i in 8:s._step(3,-1)
 check(s.sticks.left==60 and s.sticks.right==100,"Independent travel")
 var id:="options-test"
 s.bind_profile(id.sha256_text())
 tap(JOY_BUTTON_RIGHT_SHOULDER);tap(JOY_BUTTON_DPAD_RIGHT)
 check(s.prefs.values["Flight mode"]=="Simulation","Select simulation")
 tap(JOY_BUTTON_A)
 check(not s.visible and title.settings_button.has_focus(),"Restore main focus")
 var saved:=Preferences.new()
 saved.read(id.sha256_text())
 check(saved.values["Look sensitivity"]==1.35 and saved.values["Frame limit"]==90,"Pilot settings persisted")
 title.queue_free()
 await process_frame
 var ship=load("res://main.tscn").instantiate()
 root.add_child(ship);current_scene=ship
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship._load_profile(id);ship._pause(false)
 await process_frame
 check(not ship.flight.guidance.simple and ship.walker.sticks.left==60 and ship.walker.look_sensitivity==1.35,"Imported on ship")
 check(ship.preferences.values.Music==60 and Engine.max_fps==90,"Ship audio and frame cap")
 tap(JOY_BUTTON_START);tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_B)
 await process_frame
 var panel=ship.menu.desktop_settings
 check(paused and is_instance_valid(panel) and panel.visible,"Open the same panel in flight")
 if is_instance_valid(panel):
  panel._page(2);tap(JOY_BUTTON_DPAD_LEFT)
  check(ship.walker.look_sensitivity==1.0,"Change onboard")
  panel._page(0);panel._reset_page()
  check(Engine.max_fps==60 and root.msaa_3d==Viewport.MSAA_4X,"Graphics reset")
  check(ship.preferences.values.Music==60,"Reset only one tab")
  tap(JOY_BUTTON_A)
  check(ship.menu.page=="root" and ship.menu.items[1].has_focus(),"Return to game settings entry")
  tap(JOY_BUTTON_START)
  check(not paused,"Resume")
 saved.read(id.sha256_text())
 check(saved.values["Look sensitivity"]==1.0,"Save onboard for next launch")
 ship.queue_free()
 await process_frame
 if failures.is_empty():print("PASS: desktop video, mixer, controller, first login, in-flight settings and persistence")
 quit(0 if failures.is_empty() else 1)
