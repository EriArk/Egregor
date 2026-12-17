# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var failures:Array[String]=[]
var home
func check(ok:bool,message:String) -> void:
 if not ok:failures.append(message);push_error(message)
func press(key:=JOY_BUTTON_B) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=key;e.pressed=down;root.push_input(e,true)
func reply(row:Dictionary) -> void:
 var client=home.avatar_client
 client._packet({"id":str(client.serial),"result":{"items":[] if row.is_empty() else [row],"next":null}})
func _initialize() -> void:run.call_deferred()
func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 var client=home.avatar_client
 client.unavailable.disconnect(home._identity_lost);client.disconnect_host()
 home.store.directory="user://trophy-test-"+str(Time.get_ticks_usec())
 home._load_profile("alex");home._pause(false);home.training.dismiss_intro()
 home.walker.position=home.trophies.POS+Vector3(0,-1.03,-0.83)
 check(home._station()=="trophies","Controller can reach separate trophy shelf")
 press(home.prompts.USE_BUTTON)
 var pc=home.computer
 check(home.store.trophy_key=="" and pc.gallery.visible and pc.items[0].id=="empty","Offline profile gains no trophy")
 pc.close()
 client.trophies_supported=true;client.profile_id="alex"
 press(home.prompts.USE_BUTTON)
 var examples:=[]
 for shape in ["cup","medal","plaque"]:
  examples.append({"key":"org.test.game/"+shape,"game_id":"org.test.harbour-games","shape":shape,"earned":true,"title":{"cup":"Harbour champion","medal":"Perfect round","plaque":"Across the strait"}[shape],"criterion":"confirmed_win"})
 client._packet({"id":str(client.serial),"result":{"items":examples,"next":examples.back().key}})
 check(pc.items.size()==3 and home.trophies.shown.is_empty(),"Collection does not auto-pin")
 press(JOY_BUTTON_RIGHT_SHOULDER)
 check(home.trophies.requested==examples.back().key and home.trophies.pending,"Request next shelf")
 reply({})
 check(pc.items[0].id=="empty" and pc.gallery.arrows[0].visible,"Can go back from empty page")
 press(JOY_BUTTON_LEFT_SHOULDER)
 client._packet({"id":str(client.serial),"result":{"items":examples,"next":null}})
 for row in examples:
  var shape:String=row.shape
  if shape!="cup":press(JOY_BUTTON_DPAD_RIGHT)
  var previous:String=home.store.trophy_key
  check(pc.items[pc.index].shape==shape,"Browse "+shape)
  press()
  check(home.trophies.pending and home.trophies.requested==row.key and home.store.trophy_key==previous,"Check eligibility before replacing the displayed award")
  reply(row)
  check(home.store.trophy_key==row.key and home.facilities.results("trophy-case")[0].key==row.key,"Show only verified trophy")
  check(home.trophies.mesh_root!=null and home.trophies.mesh_root.find_children("*","MeshInstance3D",true,false).size()>0,"Renderable "+shape)
 var shots:=OS.get_environment("FIELD_ATLAS_SHOTS")
 if shots!="":
  for i in 4:await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_jpg(shots.path_join("trophies.jpg"),.92)==OK,"Capture trophy cabinet")
 press()
 check(home.store.trophy_key=="" and home.trophies.shown.is_empty() and pc.items.size()==3,"Clear shelf without discarding any awards")
 press();reply(examples.back())
 check(home.store.trophy_key==examples.back().key,"Pin again after clearing the shelf")
 press(JOY_BUTTON_DPAD_LEFT);press()
 reply({})
 check(home.store.trophy_key==examples.back().key and pc.items.size()==2,"Withdrawn award cannot overwrite the selected pin")
 pc.close()
 home._load_profile("alex")
 check(home.trophies.shown.is_empty() and home.trophies.pending,"Reload revalidates pin")
 reply({});check(home.trophies.shown.is_empty() and home.store.trophy_key=="","Withdrawn trophy disappears")
 home.trophies.open_gallery()
 check(home.trophies.pending,"Await a collection before changing profiles")
 var stale=str(client.serial)
 home._load_profile("bea")
 client._packet({"id":stale,"result":{"items":[{"key":"org.test.game/cup","earned":true,"shape":"cup","title":"Cup"}]}})
 check(home.trophies.shown.is_empty() and home.store.trophy_key=="","Late reply cannot equip another profile")
 print("GAME TROPHIES ", "PASS" if failures.is_empty() else "FAIL")
 quit(0 if failures.is_empty() else 1)
