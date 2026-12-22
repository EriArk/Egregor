# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var home
var room
var pc
var world
var errors:Array[String]=[]
const MOVES=["walk_left","walk_right","walk_forward","walk_back"]

func check(ok:bool,msg:String) -> void:
 if not ok:errors.append(msg);push_error(msg)

func press(button:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=button;event.pressed=down;root.push_input(event,true)

func release_stick() -> void:
 for action in MOVES:Input.action_release(action)

func foot() -> Vector2:
 var pos:Vector3=room.to_local(home.walker.global_position)
 return Vector2(pos.x,pos.z)

func follow(stop:String) -> bool:
 press(JOY_BUTTON_BACK)
 if pc.page!=pc.PORT_MAP or not pc.visible:check(false,"Select opens the port map");return false
 var index:int=pc.items.find_custom(func(row):return row.id==stop)
 for n in index:press(JOY_BUTTON_DPAD_DOWN)
 check(pc.items[pc.index].id==stop,"Directory selection for "+stop)
 press(JOY_BUTTON_B)
 var district=room.concourse
 check(not pc.visible and district.destination==stop,"Route selected for "+stop)
 await physics_frame
 var path:PackedVector2Array=district.route(foot(),stop)
 for waypoint:Vector2 in path:
  var frames:=0
  while foot().distance_to(waypoint)>0.26:
   release_stick()
   var stick:=foot().direction_to(waypoint)
   Input.action_press("walk_left" if stick.x<0 else "walk_right",absf(stick.x))
   Input.action_press("walk_forward" if stick.y<0 else "walk_back",absf(stick.y))
   await physics_frame;frames+=1
   if frames>380:
    check(false,"Blocked on the way to %s: %s approaching %s"%[stop,foot(),waypoint]);release_stick();return false
 release_stick();await physics_frame
 check(district.destination=="","Route ends at "+stop)
 return true

func _initialize() -> void:run.call_deferred()

func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://port-walk-"+str(Time.get_ticks_usec());home._load_profile("walker");home._pause(false)
 preload("cargo_fixture.gd").fit(home)
 var f=home.flight;world=f.avionics.world;room=f.station_rooms[0];pc=home.computer
 # Open a shortage at the yard and leave the funded neighbouring shift available.
 world.Service.release_offers(world);world.jobs.clear();world.ports["0"].stock=[0,0,8];world.post_jobs()
 var order:Dictionary=world.jobs["0"]
 var origin:int=order.source;var lot:String=world.Board.freight_id(order)
 # Hold background demand stable while approaching; ships still fly normally.
 for vessel:Dictionary in world.ships.values():vessel.until=world.now+100
 home.studio.set_exit_height(f.GROUND_Y);home._outside(true)
 home.walker.global_position=room.to_global(Vector3(room.concourse.LIFT.x,0.06,room.concourse.LIFT.y));home.walker.yaw=0
 for i in 3:await physics_frame
 if not await follow("departures"):quit(1);return
 check(home._station()=="departures","Lounge counter has a passenger service")
 press(JOY_BUTTON_X);check(pc.visible and pc.items[pc.index].id.begins_with("passenger-"),"Open departures by the lounge benches")
 pc.close()
 if not await follow("port_service"):quit(1);return
 check(home._station()=="port_service","Can reach the shipyard work counter")
 press(JOY_BUTTON_X);check(pc.title.text=="Shipyard production","Open production at the physical workbench")
 press(JOY_BUTTON_B);check(pc.items[pc.index].get("lot","")==lot,"Select the yard's actual supply request")
 press(JOY_BUTTON_B);check(world.cargo_contract()=="0","Reserve real freight")
 pc.close()
 if not await follow("mess"):quit(1);return
 press(JOY_BUTTON_X);check(home.galley.visible and not home.galley.field_only,"Use the canteen kitchen on site");home.galley.close()
 if not await follow("loading_bay"):quit(1);return
 press(JOY_BUTTON_X);check(pc.page==pc.WAREHOUSE and pc.items.any(func(row):return row.get("lot","")==lot),"Warehouse recognises the same booking")
 pc.close()
 var inbound:Dictionary=world.Service.departure(15,world.now)
 check(inbound.dest==0,"Scheduled return reaches Lantern")
 world.ports["0"].stock=[8,0,8]
 check(world.Service.board(world,15,inbound.id),"Fund crew passage")
 check(world.Service.arrive(world,0)!="","Passengers disembark")
 room.sync_teams(world,true);var actor:Node3D=room.crew_groups.working.get_child(0)
 room.staff_round(world.now+0.5);var start:Vector3=actor.position
 room.staff_round(world.now+10.0);var corridor:Vector3=actor.position
 room.staff_round(world.now+30.0)
 check(start.z<15 and corridor.x<0 and actor.position.x< -8 and actor.position.z>20 and actor.get_meta("traveller")==inbound.id+"/0","Same crew walks to the workshop")
 room.staff_round(world.now+250);check(actor.position.z>26,"Worker takes their scheduled canteen break")
 room.staff_round(world.now+310);check(actor.position.is_equal_approx(actor.get_meta("post")),"Worker returns to their own post")
 if not await follow("berth"):quit(1);return
 check(home._station()=="dock_lift","Walking route returns to the ship lift")
 press(JOY_BUTTON_X);check(home.riding,"Board the return lift")
 for i in 135:await physics_frame
 check(not home.outside and not home.riding,"Return to the lower deck")
 pc.open_deck_station("freight-pallet");press(JOY_BUTTON_B)
 check(f.avionics.target==origin,"Reservation can be continued on the ship")
 if errors.is_empty():print("PASS: walked from lift through airlock, lounge, workshop, canteen, warehouse and back; pad menus, supplier booking and arriving work crew.")
 quit(0 if errors.is_empty() else 1)
