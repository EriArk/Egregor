# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]
var home
var f
var w
var pc
func check(ok:bool,why:String) -> void:
 if not ok:errors.append(why);push_error(why)

func press(key:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=key;event.pressed=down;root.push_input(event,true)

func _initialize() -> void:run.call_deferred()
func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://ferry-"+str(Time.get_ticks_usec());home._load_profile("rider");home._pause(false)
 preload("cargo_fixture.gd").fit(home)
 pc=home.computer;f=home.flight;w=f.avionics.world
 var old:Dictionary=w.snapshot();old.erase("passage");check(w.valid_save(old),"Prior homes load without a ticket")
 # Earn credits from the local float in this test profile and secure an actual private cargo.
 w.captain_credits=8;w.ports["0"].credits-=8
 var cargo:=""
 for key:String in w.jobs:
  if w.jobs[key].source==0 and w.load_freight(key,0):cargo=key;break
 check(cargo!="","Private ship has freight aboard")
 var fuel:float=f.avionics.fuel
 home.studio.set_exit_height(f.GROUND_Y);home._outside(true)
 home.walker.global_position=f.station_rooms[0].to_global(home.ferry.GATE+Vector3.UP*0.05)
 check(home._station()=="ferry_pier","Pier accessible from the pad")
 press(JOY_BUTTON_X);check(pc.visible and pc.page==pc.PASSAGE and pc.action.text=="Buy return ticket","Gamepad ticket kiosk")
 home.store.writable=false;home.store.error="Test disk unavailable";press(JOY_BUTTON_B)
 check(w.passage.is_empty() and w.captain_credits==8,"Failed ticket purchase rolls back")
 home.store.writable=true;press(JOY_BUTTON_B)
 check(w.captain_credits==0 and w.passage.get("phase")=="booked" and w.valid_save(w.snapshot()),"Round-trip reserve conserves credit supply")
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_B)
 check(w.passage.is_empty() and w.captain_credits==8,"Unboarded ticket fully refunded")
 press(JOY_BUTTON_B)
 var frozen:Dictionary=w.snapshot()
 w.advance(w.Line.DWELL+2,0);pc.update_dispatch()
 check(not w.Line.board(w,0,0) and pc.action.text=="Wait for Willow","Missed departure retains ticket")
 press(JOY_BUTTON_B);check(w.Line.wait_at(0,w.now)==0,"Wait through the real schedule")
 var leave:int=w.Line.service(w.now).leave
 var depart:int=w.Line.service(w.now).number
 var left:int=w.ports["0"].credits
 press(JOY_BUTTON_B)
 check(w.passage.get("phase")=="outbound" and not pc.visible and w.ports["0"].credits==left+w.Line.FARE,"Reserved seat, one operator payment")
 check(home.visit_berth()==-1 and f.berth==0 and home.ferry.guests.size()<4,"Passenger aboard a different vessel")
 check(not w.Line.board(w,0,depart) and not w.Line.disembark(w),"Cannot double-board or leave in flight")
 w.advance(leave-w.now+18,0);home.ferry.tick(true)
 for i in 15:await physics_frame
 var foot:Vector3=home.ferry.to_local(home.walker.global_position)
 check(foot.y>=-0.08 and foot.y<0.3 and absf(foot.x)<2,"Moving saloon carries the passenger on its floor")
 var then:=foot
 Input.action_press("walk_back")
 for i in 22:await physics_frame
 Input.action_release("walk_back")
 foot=home.ferry.to_local(home.walker.global_position)
 check(foot.distance_to(then)>0.3 and foot.y> -0.10,"Can walk while the shuttle is under way")
 check(home.store.save(home.rows),"Save in transit");home._load_profile("rider");home._pause(false);w=f.avionics.world
 check(w.passage.get("leg")==depart and w.passage.get("phase")=="outbound" and w.captain_credits==0 and w.manifest()==cargo,"Same service and private freight after reopening")
 check(f.berth==0 and home.visit_berth()==-1 and home.ferry.to_local(home.walker.global_position).distance_to(home.ferry.AISLE)<0.2,"Relaunch inside the correct cabin")
 press(JOY_BUTTON_X);check(is_instance_valid(home.leisure),"Sit in reserved seat")
 press(JOY_BUTTON_X);check(not is_instance_valid(home.leisure),"Stand again")
 press(JOY_BUTTON_BACK);check(pc.visible and pc.action.disabled and pc.title.text.contains("Biostation"),"Ticket shows destination and locks the gangway in flight")
 w.advance((depart+1)*w.Line.LEG-w.now,0);home.ferry.tick(true);pc.update_dispatch()
 home.store.writable=false;press(JOY_BUTTON_B);check(w.Line.travelling(w.passage) and pc.visible,"Failed landing save keeps passenger aboard")
 home.store.writable=true;press(JOY_BUTTON_B)
 check(w.passage.get("phase")=="visiting" and home.visit_berth()==6 and f.berth==0 and home._station()=="ferry_pier","Disembark in the biostation; parked ship remains at Lantern")
 home._load_profile("rider");home._pause(false);w=f.avionics.world
 check(home.visit_berth()==6 and home._station()=="ferry_pier","Visit survives a restart")
 home.walker.global_position=f.station_rooms[6].to_global(Vector3(0.84,0.1,11.18));press(JOY_BUTTON_X)
 check(pc.visible and pc.page==pc.PASSAGE and pc.action.disabled,"Local hall cannot board from across the station")
 pc.close();home.walker.global_position=f.station_rooms[6].to_global(home.ferry.GATE+Vector3.UP*0.08);press(JOY_BUTTON_X)
 press(JOY_BUTTON_B);check(w.passage.get("phase")=="return" and w.Line.escrow(w.passage)==0 and w.captain_credits==0,"Prepaid return works at zero balance")
 w.advance((int(w.passage.leg)+1)*w.Line.LEG+w.Line.DWELL-w.now,0)
 home._physics_process(0.016)
 check(w.passage.is_empty() and home.visit_berth()==0 and w.manifest()==cargo and f.avionics.fuel==fuel,"End of dwell returns passenger, cargo and fuel intact")
 check(w.valid_save(w.snapshot()),"Balances still conserved")
 home.walker.global_position=home.studio.exit_lift.global_position+Vector3.UP*0.05;press(JOY_BUTTON_X)
 check(home.riding,"Own ship can be re-entered by its lift")
 var invalid:Dictionary=frozen.duplicate(true);invalid.passage.leg=99
 check(not w.valid_save(invalid),"Reject malformed passage")
 # The same service works with the home ship parked at the opposite endpoint.
 home._load_profile("biologist");home._pause(false);w=f.avionics.world
 f.reset(6);home.store.berth=6;w.ports["15"].credits-=8;w.captain_credits=8
 w.advance(w.Line.LEG,0)
 home.studio.set_exit_height(f.GROUND_Y);home.step_onto_pier();press(JOY_BUTTON_X);press(JOY_BUTTON_B);press(JOY_BUTTON_B)
 check(w.Line.travelling(w.passage) and w.passage.home==15,"Board from the biostation with a different profile")
 w.advance(w.Line.LEG,0);home.ferry.tick(true)
 home.walker.global_position=home.ferry.to_global(home.ferry.EXIT+Vector3.UP*0.06);press(JOY_BUTTON_X)
 check(w.passage.get("phase")=="visiting" and f.berth==6 and home.lantern_port(),"Walk off via the gangway into Lantern without relocating the private ship")
 press(JOY_BUTTON_BACK);check(pc.page==pc.PORT_MAP and not pc.items.any(func(row):return row.id=="berth") and pc.items.any(func(row):return row.id=="pier"),"Visitor map leads to the return pier")
 pc.close()
 if errors.is_empty():print("PASS: public round trip, missed departure, fare/refund, moving saloon, seats, shore visit, two reloads, atomic landing and recovery of parked ship with cargo.")
 quit(0 if errors.is_empty() else 1)
