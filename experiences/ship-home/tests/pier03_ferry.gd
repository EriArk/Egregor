# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## A ticketed trip on the real Reed. Walk in ferry space, including when
## the private ship parked at Echo rotates the entire flight scene by PI.
const Line:=preload("res://scripts/public_line.gd")
const Reed:=preload("res://scripts/pier03/ferry/reed.gd")
var h
var w
var boat
var errors:=0

func _initialize() -> void:run.call_deferred()

func check(ok:bool,label:String) -> bool:
 if not ok:
  errors+=1
  push_error(label)
 return ok

func foot() -> Vector3:return boat.to_local(h.walker.global_position)

func use() -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=JOY_BUTTON_X
  event.pressed=down
  root.push_input(event,true)

func walk(point:Vector3) -> void:
 var key:="walk_" if Input.get_connected_joypads().is_empty() else "walk_key_"
 h.walker.yaw=0.
 for step in 210:
  var gap:Vector3=boat.to_global(point)-h.walker.global_position
  if Vector2(gap.x,gap.z).length()<.11:break
  for axis in [["right",gap.x],["left",-gap.x],["forward",-gap.z],["back",gap.z]]:
   if axis[1]>.022:Input.action_press(key+axis[0],clampf(axis[1]*2.25,.28,1.))
   else:Input.action_release(key+axis[0])
  await physics_frame
 for action in ["left","right","forward","back"]:Input.action_release(key+action)
 for step in 12:await physics_frame
 check(h.walker.is_on_floor() and foot().distance_to(point)<.30,"Walk to %s, stopped at %s"%[point,foot()])

func skip(to:int) -> void:
 w.advance(to-w.now,0)
 boat.tick(true)

func approach() -> void:
 boat.tick(false)
 for frame in 4:await physics_frame
 await walk(Vector3(-3.12,.27,Reed.DOOR))
 check(h._station()=="ferry_pier" and h.nearby_pier()==1,"Ticket prompt follows the physical ramp up to the door")

func board(site:int) -> bool:
 if not check(h.nearby_pier()==1,"Reach the actual Reed gate"):return false
 var wait:=Line.wait_at(site,w.now,1)
 if wait>0:skip(w.now+wait)
 var run:=Line.service(w.now,1)
 h.passage_action("board",run.number,site)
 if not check(Line.travelling(w.passage) and h.ferry==boat,"Board the paid leg at "+str(site)):return false
 var roster:=[]
 for person:Node3D in boat.guests:
  var id:String=person.get_meta("traveller")
  check(id not in roster,"A single actor for "+id)
  roster.append(id)
 check(roster.size()==run.riders and roster.size()<Line.CAPACITY,"Real assigned passengers")
 check(boat.gangway.visible and foot().x<Reed.SILL.x,"Start on the deployed boarding plate")
 return true

func profile(id:String) -> void:
 h._load_profile(id)
 h._pause(false)
 w=h.flight.avionics.world
 h.flight.reset(1)
 h.store.berth=1
 h.step_onto_pier(1)
 boat=h.lines[1]

func transfer() -> void:
 # The research connection opens while the player can still be inside Reed.
 profile("transfer")
 w.corridor="research"
 h.sync_corridor()
 skip(2*Line.LEG)
 if not check(w.Ticket.choose(w,"met",1,true) and w.Ticket.choose(w,"shuttle",1,true),"Through seat for Sella"):return
 var itinerary:Dictionary=boat.Journey.quote(1,14,w.now,w.corridor)
 var fare:=2*Line.FARE
 w.ports["0"].credits-=fare
 w.captain_credits+=fare
 h.passage_action("buy",-1,1,15)
 if not board(1):return
 var person:String=w.Ticket.PARTY+"/0"
 check(boat.guests.any(func(g):return g.get_meta("traveller")==person),"Sella rides Reed")
 skip(itinerary.legs[1].board)
 h.lines[Line.LINK].tick(false)
 var places:=[]
 for i in [1,Line.LINK]:
  for guest in h.lines[i].guests:
   if guest.get_meta("traveller")==person:places.append(i)
 check(h.ferry==boat and places==[Line.LINK],"Only one Sella while changing boats at the laboratory")

