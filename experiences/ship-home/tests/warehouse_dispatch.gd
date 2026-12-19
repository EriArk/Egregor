# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var issues:Array[String]=[]
var pc

func check(value:bool,note:String) -> void:
 if not value:issues.append(note);push_error(note)

func press(button:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=button;event.pressed=down;root.push_input(event,true)

func highlight(id:String) -> bool:
 var n:int=pc.items.find_custom(func(row):return row.id==id)
 if n<0:check(false,"Missing order: "+id);return false
 for step in absi(n-pc.index):press(JOY_BUTTON_DPAD_DOWN if n>pc.index else JOY_BUTTON_DPAD_UP)
 check(pc.items[pc.index].id==id,"Gamepad selected "+id)
 return true

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://warehouse-"+str(Time.get_ticks_usec());home._load_profile("freighter");home._pause(false)
 preload("cargo_fixture.gd").fit(home)
 var flight=home.flight;var world=flight.avionics.world;pc=home.computer
 world.Service.release_offers(world);world.jobs.clear()
 var source:=15;var yard:=0;var island:=1
 world.ports["8"].stock[2]=0
 world.ports["15"].stock=[6,6,32];world.ports["0"].stock=[8,2,0];world.ports["1"].stock[2]=0
 world.post_jobs()
 check(world.jobs["0"].source==source and world.jobs["1"].source==source,"Two independent buyers for one producer")
 var old:Dictionary=world.snapshot();old.erase("freight_receipts")
 check(world.valid_save(old),"Previous profiles can open dispatch")
 flight.reset(6);home._outside(true)
 var room=flight.station_rooms[6]
 home.walker.global_position=room.to_global(room.LOADING_BAY+Vector3(-0.83,-0.87,0))
 check(home._station()=="loading_bay","Station walk-up prompt")
 press(JOY_BUTTON_X)
 check(pc.visible and pc.page==pc.WAREHOUSE and pc.description.text.contains("paused"),"Walk-in displays full warehouse")
 check(room.crate_bodies.all(func(body):return body.visible),"Full rack has eight physical cases")
 if highlight("shipment-1"):
  home.store.writable=false;home.store.error="Disk unavailable";press(JOY_BUTTON_LEFT_SHOULDER)
  check(world.jobs["1"].phase=="open" and pc.notice.text==home.store.error,"Rollback NPC booking when save fails")
  home.store.writable=true;press(JOY_BUTTON_LEFT_SHOULDER)
 var carrier:int=world.jobs["1"].owner
 check(carrier in world.FLEET,"A real local ship accepted the specific buyer")
 if highlight("shipment-1"):
  press(JOY_BUTTON_B);check(flight.avionics.target==carrier,"Radar follows assigned ship")
 if highlight("shipment-0"):press(JOY_BUTTON_B)
 check(world.manifest()=="0" and world.ports["15"].stock[2]==28,"Captain loads four cases of specimens")
 room.sync_teams(world,true)
 check(room.crate_bodies.filter(func(body):return body.visible).size()==7,"Rack reflects the departed lot")
 pc.leave_page();check(not pc.visible,"Back returns from the physical rack to the room")
 home._outside(false);pc.open_deck_station("freight-pallet");press(JOY_BUTTON_B)
 check(flight.avionics.target==yard,"Lower deck plots the booked destination")
 pc.close();home._load_profile("freighter");home._pause(false);world=flight.avionics.world
 check(world.manifest()=="0" and world.jobs["1"].owner==carrier,"Both hauls resume after reload")
 flight.reset(0);pc.open_deck_station("freight-pallet")
 var fee:int=world.jobs["0"].fee
 home.store.writable=false;press(JOY_BUTTON_B)
 check(world.freight_receipts.is_empty() and world.supply.lots.is_empty() and world.manifest()=="0","No signed receipt for a failed unload")
 home.store.writable=true;press(JOY_BUTTON_B)
 check(world.captain_credits==fee and world.freight_receipts.size()==1 and world.ports["0"].stock[2]==4,"Buyer accepts samples and pays exactly once")
 pc.close()
 world.advance(30,0)
 check(world.ports["0"].batch_due>0 and world.ports["15"].batch_due>0,"Receiver and previously blocked supplier both run a batch")
 var last:=0
 while last<650 and not world.freight_receipts.any(func(r):return r.source==source and r.dest==island and r.carrier==carrier):
  world.advance(5,0);last+=5
 check(last<650 and world.ports["15"].batches>0 and world.ports["0"].batches>0,"NPC physically delivers and both shifts finish")
 check(world.captain_credits==fee and world.deliveries.size()==1,"NPC delivery has a separate account")
 flight.reset(1);pc.open_deck_station("warehouse");press(JOY_BUTTON_B)
 check(pc.page==pc.WAREHOUSE and pc.items.any(func(row):return row.measure=="Delivery signed" and row.body.contains(world.R.CONTACTS[carrier].name)),"Island receiving desk identifies carrier")
 pc.leave_page();check(pc.visible and pc.items[pc.index].id=="warehouse","On-board desk goes back to ship computer")
 check(home.store.save(home.rows),"Persist dispatched shipments");home._load_profile("freighter");world=flight.avionics.world
 check(world.freight_receipts.any(func(r):return r.dest==island and r.carrier==carrier),"Port receipts persisted")
 var damaged:Dictionary=world.snapshot();damaged.freight_receipts[0].units=world.LOT+1
 check(not world.valid_save(damaged),"Malformed receipt rejected")
 if issues.is_empty():print("PASS: warehouse gamepad, two buyers, captain and NPC haul, radar, receiving, settlement, save rollback and both factories producing.")
 quit(0 if issues.is_empty() else 1)
