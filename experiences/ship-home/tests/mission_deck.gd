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
 var avionics=home.flight.avionics
 var world=avionics.world
 var deck=home.studio.mission_deck
 var offset:=Vector3(0,0,0.42)
 for station:String in ["buggy-bay","fighter-bay","reserve-bay","freight-pallet","guest-seats"]:
  var target:Vector3=home.studio.service.targets[station]
  var approach:=target+offset
  if station=="guest-seats":approach=target-offset
  if station=="freight-pallet":approach=target+Vector3.RIGHT*0.40
  home.walker.position=Vector3(approach.x,home.Art.LOWER_Y+0.12,approach.z)
  for frame in 12:await physics_frame
  check(home.walker.is_on_floor() and home._station()==station,"Walkable approach to "+station)
  press(JOY_BUTTON_B)
  var id:String="hangar" if station in deck.BAY_LABELS else station
  check(home.computer.visible and home.computer.items[home.computer.index].id==id,"Open "+station+" from controller")
  press(JOY_BUTTON_A)
 var occupied_key:=""
 for key:String in world.jobs:
  if world.load_freight(key,world.jobs[key].source):occupied_key=key;break
 check(occupied_key!="" and home.store.save(home.rows) and deck.cases.visible,"Pallet reflects actual freight")
 check(world.embark_party("transfer","Station crew",3),"Board party")
 check(not world.embark_party("transfer","Station crew",1) and not world.embark_party("overflow","Overbooked",2),"Forbid duplicated or excess seats")
 home.store.save(home.rows);home._load_profile("captain");home._pause(false)
 world=avionics.world
 check(world.passengers()==3 and deck.occupied[2].visible and not deck.occupied[3].visible,"Seat occupancy survives reload")
 world.rescue_story="answered";avionics.select(avionics.Rescue.POD)
 check(avionics.blocker("board")=="Two free passenger seats required","Rescue honours other parties")
 check(world.disembark_party("transfer") and not world.disembark_party("transfer"),"Release only matching party")
 var legacy:Dictionary=world.snapshot();legacy.erase("guest_parties");legacy.rescue_story="aboard"
 check(world.valid_save(legacy),"Old rescue accepted");world.restore(legacy)
 check(world.passengers()==2 and world.manifest()==occupied_key,"Existing rescue and cargo carried forward")
 check(not world.embark_party("extra","Tourists",3),"Rescue crew retain seats")
 world.unload_freight(occupied_key,world.jobs[occupied_key].dest);home.store.save(home.rows)
 check(not deck.cases.visible,"Pallet clears after unload")
 if failures.is_empty():print("PASS: operational deck, walkable approaches, gamepad inspection, hold, passenger capacity and legacy rescue.")
 quit(0 if failures.is_empty() else 1)
