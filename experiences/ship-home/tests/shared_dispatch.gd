# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Integration check against a running native universe, via the real ship computer.
func _initialize() -> void:
 run.call_deferred()

func run() -> void:
 var home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host()
 home.store.directory="user://shared-dispatch-test-"+str(Time.get_ticks_usec())
 home._load_profile("dispatcher")
 home._pause(false)
 var pc=home.computer
 pc.open_deck_station("shared-dispatch")
 if pc.items[pc.index].id!="shared-dispatch":
  push_error("Shared dispatch is missing. Set OCTOFOX_EGREGORE_PORT.")
  quit(1)
  return
 var end:=Time.get_ticks_msec()+10000
 while pc.shared_dispatch.tick<0 and Time.get_ticks_msec()<end:
  pc.update_dispatch()
  await process_frame
 pc.update_dispatch()
 if pc.shared_dispatch.tick<0 or not pc.description.text.begins_with("Dispatch cycle "):
  push_error("No live dispatch in the ship computer: "+pc.description.text)
  quit(1)
  return
 print("PASS: ship computer received live contracts. ",pc.description.text)
 home.queue_free()
 await process_frame
 await process_frame
 quit()
