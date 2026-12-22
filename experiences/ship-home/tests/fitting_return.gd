# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Use a disposable data home and three different local SDK models.
## SHIP_TEST_DESCRIPTOR=pilot.json godot --headless --path ... --script .../fitting_return.gd -- first.json second.json
var failed:=false

func _initialize() -> void:run.call_deferred()

func check(ok:bool,what:String) -> void:
 if not ok:failed=true;push_error(what)

func run() -> void:
 var paths:=OS.get_cmdline_user_args()
 paths.insert(0,OS.get_environment("SHIP_TEST_DESCRIPTOR"))
 if paths.size()!=3 or OS.has_environment("TRAINEROS_SDK_ENDPOINT"):
  push_error("Use three local avatar descriptors without a live SDK endpoint.");quit(1);return
 var models:Array[Dictionary]=[]
 var hashes:={}
 for path in paths:
  var data=JSON.parse_string(FileAccess.get_file_as_string(path))
  if not data is Dictionary or not data.has("sha256") or hashes.has(data.sha256):
   push_error("Expected distinct SDK avatars.");quit(1);return
  hashes[data.sha256]=true
  data.erase("profile");models.append(data)
 var live:=models[0]
 var owner:="booth-"+str(Time.get_ticks_usec())
 live.profile=owner
 var h=load("res://main.tscn").instantiate();root.add_child(h)
 var c=h.avatar_client
 c.unavailable.disconnect(h._identity_lost);c.disconnect_host();c.set_process(false)
 h.store.directory="user://"+owner
 h._load_profile(owner);c.profile_id=owner
 h._appearance(live);h._pause(false)
 var w=h.walker
 var f=h.fitting
 var original=w.visual
 var selected:=func():return f.active and not f.returning
 f.enter();f.editing_parts=true
 for i in [1,2]:
  check(await f.install_preview(models[i],selected),"Ready preview")
  check(w.visual_key==models[i].sha256 and w.avatar_owner==owner,"Selected appearance on the same pilot")
  check(is_instance_valid(original) and w.previous_avatar==original,"Original remains in the spare slot")
 var visible=w.visual
 var invalid:=live.duplicate(true)
 invalid.sha256="0".repeat(64);invalid.glb=OS.get_user_data_dir()+"/missing.tav"
 check(not await f.install_preview(invalid,selected) and w.visual==visible,"Missing resource keeps the last preview")
 var foreign:=models[2].duplicate(true);foreign.profile=owner+"-other"
 check(not await f.install_preview(foreign,selected) and w.visual==visible,"Reject foreign owner even on a cache hit")
 # The host may already have evicted the file. Back must not read it.
 f.live_descriptor=live.duplicate(true);f.live_descriptor.glb=invalid.glb
 var start:=Time.get_ticks_usec()
 f.finish()
 print("Fitting finish us: ",Time.get_ticks_usec()-start)
 check(is_instance_valid(original) and w.visual==original and w.motion.ready_to_animate,"Restore original instance and locomotion")
 check(not is_instance_valid(w.previous_avatar) and w.previous_key.is_empty(),"Release the preview on return")
 f.live_descriptor=live
 f.enter();f.editing_parts=true
 check(await f.install_preview(models[1],selected),"Reopen")
 var worn:=models[1].duplicate(true);worn.profile=owner
 h._appearance(worn)
 check(not is_instance_valid(original),"Release the previous outfit on SDK confirmation")
 var confirmed=w.visual
 check(await f.install_preview(models[2],selected),"Try another look after equipping")
 f.finish()
 check(w.visual==confirmed and w.visual_key==worn.sha256,"Return to the newly confirmed look")
 f.enter();f.editing_parts=true
 h._identity_lost.call_deferred("test")
 check(not await f.install_preview(models[2],selected),"Discard a late preview on disconnect")
 check(not f.active and w.avatar_owner.is_empty() and not w.previous_avatar,"Release the authenticated model")
 if not failed:print("FITTING RETURN PASS")
 h.queue_free();await process_frame;quit(int(failed))
