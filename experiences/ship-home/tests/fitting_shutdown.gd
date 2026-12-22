# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Exercise with a renderer and a timeout. A synchronous join during teardown
## can deadlock if the glTF importer is still waiting for render callbacks.
## SHIP_TEST_DESCRIPTOR=pilot.json godot --path ... --script .../fitting_shutdown.gd -- another-look.json
class Cabin:
 extends Node3D
 var walker:=ShipWalker.new()

func _initialize() -> void:run.call_deferred()

func run() -> void:
 var args:=OS.get_cmdline_user_args()
 if args.size()!=1 or not OS.has_environment("SHIP_TEST_DESCRIPTOR"):
  push_error("Provide two different SDK avatar descriptors.");quit(1);return
 var live:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR")))
 var preview:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
 live.profile="shutdown-test";preview.erase("profile")
 var cabin:=Cabin.new()
 root.add_child(cabin)
 var w:=cabin.walker
 w.process_mode=Node.PROCESS_MODE_DISABLED
 cabin.add_child(w)
 if not w.install_avatar(live):push_error("Pilot unavailable");quit(1);return
 await process_frame
 w.preview_avatar(preview,live.profile,func():return true,live.sha256)
 if not w.decode.is_started():push_error("No preview in flight");quit(1);return
 var start:=Time.get_ticks_msec()
 var curtain:=preload("res://scripts/ship_shutdown.gd").new()
 root.add_child(curtain)
 curtain.begin(cabin)
 while is_instance_valid(cabin):await process_frame
 print("FITTING SHUTDOWN PASS · ms ",Time.get_ticks_msec()-start)
