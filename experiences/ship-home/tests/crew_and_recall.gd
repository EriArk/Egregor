# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var home
var world
var failed:=false

func check(ok:bool,label:String) -> void:
 if not ok:failed=true;push_error(label)

func press(key:int) -> void:
 for down in [true,false]:
  var ev:=InputEventJoypadButton.new();ev.button_index=key;ev.pressed=down;root.push_input(ev,true)

func photo(id:String) -> void:
 var path:=OS.get_environment("RECALL_SHOTS")
 if path.is_empty():return
 for i in 4:await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(path+"/"+id+".jpg",0.93)==OK,"Save screenshot")

func reopen(id:String) -> void:
 home._load_profile(id);home._pause(false);world=home.flight.avionics.world

func _initialize() -> void:run.call_deferred()
func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://recall-test-"+str(Time.get_ticks_usec());reopen("commuter")
 preload("cargo_fixture.gd").fit(home)
 var flight=home.flight;var pc=home.computer
 var vessel=home.lines[0]
 # Take a funded relief crew on a later, less crowded public run.
 var shift:Dictionary=world.Service.offer(world,0)
 check(not shift.is_empty() and not world.Service.rides_public(world,shift),"Full group gets a charter on a crowded service")
 var cargo:=""
 for key:String in world.jobs:
  if world.jobs[key].source==0 and world.load_freight(key,0):cargo=key;break
 var fuel:float=flight.avionics.fuel
 check(not cargo.is_empty() and world.embark_party("field-visitors","Field visitors",2),"Private ship holds a real consignment and two passengers")
 world.advance(280,0)
 home.step_onto_pier()
 check(world.Service.rides_public(world,world.Service.candidate(world,0)) and not world.Service.board(world,0,shift.id),"Free seats remove duplicate charter")
 var origin=flight.station_rooms[0]
 var worker:String=origin.crew_groups["waiting"].get_child(0).get_meta("traveller")
 world.ports["0"].credits-=8;world.captain_credits=8
 press(JOY_BUTTON_X);press(JOY_BUTTON_B);press(JOY_BUTTON_B)
 world.advance(325-world.now,0);vessel.tick(true)
 check(world.commuters.get("seats")==shift.seats and vessel.guests.any(func(actor):return actor.get_meta("traveller")==worker),"Same shift in the moving shuttle")
 if not OS.get_environment("RECALL_SHOTS").is_empty():
  var lens:=Camera3D.new();vessel.add_child(lens);lens.fov=70
  lens.position=Vector3(-1.69,1.29,0.08);lens.look_at(vessel.to_global(Vector3(0.65,0.92,-0.21)))
  home.walker.global_position=vessel.to_global(Vector3(-1.28,0.06,1.85))
  lens.make_current();home.game_hud.hide();await photo("relief-shift")
  home.walker.camera.make_current();home.game_hud.show();lens.queue_free()
 check(vessel.guests.size()<=3 and world.captain_credits==0 and not world.fare_offers.has("0"),"Seat and fare accounting")
 check(world.valid_save(JSON.parse_string(JSON.stringify(world.snapshot()))),"Serialized public crew is valid")
 home.store.save(home.rows);reopen("commuter")
 check(vessel.guests.any(func(actor):return actor.get_meta("traveller")==worker),"Resumed with the original crew")
 world.advance(420-world.now,0);vessel.tick(true);press(JOY_BUTTON_BACK);pc.update_dispatch();press(JOY_BUTTON_B)
 var room=flight.station_rooms[6]
 check(world.commuters.is_empty() and world.duty.has("15") and room.crew_groups["working"].get_child(0).get_meta("traveller")==worker,"Same worker reached the lab without a private charter")
 home.walker.global_position=room.to_global(Vector3(1.4,0.03,21.35))
 press(JOY_BUTTON_BACK)
 var choice:int=pc.items.find_custom(func(r):return r.id=="recall")
 check(choice>=0 and pc.page==pc.PASSAGE and pc.index==choice,"Call from field menu away from the ticket desk")
 press(JOY_BUTTON_BACK)
 check(pc.portal.visible and pc.portal.berth==15 and pc.portal.keys.has("recall"),"Visiting passenger sees the biostation")
 check(not pc.portal.keys.has("repair") and not pc.portal.keys.has("gear") and not pc.portal.keys.has("riders"),"No remote service or boarding at another port")
 press(JOY_BUTTON_B)
 check(pc.page==pc.BOARD and pc.items.any(func(row):return row.id=="field-research"),"Local field work is open to visiting researchers")
 var personal:int=pc.items.find_custom(func(row):return row.id=="hare/neri")
 check(personal>=0 and pc.visiting(),"Personal research is local to the biostation")
 if personal>=0:
  pc.select(personal);pc.activate()
  check(home.store.hare_started and pc.action.text=="Open journal" and flight.berth==0,"Accept on foot with private ship elsewhere")
 check(pc.needs_local_ship({"id":"freight"}) and not pc.needs_local_ship({"field_op":"researcher"}),"Haulage still requires the vessel")
 press(JOY_BUTTON_A);press(JOY_BUTTON_A);press(JOY_BUTTON_BACK)
 choice=pc.items.find_custom(func(r):return r.id=="recall")
 if choice<0:quit(1);return
 for i in choice:press(JOY_BUTTON_DPAD_DOWN)
 check(pc.action.text=="Call to this pad" and pc.description.text.contains("4 cr"),"Quote explains destination and unused fare")
 await photo("call-ship")
 home.store.writable=false;press(JOY_BUTTON_B)
 check(home.store.recall.is_empty() and world.passage.phase=="visiting","Failed request leaves ticket intact")
 home.store.writable=true;press(JOY_BUTTON_B)
 var due:int=home.store.recall.due
 check(home.call_ship().contains("already") and home.store.recall.due==due,"Repeated call keeps the original arrival")
 pc.close();reopen("commuter")
 check(home.store.recall.get("due")==due and home.visit_berth()==6 and flight.berth==0,"Recall survives restart without relocating immediately")
 check(home.passage_action("board",3,15).contains("approaching"),"No boarding while personal ship is arriving")
 world.advance(due-world.now-2,0);home.tick_recall()
 check(home.exterior.position.length()>100 and home.store.berth==0,"Private hull approaches the destination")
 if not OS.get_environment("RECALL_SHOTS").is_empty():
  var cam:=Camera3D.new();home.add_child(cam);cam.fov=55
  var hull:Vector3=home.exterior.global_position
  cam.global_position=hull+Vector3(11,5,-15);cam.look_at(hull+Vector3.UP*0.3);cam.make_current()
  home.game_hud.hide();await photo("approach")
  home.walker.camera.make_current();home.game_hud.show();cam.queue_free()
 world.advance(maxi(0,due-world.now),0)
 var foot:Vector3=flight.to_local(home.walker.global_position)
 home.store.writable=false;home.tick_recall()
 check(flight.berth==0 and world.captain_credits==0 and not home.store.recall.is_empty(),"Failed landing save retains the order and the prepaid ticket")
 home.store.writable=true;world.advance(5,0);home.tick_recall()
 check(flight.berth==6 and home.store.recall.is_empty() and world.passage.is_empty() and world.captain_credits==4,"Ship lands and refunds unused travel once")
 check(foot.distance_to(flight.to_local(home.walker.global_position))<0.03 and home.outside,"Captain stays on the ground at the same location")
 check(world.manifest()==cargo and world.passengers()==2 and flight.avionics.fuel==fuel and world.valid_save(world.snapshot()),"Cargo, ship equipment and accounts survive recall")
 reopen("commuter");check(flight.berth==6 and home.outside and world.captain_credits==4,"Single ship and refund after restart")
 home.walker.global_position=home.studio.exit_lift.global_position+Vector3.UP*0.04;press(JOY_BUTTON_X)
 check(home.riding,"Board recalled ship through its own lift")
 for i in 20:home._physics_process(0.1)
 check(not home.outside and home.store.shore_berth==-1,"Leave shore state when back aboard")
 # Other transport providers can land the captain without creating a ferry ticket.
 reopen("expedition")
 check(home.arrive_by_transport(3) and flight.local_air>0.9 and home.can_recall() and world.passage.is_empty(),"Non-ferry landing on Table Isle")
 check(not home.call_ship().is_empty() and not home.store.recall.is_empty(),"Recall without ticket or credits")
 reopen("expedition");world.advance(home.store.recall.due-world.now,0);home.tick_recall()
 check(home.store.berth==3 and world.captain_credits==0,"Other transport and zero balance")
 if not failed:print("PASS: overflow charter, commuter identity across station, ferry and shift, paid and ticketless recall, restart, rollback, refund and boarding.")
 quit(1 if failed else 0)
