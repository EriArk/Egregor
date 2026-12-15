# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run in a disposable profile with SHIP_TEST_DESCRIPTOR pointing to an SDK pilot.
const Sets=preload("res://addons/avatar/items/pressure_outfit.gd")
var failed:=false
func check(ok:bool,what:String):
 if not ok:failed=true;push_error(what)

func _initialize():run.call_deferred()

func run():
 var desc=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR")))
 var owner:="outfit-test-"+str(Time.get_ticks_usec())
 var key:=owner.sha256_text()
 desc.profile=owner
 var h=load("res://main.tscn").instantiate();root.add_child(h)
 var c=h.avatar_client
 c.unavailable.disconnect(h._identity_lost);c.disconnect_host();c.set_process(false)
 h.store.directory="user://"+owner
 h._load_profile(owner);c.profile_id=owner
 h._appearance(desc);h._pause(false)
 var f=h.fitting;var parts=h.parts
 var original:Dictionary=desc.duplicate(true)
 var recipe:Dictionary=desc.get("recipe",{"appearance":{"top":"everyday-tee","bottom":"denim-breeches"}})
 var row={"id":"current","worn":true,"name":"Everyday","recipe":recipe}
 var options:=[]
 for id in ["racing-suit","rose-racing-suit","sundress","reef-suit","reef-set","aloha-shorts","sunset-shorts"]:
  options.append({"id":id,"name":id.capitalize(),"recipe":{"appearance":{"top":id}}})
 c.active=true;c.saved_looks=[row];c.looks_supported=true
 f.enter();c.looks_loading=false
 h.cards.show_current()
 check(parts.visible and parts.field==parts.SETS,"Sets on entering the wardrobe")
 parts.receive(parts.ticket,options,"")
 check(parts.options.size()==9 and f.equipped_set=="" and parts.apply.text=="Preview","New pilot keeps their home outfit")
 var rig:Skeleton3D=h.walker.skeleton
 parts.choose_tile(0)
 check(rig.has_node(Sets.NODE) and Sets.worn(key)=="","A preview does not change the saved outfit")
 parts.choose_tile(1);parts.save()
 check(f.equipped_set=="eva-tide" and Sets.worn(key)=="eva-tide" and parts.apply.text=="Take off","Save the entire set")
 check(Sets.worn((owner+"-other").sha256_text())=="","A second pilot has their own kit")
 var snap:=OS.get_environment("SHIP_SETS_CAPTURE")
 if snap!="" and DisplayServer.get_name()!="headless":
  for i in 3:await process_frame
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(snap)
 parts.choose_tile(0);parts.close();f.finish()
 check(rig.get_node(Sets.NODE).get_meta("kit")=="eva-tide","Backing out restores the worn set")
 h.walker.motion.pose_at_rest("Sitting_Idle")
 await process_frame
 var flight=h.flight
 flight.reset(0);flight.mode=flight.Mode.FLYING;flight.location+=Vector3.UP*165.;flight.sync_view()
 check(h.approach_station("dock_lift"),"Reach the airlock")
 for i in 3:await physics_frame
 h.eva.open()
 check(h.eva.phase==h.eva.Phase.LOCKER and h.eva.style==1,"Airlock preselects the worn set")
 h.eva.change_suit(0);h.eva.finish()
 check(f.equipped_set=="eva-tide","Quick-change preview keeps the wardrobe")
 f.enter();c.looks_loading=false;parts.open(row);parts.receive(parts.ticket,options,"")
 parts.save();parts.close();f.finish()
 check(Sets.worn(key)=="" and not rig.has_node(Sets.NODE) and desc==original,"Take off without losing underlying clothing")
 DirAccess.remove_absolute(ProjectSettings.globalize_path("user://flight-kit-"+key+".cfg"))
 if not failed:print("FLIGHT SETS PASS")
 h.queue_free();await process_frame;quit(int(failed))