func run() -> void:
 h=load("res://main.tscn").instantiate()
 root.add_child(h)
 while not h.cabin_ready:await process_frame
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.disconnect_host()
 h.store.directory="user://pier03-"+str(Time.get_ticks_usec())
 profile("rider")
 check(boat.stops[0].get_child_count()==0 and boat.stops[1].get_child_count()>0,"Single Echo quay and original interchange")
 check(boat.gate(1).is_equal_approx(Reed.Plan.gate(h.flight)),"Ticket and gangway share the Echo plan")
 check(h._station()=="ferry_pier","Timetable has priority on the landing")
 await approach()
 var before:int=w.captain_credits
 skip(Line.service(w.now,1).leave)
 check(h.walker.global_position.distance_to(boat.gate_world(1))<.16,"Missed departure safely returns to the quay")
 check(w.passage.is_empty() and w.captain_credits==before,"Stepping onto the public plate never charges a fare")
 skip(w.now+Line.wait_at(1,w.now,1))
 await approach()
 var fare:=2*Line.FARE
 w.ports["0"].credits-=fare
 w.captain_credits+=fare
 h.passage_action("buy",-1,1,15)
 check(Line.escrow(w.passage)==fare,"One prepaid round trip")
 var threshold:=foot()
 if not board(1):h._finish_exit(1);return
 check(foot().distance_to(threshold)<.10,"Board from the threshold without jumping back")
 await walk(Reed.AISLE)
 if check(h._station()=="ferry_seat","Available seat across from the door"):
  use()
  check(is_instance_valid(h.leisure) and h.walker.stationary,"Rest in a real cushion")
  use()
  check(not is_instance_valid(h.leisure) and not h.walker.stationary,"Back on foot")
 await walk(Vector3(0,Reed.FLOOR,-3.65))
 await walk(Vector3(0,Reed.FLOOR,-7.86))
 check(h._station()=="ferry_guest","Speak to a passenger beside the aisle")
 await walk(Vector3(0,Reed.FLOOR,-8.95))
 var run:=Line.voyage(w.passage)
 skip(run.leave+3)
 check(not boat.gangway.visible and boat.reed.hatch.collision_layer==boat.LAYER,"Hatch sealed before lift")
 var previous:=foot()
 skip(run.leave+47)
 for step in 16:await physics_frame
 check(foot().distance_to(previous)<.10 and h.walker.is_on_floor(),"Cabin floor carries the player through time jumps")
 check(h.store.save(h.rows),"Save the crossing")
 h._load_profile("rider")
 h._pause(false)
 w=h.flight.avionics.world
 check(h.ferry==boat and foot().distance_to(Reed.AISLE)<.10,"Reload in the moving aisle")
 await walk(Reed.EXIT)
 check(h._station()!="ferry_gangway","Cannot leave before arrival")
 skip(run.arrive)
 check(boat.gangway.visible and h._station()=="ferry_gangway","Ramp opens on arrival")
 await walk(Reed.LAB_QUAY+Vector3(.55,.09,0))
 h.store.writable=false
 use()
 check(Line.travelling(w.passage) and boat.gangway.visible,"Save failure retains the cabin")
 h.store.writable=true
 use()
 if not check(h.visit_berth()==6 and h.nearby_pier()==1,"Disembark at the original interchange"):h._finish_exit(1);return
 await approach()
 await walk(Reed.LAB_QUAY+Vector3(.47,.09,0))
 if not board(15):h._finish_exit(1);return
 run=Line.voyage(w.passage)
 # Simulate a traveller still on the longer laboratory plate at departure.
 skip(run.leave+3)
 for step in 8:await physics_frame
 check(foot().x>Reed.SILL.x and h.walker.is_on_floor(),"Retract the ramp safely under a late boarder")
 await walk(Reed.AISLE)
 await walk(Reed.EXIT)
 skip(run.arrive)
 await walk(Reed.QUAY+Vector3(.55,.1,0))
 use()
 check(w.passage.is_empty() and h.visit_berth()==1 and h.nearby_pier()==1,"Home on the garden boards")
 check(w.valid_save(w.snapshot()) and h.flight.berth==1,"Intact private ship and balanced books")
 transfer()
 if not errors:print("PASS: Reed 03, both ramps, moving cabin, seating, roster, save, retry, return and Sella transfer")
 h._finish_exit(int(errors>0))
