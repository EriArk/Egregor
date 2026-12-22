# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const L=preload("res://scripts/game_language.gd")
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
 if not check(scene.menu.get_child(0).text==L.t("Sign in with Fluxer","title"),"sign in"):return
 scene.access=scene.Link.new()
 scene.add_child(scene.access)
 scene._menu("pair")
 scene.access.state="pairing"
 scene._login_status()
 if not check(not scene.copy_button.visible and not scene.pair_code.visible,"pending handoff"):return
 scene.access.code="DEMO47-TEST47"
 scene._login_status()
 await process_frame
 await process_frame
 if not check(scene.pair_code.visible and scene.pair_code.text==scene.access.code and scene.copy_button.visible and not scene.heading.text.contains(scene.access.code),"dedicated sign-in code"):return
 if not check(scene.pair_code.get_rect().end.y<=scene.detail.position.y and scene.detail.get_rect().end.y<=scene.menu.position.y and scene.menu.get_rect().end.y<scene.footer.position.y,"code, instructions, actions and hints fit"):return
 scene.copy_button.grab_focus()
 if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) and OS.has_environment("EGREGORE_TEST_CLIPBOARD"):
  # Only in a disposable desktop session.
  DisplayServer.clipboard_set("test")
  await key(KEY_ENTER)
  if not check(DisplayServer.clipboard_get()==scene.access.code and scene.copy_button.text==L.t("Code copied","title"),"copy with button"):return
  DisplayServer.clipboard_set("test")
  var shortcut:=InputEventKey.new()
  shortcut.keycode=KEY_C;shortcut.ctrl_pressed=true;shortcut.pressed=true
  Input.parse_input_event(shortcut)
  await process_frame
  shortcut=shortcut.duplicate();shortcut.pressed=false;Input.parse_input_event(shortcut)
  await process_frame
  if not check(DisplayServer.clipboard_get()==scene.access.code,"copy via Ctrl+C"):return
 scene.access.state="verifying"
 scene._login_status()
 if not check(scene.pair_code.text.is_empty() and not scene.copy_button.visible,"retire code on approval"):return
 scene._stop_login()
 if not check(scene.mode=="welcome" and scene.detail.position.y==273,"restore welcome screen"):return
 var editor=scene.editor
 var choices:=[]
 for i in 15:choices.append({"title":"Style","detail":"swept","choices":["swept","braid","ponytail"],"colour":""})
 var preview:={"rows":choices,"preview":{},"rendering":true,"busy":false,"previewRequest":0}
 editor.show()
 editor.present(preview)
 editor._step(0,1);editor._step(0,1)
 preview.previewRequest=editor.request-1
 editor.present(preview)
 if not check(editor.pending!=0 and editor.rows[0].detail=="ponytail" and editor.save.disabled,"ignore stale model while cycling"):return
 editor.wait_started=Time.get_ticks_msec()-editor.PREVIEW_TIMEOUT-1
 editor._process(0)
 if not check(editor.retrying and not editor.save.disabled,"stalled model offers retry"):return
 editor._send("save")
 if not check(editor.save.disabled and not editor.retrying,"retry requests a fresh preview"):return
 preview.previewRequest=editor.request
 preview.rendering=false
 preview.previewError=true
 editor.present(preview)
 if not check(editor.retrying and editor.save.text==L.t("Retry preview","pilot"),"failed model never saves stale preview"):return
 editor.clear();editor.hide();scene.menu.get_child(0).grab_focus()
 await key(KEY_F2)
 if not check(scene.news.overlay.visible and scene.news.close.has_focus(),"read installed release card"):return
 await key(KEY_DOWN)
 if not check(scene.news.close.has_focus(),"release card keeps focus"):return
 await key(KEY_ESCAPE)
 if not check(not scene.news.overlay.visible and scene.menu.get_child(0).has_focus(),"return to sign in"):return
 await key(KEY_F1)
 if not check(scene.settings.guide.visible and scene.settings.editing,"open reference"):return
 await key(KEY_ESCAPE)
 if not check(not scene.settings.visible and scene.settings_button.has_focus(),"return to title"):return
 state.state="disabled";state.detail="Secure storage unavailable"
 present()
 if not check(scene.mode=="error" and scene.menu.get_child(0).text==L.t("Restart game","title"),"storage failure is actionable"):return
 state.detail="";state.state="reconnecting"
 present()
 if not check(scene.menu.get_child(0).text==L.t("Retry connection","title"),"reconnect"):return
 state.state="error"
 present()
 if not check(scene.mode=="login_error" and scene.detail.text!="","visible error"):return
 state.state="opening"
 present()
 if not check(scene.menu.get_child_count()==2,"browser still opening"):return
 state.state="waiting"
 present()
 if not check(scene.menu.get_child(0).text==L.t("Cancel sign-in","title"),"cancel"):return
 if not check(scene.menu.get_child(1).text==L.t("Open browser again","title"),"reopen browser"):return
 state.state="connected"
 present()
 scene._process(26.)
 if not check(scene.mode=="error" and scene.menu.get_child(0).text==L.t("Restart game","title"),"stalled sync"):return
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
 if not check(scene.menu.get_child(0).text==L.t("Create character","title"),"creation required"):return
 state.retryAvatar=true;state.savingAvatar=true;state.busy=true
 present()
 if not check(scene.mode=="retry_avatar" and scene.menu.get_child(0).text==L.t("Retry save","title"),"keep pending character"):return
 state.retryAvatar=false;state.savingAvatar=false;state.busy=false
 state.needsAvatar=false
 state.canPlay=true
 present()
 if not check(scene.menu.get_child(0).text==L.t("Board ship","title") and scene.menu.get_child(1).text==L.t("Appearance","title"),"returning pilot"):return
 await process_frame
 var focus=root.gui_get_focus_owner()
 scene.daily.path="user://notice.json"
 var offer:=FileAccess.open(scene.daily.path,FileAccess.WRITE)
 offer.store_string('{"build":123,"title":"New Daily"}');offer.close()
 scene.daily.wait=0.;scene._process(.3)
 await process_frame
 if not check(scene.menu.get_node("DailyUpdate").text.ends_with("123") and root.gui_get_focus_owner()==focus,"Daily offer keeps focus"):return
 scene._ask_signout()
 state.detail="Profile synchronized";present()
 if not check(scene.mode=="signout","background refresh keeps confirmation"):return
 await key(KEY_ESCAPE)
 await process_frame
 if not check(scene.menu.get_child(2).text==L.t("Training","title") and scene.menu.get_rect().end.y<scene.footer.position.y,"training fits before hints"):return
 await key(KEY_ESCAPE)
 if not check(scene.mode=="confirm","exit confirmation"):return
 await key(KEY_ESCAPE)
 if not check(scene.mode=="profile","return to profile"):return
 await key(KEY_ESCAPE)
 await key(KEY_DOWN)
 if not check(scene.menu.get_child(1).has_focus(),"select quit"):return
 scene.menu.get_child(1).pressed.connect(func():print("PASS: controls, retry, browser, interrupted sync, pilot gates, returning profile, keyboard confirmation"))
 await key(KEY_ENTER)
 await process_frame
 check(false,"quit failed")


func _finalize() -> void:
 # Keep the mock host alive until Enter reaches Quit. The title polls while
 # the confirmation is open and a missing status file replaces that dialog.
 if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
