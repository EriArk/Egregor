# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run against a resolved local avatar and its lightweight preview counterpart.
func _initialize():
 run.call_deferred()

func run():
 var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR")))
 var alt:=data.duplicate(true)
 alt.glb=data.preview
 var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256)
 hash.update(preload("res://addons/avatar/avatar_presenter.gd")._resource_bytes(FileAccess.get_file_as_bytes(alt.glb)))
 alt.sha256=hash.finish().hex_encode()
 var panel=load("res://title/pilot.gd").new();root.add_child(panel)
 var start:=Time.get_ticks_usec()
 if not panel.show_preview(data):quit(1);return
 var cold:=Time.get_ticks_usec()-start
 var a=panel.character
 if not panel.show_preview(alt):quit(1);return
 var b=panel.character
 var ok:bool=a!=b and not a.visible and b.visible and not a.can_process()
 start=Time.get_ticks_usec()
 ok=ok and panel.show_preview(data) and panel.character==a and a.visible and not b.visible
 print("Preview swap in microseconds, initial ",cold," cached ",Time.get_ticks_usec()-start)
 panel.clear();await process_frame;await process_frame
 ok=ok and not is_instance_valid(a) and not is_instance_valid(b)
 print("PREVIEW CACHE: ","PASS" if ok else "FAIL")
 panel.queue_free();await process_frame;quit(int(not ok))
