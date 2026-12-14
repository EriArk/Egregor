# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run against the packaged project, outside the native host, with an isolated
## user data directory. These presentation states do not grant SDK access.
var scene
var path:="user://title-test.json"
var state:={"state":"signed_out","ready":false,"detail":"","busy":false,
 "needsName":true,"needsAvatar":true,"canPlay":false,"name":"Mika"}

func _initialize() -> void:
 run.call_deferred()

func present() -> void:
 var file:=FileAccess.open(path,FileAccess.WRITE)
 file.store_string(JSON.stringify(state))
 file.close()
 scene._read()

func key(code:Key) -> void:
 for pressed in [true,false]:
  var event:=InputEventKey.new()
  event.keycode=code
  event.pressed=pressed
  Input.parse_input_event(event)
  await process_frame

func check(condition:bool,action:String) -> bool:
 if not condition:
  push_error("Title: "+action)
  quit(1)
 return condition

func run() -> void:
 scene=load("res://title/main.tscn").instantiate()
 scene.status_file=path
 root.add_child(scene)
 current_scene=scene
 present()
 await process_frame
 if not check(scene.menu.get_child(0).text=="Sign in with Fluxer","sign in"):return
 state.state="waiting"
 present()
 if not check(scene.menu.get_child(0).text=="Cancel sign-in","cancel"):return
 state.state="connected"
 state.ready=true
 present()
 if not check(scene.mode=="name" and scene.nick.has_focus(),"nickname"):return
 scene.nick.text="Mika"
 state.busy=true
 present()
 if not check(scene.nick.text=="Mika" and scene.mode=="name","keep typed name"):return
 state.busy=false
 state.needsName=false
 present()
 if not check(scene.menu.get_child(0).text=="Create character","creation required"):return
 state.needsAvatar=false
 state.canPlay=true
 present()
 if not check(scene.menu.get_child(0).text=="Board ship" and scene.menu.get_child(1).text=="Appearance","returning pilot"):return
 await process_frame
 await key(KEY_ESCAPE)
 if not check(scene.mode=="confirm","exit confirmation"):return
 await key(KEY_ESCAPE)
 if not check(scene.mode=="profile","return to profile"):return
 await key(KEY_ESCAPE)
 await key(KEY_DOWN)
 if not check(scene.menu.get_child(1).has_focus(),"select quit"):return
 DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
 print("PASS: pilot gates, returning profile, keyboard confirmation")
 await key(KEY_ENTER)
 await process_frame
 check(false,"quit failed")
