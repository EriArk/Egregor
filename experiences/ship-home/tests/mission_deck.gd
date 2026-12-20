# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var failures:Array[String]=[]
func check(valid:bool,message:String) -> void:
 if not valid:failures.append(message);push_error(message)
func press(button:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=button;event.pressed=down;root.push_input(event,true)
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://bay-test-"+str(Time.get_ticks_usec())
 home._load_profile("captain");home._pause(false)
 preload("cargo_fixture.gd").fit(home)
 var avionics=home.flight.avionics
 var world=avionics.world
 var deck=home.studio.mission_deck
 var offset:=Vector3(0,0,0.42)
 for station:String in ["buggy-bay","fighter-bay","reserve-bay","guest-seats"]:
  var target:Vector3=deck.manifest_point(deck.saloon.global_position) if station=="guest-seats" else home.studio.service.targets[station]
  var approach:=target+offset
  if station=="guest-seats":approach=deck.saloon.to_global(Vector3(-1.26,0,0))
  home.walker.position=Vector3(approach.x,0.12 if station=="guest-seats" else home.Art.LOWER_Y+0.12,approach.z)
  for frame in 12:await physics_frame
  check(home.walker.is_on_floor() and home._station()==station,"Walkable approach to "+station)
  press(JOY_BUTTON_X)
  if station=="reserve-bay":
   check(not home.computer.visible and home.message!="","Spare berth uses an in-world notice")
  else:
   check(home.computer.visible and home.computer.access.device==station and not home.computer.sheet.visible,"Local "+station+" from controller")
   press(JOY_BUTTON_A)
 for i in deck.SEATS:
  var seat:Node3D=deck.seats[i]
  var opposite:Node3D=deck.seats[i-i%4+3-i%4]
  check(seat.global_position.y==0 and seat.global_basis.z.dot(seat.global_position.direction_to(opposite.global_position))>0.99,"Facing pair on upper deck")
 home.walker.position=deck.saloon.to_global(Vector3(-1.24,0.08,-0.75))
 for frame in 12:await physics_frame
 check(home._station()=="rest","Free bench reachable from aisle")
 press(JOY_BUTTON_X)
 check(home.leisure!=null and home.walker.stationary,"Sit at table")
 home._end_leisure()
 var occupied_key:=""
 for key:String in world.jobs:
  if world.load_freight(key,world.jobs[key].source):occupied_key=key;break
 check(occupied_key!="" and home.store.save(home.rows) and home.studio.service.consignment.visible,"Compressed cargo reflects actual freight")
 for core in ["shift-core","shield-core"]:
  check(home.approach_station(core) and home._station()==core,"Clear service aisle with loaded freight: "+core)
 check(world.embark_party("transfer","Station crew",3),"Board party")
 check(not world.embark_party("transfer","Station crew",1) and not world.embark_party("overflow","Overbooked",6),"Forbid duplicated or excess seats")
 home.store.save(home.rows);home._load_profile("captain");home._pause(false)
 world=avionics.world
 check(world.passengers()==3 and deck.occupied[3].visible and not deck.occupied[2].visible,"Seat occupancy survives reload")
 home.walker.position=deck.saloon.to_global(Vector3(-1.24,0.08,-0.75))
 check(home._rest_place(0.60)==null,"Occupied aisle seat cannot be used")
 home.walker.position.y=home.Art.LOWER_Y+0.08
 check(home._station()!="guest-seats","No upper-deck prompt through the floor")
 check(world.embark_party("second","Researchers",5) and world.passengers()==8,"Both compartments board")
 home.store.save(home.rows)
 check(deck.occupied[7].visible and not world.embark_party("extra","Overbooked",1),"Final berth reserved")
 world.rescue_story="answered";avionics.select(avionics.Rescue.POD)
 check(avionics.blocker("board")=="Two free passenger seats required","Rescue honours other parties")
 check(world.disembark_party("second"),"Free second party")
 check(world.disembark_party("transfer") and not world.disembark_party("transfer"),"Release only matching party")
 var legacy:Dictionary=world.snapshot();legacy.erase("guest_parties");legacy.rescue_story="aboard"
 check(world.valid_save(legacy),"Old rescue accepted");world.restore(legacy)
 check(world.passengers()==2 and world.manifest()==occupied_key,"Existing rescue and cargo carried forward")
 check(not world.embark_party("extra","Tourists",7),"Rescue crew retain seats")
 world.unload_freight(occupied_key,world.jobs[occupied_key].dest);home.store.save(home.rows)
 check(not home.studio.service.consignment.visible,"Compressed cargo clears after unload")
 if failures.is_empty():print("PASS: operational deck, walkable approaches, gamepad inspection, hold, passenger capacity and legacy rescue.")
 quit(0 if failures.is_empty() else 1)
