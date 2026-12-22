# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Integration against a freshly seeded native universe, exercising the normal computer and pallet.
func _initialize() -> void:
 run.call_deferred()

func refreshed(pc, stage:int) -> bool:
 var until:=Time.get_ticks_msec()+10000
 while Time.get_ticks_msec()<until:
  pc.update_dispatch()
  var f=pc.captain_freight
  if f.ready_manifest and not f.writing and int(f.active.get("stage",0))==stage:return true
  await process_frame
 return false

func photo(name_value:String) -> void:
 var directory:=OS.get_environment("FREIGHT_SHOTS")
 if directory.is_empty():return
 for frame in 4:await RenderingServer.frame_post_draw
 var err:=root.get_texture().get_image().save_webp(directory.path_join(name_value+".webp"),true,0.9)
 if err!=OK:fail("Screenshot failed")

func accept() -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=JOY_BUTTON_B;event.pressed=down;root.push_input(event,true)

func fail(message:String) -> void:
 push_error(message);quit(1)

func run() -> void:
 var home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://freight-test-"+str(Time.get_ticks_usec())
 home._load_profile("freighter-"+str(Time.get_ticks_usec()));home._pause(false)
 preload("cargo_fixture.gd").fit(home)
 var pc=home.computer
 home.flight.reset(0);pc.open_warehouse(true)
 if pc.page!=pc.SHARED_FREIGHT or not await refreshed(pc,0):
  fail("Warehouse did not open native dispatch: "+pc.captain_freight.status);return
 if pc.captain_freight.offers.is_empty():
  fail("No funded consignment at test port");return
 var lot:Dictionary=pc.captain_freight.offers.front()
 var balance:int=pc.captain_freight.balance
 await photo("01-freight-offer")
 accept()
 if not await refreshed(pc,1):fail("Reserve: "+pc.captain_freight.status);return
 var src:int=pc.shared_dispatch.site_for(lot.source);var dest:int=pc.shared_dispatch.site_for(lot.dest)
 home.flight.reset(home.flight.Regions.CONTACTS[src].site);pc.open_deck_station("freight-pallet")
 if not await refreshed(pc,1):fail("No reserved lot at departure");return
 accept()
 if not await refreshed(pc,2) or not home.studio.service.consignment.visible:
  fail("Load: "+pc.captain_freight.status);return
 home.flight.reset(home.flight.Regions.CONTACTS[dest].site);pc.open_warehouse(true)
 if not await refreshed(pc,2):fail("No manifest at receiver");return
 await photo("02-freight-manifest")
 accept()
 if not await refreshed(pc,0) or pc.captain_freight.balance!=balance+int(lot.fee) or home.studio.service.consignment.visible:
  fail("Deliver: "+pc.captain_freight.status);return
 print("PASS: controller reserved ",lot.id,", loaded at ",lot.source,", delivered at ",lot.dest,", pallet emptied, carrier paid ",lot.fee)
 home.queue_free();await process_frame;quit()
