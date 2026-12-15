# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## The harness expects exit 73 only after a successful save.
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var h=load("res://main.tscn").instantiate()
 root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://daily-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false)
 OS.set_environment("EGREGORE_TITLE","user://title.json")
 h._pause(true)
 var m=h.menu
 m.daily.path="user://daily-test.json"
 var file:=FileAccess.open(m.daily.path,FileAccess.WRITE)
 file.store_string('{"build":125,"title":"Next build"}');file.close()
 m.daily.wait=0.;m._process(.3)
 if not m.items[-1].text.begins_with("Save and update") or not m.items[0].has_focus():
  push_error("Update must be optional and must preserve focus");quit(1);return
 h.store.writable=false;m.items[-1].pressed.emit()
 if h.closing or not h.save_problem.visible:
  push_error("Failed save must stay in the game");quit(1);return
 h.store.writable=true;h.save_problem.hide();h.discard_exit.hide();m.build("root")
 m.items[-1].grab_focus()
 var event:=InputEventJoypadButton.new()
 event.button_index=JOY_BUTTON_B;event.pressed=true;root.push_input(event,true)
 if not h.closing:
  push_error("Update did not start after successful save");quit(1);return
 print("PASS: save gate and Daily handoff")
