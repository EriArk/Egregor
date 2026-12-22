# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var failures:Array[String]=[]
func check(ok:bool,label:String) -> void:
 if not ok:failures.append(label);push_error(label)

func press(key:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=key;e.pressed=down;root.push_input(e,true)

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://service-"+str(Time.get_ticks_usec())
 home._load_profile("line");home._pause(false)
 var f=home.flight;var a=f.avionics;var w=a.world;var s=w.Service;var pc=home.computer
 var legacy:Dictionary=w.snapshot();legacy.erase("departures")
 check(w.valid_save(legacy),"Load previous timetable-free save")
 legacy.fraction=1.0
 var rounded=a.Director.new()
 check(rounded.valid_save(legacy),"Rounded clock in an older save is readable")
 rounded.restore(legacy);rounded.advance(0.1,0)
 check(rounded.now==1 and is_equal_approx(rounded.fraction,0.1),"Carry the saved second once")
 var first:Dictionary=s.departure(0,0)
 check(first.dest==15 and first.seats==2 and s.departure(1,0).is_empty(),"Lantern shift and station-only offers")
 for site:int in f.Regions.BERTH_CONTACT:
  if not s.station(site):continue
  for shift in 8:
   var run:Dictionary=s.departure(site,shift*s.SHIFT)
   check(s.station(run.dest) and run.dest!=site and run.seats<=w.Deck.SEATS,"Reachable group from each station")
 check(w.embark_party("other","Existing passengers",7) and not s.board(w,0,first.id),"No partial bookings")
 w.disembark_party("other")
 check(not s.board(w,15,first.id) and not s.board(w,0,s.departure(0,s.SHIFT).id),"Reject remote and expired or future ads")
 home._outside(true)
 var room=f.station_rooms[0];home.walker.global_position=room.to_global(Vector3(0.8,0.1,11.18))
 var waiting:Node3D=room.crew_groups["waiting"]
 var worker_id:String=waiting.get_child(0).get_meta("traveller")
 var appearance:Dictionary=waiting.get_child(0).get_node("Chubrik").look.duplicate()
 check(appearance.id==worker_id,"Waiting passenger uses the manifest identity")
 check(waiting.get_child_count()==first.seats and worker_id==first.id+"/0","Booked identities waiting in the departure hall")
 room.guide_departure(room.to_local(home.walker.global_position),"test")
 check(room.concourse.destination=="berth" and room.concourse.guide.visible,"Departure trail inside station")
 room.concourse.track("mess");room.clear_departure()
 check(room.concourse.destination=="mess","Keep manually chosen destination")
 room.concourse.track("")
 check(home._station()=="departures","Physical board accessible from station vestibule")
 press(JOY_BUTTON_X)
 check(pc.visible and pc.action.text=="Accept","Controller opens departures")
 var fee:int=s.fare(first)
 check(pc.figures.text.contains("%d cr"%fee) and pc.description.text.contains("Paid by"),"Fare and payer shown before boarding")
 check(w.fare_offers.has("0") and w.captain_credits==0,"Publication reserves station funds")
 var funds:int=w.ports["15"].credits
 pc.refresh();check(w.ports["15"].credits==funds,"Refresh does not charge twice")
 home.store.writable=false;home.store.error="Disk unavailable"
 press(JOY_BUTTON_B)
 check(w.passengers()==0 and w.departures.is_empty() and pc.notice.text=="Disk unavailable","Booking failure keeps seats and ad available")
 home.store.writable=true
 var previous:int=a.target
 press(JOY_BUTTON_B)
 check(w.passengers()==2 and home.passengers.guests.size()==2 and a.target==previous and home.store.tracked_job=="party/"+str(first.id),"Board via controller without re-routing")
 var tracked:=preload("res://scripts/journal_entries.gd").find(home,"party/"+str(first.id))
 check(tracked.get("goal")==15 and tracked.pay==fee and tracked.drop=="","Passenger assignment shows the reserved fare and cannot leave passengers behind")
 check(home.passengers.caption(worker_id).begins_with("Worker") and home.passengers.role(worker_id)[1].contains(a.CATALOG[first.dest].name),"Worker explains destination")
 check(not room.crew_groups.has("waiting") and home.passengers.guests.has(worker_id),"Same crew moves from concourse to cabin")
 check(home.passengers.guests[worker_id].node.get_node("Chubrik").look==appearance,"No change of face or uniform on boarding")
 check(not s.board(w,0,first.id),"No duplicate booking")
 check(s.arrive(w,2).is_empty() and w.passengers()==2,"Wrong station retains group")
 press(JOY_BUTTON_A);home._outside(false)
 home._load_profile("line");home._pause(false);w=a.world
 check(w.passengers()==2 and home.passengers.guests.size()==2,"Cabin restored after relaunch")
 check(home.passengers.guests[worker_id].node.get_node("Chubrik").look==appearance,"Returning to a cabin preserves a passenger's appearance")
 check(w.guest_parties[first.id].ticket.fare==fee and w.captain_credits==0,"Ticket retains the full reserved fare across reload")
 # The timetable fixture requires a quiet corridor. Interceptions have their own test.
 w.pirate_quiet_until=w.now+240
 home.walker.sit();f.interact()
 for i in 20:f.tick(0.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(f.autopilot.engage(f,15),"Autopilot accepts scheduled destination")
 for i in 4000:
  f.tick(0.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
  if f.autopilot.destination<0:break
 f.interact();f.interact()
 check(f.mode==f.Mode.LANDING,"Clearance and assisted approach")
 home.store.writable=false;home.store.error="Disk unavailable"
 for i in 110:
  if f.mode==f.Mode.BERTH:break
  home._physics_process(0.1)
 check(f.berth==6 and w.duty.is_empty() and w.passengers()==2 and home.passengers.guests.size()==2,"Failed landing save retains scheduled group")
 check(w.captain_credits==0 and w.guest_parties[first.id].ticket.fare==fee,"Failed landing cannot spend the reserve")
 home.store.writable=true
 # The cabin shortcut now opens Journal. Retry at the destination counter.
 pc.open_departures()
 check(pc.items[pc.index].id=="passenger-run-"+str(first.id),"Arrivals selects the booked party")
 press(JOY_BUTTON_B)
 check(w.passengers()==0 and home.passengers.guests.is_empty() and pc.notice.text.contains("on time"),"Retry at destination settles on-time group once")
 pc.close()
 check(s.arrive(w,15).is_empty() and not s.board(w,0,first.id),"Settled ad cannot replay")
 home._load_profile("line");home._pause(false);w=a.world
 check(w.captain_credits==fee and w.deliveries.back().paid==fee,"Single payout and receipt after save, retry and reload")
 check(w.passengers()==0 and w.bulletin(0).contains("on time"),"Receipt and booking survive relaunch")
 home._outside(true)
 var lab=f.station_rooms[6];var workers:Node3D=lab.crew_groups["working"]
 check(workers.get_child_count()==first.seats and workers.get_child(0).get_meta("traveller")==worker_id,"Same team starts work at destination after reload")
 check(workers.get_child(0).get_node("Chubrik").look==appearance,"Same worker arrives on duty")
 pc.open_deck_station("port-service")
 check(pc.description.text.contains("2 crew on shift"),"Operations lists the relief shift")
 pc.close();home._outside(false)
 var test_world=a.Director.new()
 var checkpoint:Dictionary=JSON.parse_string(JSON.stringify(w.snapshot()))
 check(test_world.valid_save(checkpoint),"Occupied duty roster survives JSON")
 test_world.restore(checkpoint)
 var port:Dictionary=test_world.ports["15"]
 port.batch_due=0;port.stock=[6,6,0]
 test_world.advance(30-test_world.now%30,0)
 check(port.batch_due-test_world.now==60 and port.stock==[5,4,0],"Relief shift saves time and still consumes full supplies")
 test_world.advance(int(test_world.duty["15"].until)-test_world.now,0)
 check(test_world.duty.is_empty(),"Offscreen relief shift ends on its deadline")
 var legacy_world=a.Director.new()
 legacy_world.restore(w.snapshot())
 s.release_offers(legacy_world)
 var old:Dictionary=legacy_world.snapshot();old.schema=8;old.erase("duty");old.erase("fare_offers")
 var upgraded:Dictionary=a.Director.upgrade_save(old)
 check(a.Director.valid_save(upgraded) and upgraded.duty.is_empty(),"Previous saves retain ticket history without invented workers")
 # Production can exhaust Lantern’s second batch before the group returns.
 # Supply two real batches after the public crossing has left.
 w.advance(500-w.now,a.sector)
 w.ports["0"].stock=[6,14,6]
 var return_run:Dictionary=s.departure(15,w.now)
 check(s.board(w,15,return_run.id),"Board return group")
 w.advance(w.guest_parties[return_run.id].ticket.due+1-w.now,a.sector)
 f.mode=f.Mode.FLYING;home.walker.sit();a.navigate_to(return_run.dest)
 f.location=f.BERTHS[a.CATALOG[return_run.dest].site]+Vector3(0,12,10);f.sync_view()
 f.interact();f.interact()
 for i in 110:
  if f.mode==f.Mode.BERTH:break
  home._physics_process(0.1)
 check(w.passengers()==0 and w.bulletin(a.sector).contains("late"),"Late group automatically received on normal touchdown")
 check(w.valid_save(JSON.parse_string(JSON.stringify(w.snapshot()))),"Valid serialized timetable")
 check(w.captain_credits==fee+s.fare(return_run),"Late delivery honours the published fare")
 check(w.record.count("passengers")==2 and w.record.totals.passengers.paid==w.captain_credits,"Actual fares survive a retry and a late arrival")
 check_funding(a.Director)
 home._load_profile("visitor")
 check(a.world.departures.is_empty() and a.world.passengers()==0,"Separate captain's timetable")
 if failures.is_empty():print("PASS: funded timetable, controller booking, two paid arrivals, conserved credits, rollback, fare expiry and legacy tickets.")
 quit(0 if failures.is_empty() else 1)


func check_funding(director) -> void:
 var world=director.new();var line=world.Service
 var buyer:Dictionary=world.ports["15"]
 var budget:int=buyer.credits
 var freight:int=world.purchase_total(world.jobs["15"])
 var quote:int=line.fare(line.departure(0,world.now))
 # Leave exactly one credit less than a fare once the existing freight order is honoured.
 var moved:=budget-freight-quote+1
 buyer.credits-=moved;world.captain_credits+=moved
 check(line.offer(world,0).is_empty() and world.fare_offers.is_empty(),"An unfunded flight cannot use freight money")
 buyer.credits+=1;world.captain_credits-=1
 var run:Dictionary=line.offer(world,0)
 check(run.get("fare",0)==quote and buyer.credits==freight,"Exactly funded flight can be published")
 var saved:Dictionary=JSON.parse_string(JSON.stringify(world.snapshot()))
 check(director.valid_save(saved),"Published escrow preserves money supply")
 var invalid:=saved.duplicate(true);invalid.fare_offers["0"].fare+=1
 check(not director.valid_save(invalid),"Inflated fare is rejected")
 var resumed=director.new();resumed.restore(saved)
 check(line.offer(resumed,0).fare==quote and resumed.ports["15"].credits==freight,"Published offer survives reload without a second debit")
 # Let the regional clock turn over without unrelated trade settling in this single tick.
 resumed.now=line.SHIFT-1;resumed.advance(1,0)
 check(resumed.fare_offers.is_empty() and resumed.ports["15"].credits==freight+quote,"Expired offer refunds the paying port")
 check(line.board(world,0,run.id) and world.disembark_party(run.id) and buyer.credits==freight+quote,"Removing a booked party returns unused escrow")
 var old:=saved.duplicate(true);old.schema=9;old.erase("fare_offers")
 old.ports["15"].credits+=quote
 old.departures={"0":0};old.guest_parties={run.id:{"title":run.title,"seats":run.seats,"ticket":{"origin":0,"dest":15,"slot":0,"due":run.duration,"shift":true}}}
 var upgraded:Dictionary=director.upgrade_save(old)
 check(director.valid_save(upgraded),"Pre-fare contract migrates without inventing funds")
 resumed.restore(upgraded)
 var balance:int=resumed.captain_credits
 line.arrive(resumed,15)
 check(resumed.captain_credits==balance and not resumed.deliveries.back().has("paid"),"Legacy crew finishes under its original terms")
