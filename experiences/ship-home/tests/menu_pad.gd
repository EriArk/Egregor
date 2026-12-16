# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]
func check(ok:bool,reason:String):
 if not ok:errors.append(reason);push_error(reason)
func tap(button:int):
 for down in [true,false]:
  var e:=InputEventJoypadButton.new()
  e.button_index=button;e.pressed=down
  root.push_input(e,true)
func axis(value:float):
 var e:=InputEventJoypadMotion.new()
 e.axis=JOY_AXIS_LEFT_Y;e.axis_value=value
 root.push_input(e,true)
func _initialize():run.call_deferred()
func run():
 ProjectSettings.set_setting("application/egregore/desktop",false)
 var h=load("res://main.tscn").instantiate()
 root.add_child(h)
 var video=root.get_node("GameDisplay")
 var before=video.values["Controller layout"]
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://control-test-"+str(Time.get_ticks_usec())
 h._load_profile("pad");h._pause(false)
 var gate=h.get_child(-1)
 var menu=h.menu
 for layout in ["PlayStation","Xbox","Switch"]:
  video.values["Controller layout"]=layout
  video.changed.emit()
  tap(JOY_BUTTON_START);menu.items[0].grab_focus()
  for i in 55:axis(.55+float(i%9)*.04)
  check(menu.highlighted==1,layout+" single tilt")
  axis(.38);axis(.87)
  check(menu.highlighted==1,"Hysteresis")
  gate.repeat_at=Time.get_ticks_msec()-1000
  gate._process(.01);gate._process(.01)
  check(menu.highlighted==2,"One repeat after a slow frame")
  axis(0);axis(-.91);axis(0)
  check(menu.highlighted==1,"Immediate reversal")
  tap(JOY_BUTTON_B if layout=="Switch" else JOY_BUTTON_A)
  check(menu.page=="settings" and h.prompts.menu_key(true)==("×" if layout=="PlayStation" else "A"),layout+" accept")
  tap(JOY_BUTTON_A if layout=="Switch" else JOY_BUTTON_B)
  check(menu.page=="root" and h.paused,layout+" back")
  tap(JOY_BUTTON_START)
  h.avatar_client.supported=false
  h._open_galley(false)
  var confirm:=JOY_BUTTON_B if layout=="Switch" else JOY_BUTTON_A
  var back:=JOY_BUTTON_A if layout=="Switch" else JOY_BUTTON_B
  tap(confirm);tap(confirm)
  check(h.galley.step==h.galley.Step.CRACK and h.galley.opened,layout+" same confirm in recipe and cooking")
  tap(back);tap(back)
  check(not h.galley.visible,layout+" cancel dish")
 video.values["Controller layout"]=before
 h.queue_free();await process_frame
 print("PAD MENUS: ","PASS" if errors.is_empty() else str(errors));quit(int(not errors.is_empty()))
