# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Use a resolved local avatar and its neutral preview. No account or game saves.
func _initialize():
 run.call_deferred()

func wait_preview(panel):
 var frames:=0
 var deadline:=Time.get_ticks_msec()+15000
 while panel.decoding!="" and Time.get_ticks_msec()<deadline:
  await process_frame
  OS.delay_msec(1)
  frames+=1
 return frames

func run():
 var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR")))
 var alt:=data.duplicate(true)
 alt.glb=data.preview
 var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256)
 hash.update(preload("res://addons/avatar/avatar_presenter.gd")._resource_bytes(FileAccess.get_file_as_bytes(alt.glb)))
 alt.sha256=hash.finish().hex_encode()
 var panel=load("res://title/pilot.gd").new();root.add_child(panel)
 var rows:=[]
 for i in 15:rows.append({"title":"Style","detail":"swept","choices":["swept","braid"],"colour":""})
 var info:={"rows":rows,"settingsKey":"first","preview":data,"rendering":false,"busy":false}
 var start:=Time.get_ticks_usec()
 panel.present(info)
 var submit:=Time.get_ticks_usec()-start
 var ok:bool=panel.save.disabled and panel.character==null
 var frames:int=await wait_preview(panel)
 var cold:=Time.get_ticks_usec()-start
 var a=panel.character
 if not a:push_error("First model unavailable");quit(1);return
 info.preview=alt
 panel.present(info)
 ok=ok and a.visible and panel.save.disabled
 await wait_preview(panel)
 var b=panel.character
 ok=ok and a!=b and not a.visible and b.visible and not a.can_process()
 info.preview=data
 start=Time.get_ticks_usec()
 panel.present(info)
 ok=ok and panel.character==a and a.visible and not b.visible and not panel.save.disabled
 print("Preview us · submit ",submit," · initial ",cold," · frames ",frames," · return ",Time.get_ticks_usec()-start)
 panel.clear();await process_frame;await process_frame
 ok=ok and not is_instance_valid(a) and not is_instance_valid(b)
 # A result still being decoded cannot cross account or selection boundaries.
 panel.present(info);info.settingsKey="second";info.preview=alt
 panel.present(info);await wait_preview(panel)
 ok=ok and panel.model_hash==alt.sha256 and not panel.previous and not panel.save.disabled
 info.preview=data;panel.present(info);panel.clear()
 while panel.loader.worker.is_started():await process_frame
 ok=ok and not panel.character and not panel.previous
 print("PREVIEW CACHE: ","PASS" if ok else "FAIL")
 panel.queue_free();await process_frame;quit(int(not ok))
