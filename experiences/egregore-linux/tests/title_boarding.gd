# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Packaged project, isolated user data and no native host. A title event alone
## must never grant access to the cabin. Use -- window, quit or restart to
## exercise early exits in a separate process (expected exit codes 0, 0, 72).
const L=preload("res://scripts/game_language.gd")
const Transit=preload("res://assets/transit/transit.gd")

func _initialize() -> void:
 OS.set_environment("OCTOFOX_SHIP_LAUNCH","boarding-test")
 run.call_deferred()

func run() -> void:
 var title=load("res://title/main.tscn").instantiate()
 title.status_file="user://test-boarding.json"
 status(title,{"state":"signed_out","name":"Pilot","ready":false,"busy":false,"detail":""})
 root.add_child(title);current_scene=title
 if DisplayServer.get_name()=="headless":title._first_frame()
 else:await RenderingServer.frame_post_draw
 await process_frame
 if not Transit.loader.is_started() or auto_accept_quit:
  push_error("No prefetch or close guard");Transit.request_exit(1);return
 var args:=OS.get_cmdline_user_args()
 if args.size():
  match args[0]:
   "window":root.close_requested.emit()
   "quit":Transit.request_exit()
   "restart":Transit.request_exit(72)
   _:Transit.request_exit(1)
  return
 status(title,{"state":"connected","name":"Pilot","play":true})
 title._read()
 await scene_changed
 var transit=current_scene
 var chart:=false
 var prefix:=L.t("Charting islands and stations  %d / %d","transit").get_slice("%d",0)
 while not transit.game or not transit.game.cabin_ready:
  await process_frame
  if transit.phase=="error":quit(1);return
  if transit.game and transit.game.flight.district_loader.is_started():
   var worker:Thread=transit.game.flight.district_loader
   if worker.is_alive() and (auto_accept_quit or not Transit.imports.has(worker)):
    push_error("District import missing from close guard");Transit.request_exit(1);return
  if transit.hint.text.begins_with(prefix):chart=true
 if not chart or transit.game.transit_boarding_ready() or Transit.loader.is_started() or transit.game.flight.district_loader.is_started():
  push_error("Unexpected boarding state");quit(1);return
 print("PASS: early Play, chart progress, one scene load and SDK gate")
 transit.game.queue_free()
 await process_frame;await process_frame
 quit()

func status(title:Node,data:Dictionary) -> void:
 var file:=FileAccess.open(title.status_file,FileAccess.WRITE)
 file.store_string(JSON.stringify(data))
 file.close()
