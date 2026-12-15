# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
func _initialize() -> void:run.call_deferred()

func fail(message:String) -> void:
 push_error(message)
 quit(1)

func run() -> void:
 var home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://test-settlement-"+str(Time.get_ticks_usec())
 home._load_profile("test");home._pause(false)
 var flight=home.flight
 if flight.island_depots.size()!=flight.Regions.ISLANDS.size():
  fail("An inhabited island has no reachable dispatch point");return
 for berth:int in flight.island_depots:
  flight.reset(berth);home.outside=true
  home.walker.global_position=flight.to_global(flight.island_depots[berth])
  if home._station()!="island_depot":
   fail("Dispatch prompt missing at berth %d"%berth);return
 home._interact()
 if home.computer.page!=home.computer.SERVICES or not "stock" in home.computer.portal.keys:
  fail("Depot has no local services or freight desk");return
 home.computer.open_service("stock")
 if not home.computer.visible or home.computer.page not in [home.computer.SHARED_FREIGHT,home.computer.WAREHOUSE]:
  fail("Generated depot did not open dispatch");return
 home.computer.close()
 flight.reset(0);home.store.shore_berth=1;home.outside=true
 home.walker.global_position=flight.to_global(flight.island_depots[1])
 home._interact()
 if home.computer.page!=home.computer.SERVICES or not "recall" in home.computer.portal.keys:
  fail("Visitor has no local recall service");return
 home.computer.open_service("recall")
 if home.computer.page!=home.computer.PASSAGE or home.computer.items[home.computer.index].id!="recall":
  fail("Visiting captain did not get the ship recall action");return
 print("PASS: ",flight.island_depots.size()," depots, local ship dispatch and visiting passenger recall")
 home.queue_free();await process_frame;quit()
