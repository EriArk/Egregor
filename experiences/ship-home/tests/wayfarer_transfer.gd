# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
## Probe the installed scenery and the actual moving doors. The intercept
## is sampled in both directions because the fighter turns below deck.
const Track=preload("res://scripts/wayfarer_track.gd")
const Fleet=preload("res://scripts/fleet.gd")

func _portals() -> void:
 var rig=h.bay.rig
 var query:=PhysicsShapeQueryParameters3D.new()
 var space:PhysicsDirectSpaceState3D=h.get_world_3d().direct_space_state
 query.collision_mask=h.flight.WALK_LAYER|h.Exterior.HULL_COLLISION
 query.shape=preload("res://assets/wayfarer_engine/_kite.res").create_convex_shape(true,true)
 rig.reserve(false)
 var strikes:=0
 for inbound in [false,true]:
  for step in range(248,579):
   var t:=step*.01
   rig.outer(t,inbound,h.flight.GROUND_Y)
   query.transform=Track.plane(t,inbound)*Transform3D(Basis(Vector3.UP,PI),Vector3(0,-.82,0))
   if not space.intersect_shape(query,1).is_empty():strikes+=1
 rig.reset(true)
 check(strikes==0,"Kite clears the sill, moving doors, hull and pier in 662 poses (%d hits)"%strikes)
 # Measure the swept pallet, not just the path of its centre.
 var clearance:=INF
 for road in [true,false]:
  rig.reserve(road)
  for returning in [false,true]:
   for sample in range(155,248):
    rig.lower(sample*.01,returning)
    var plate:Node3D=rig.slides[rig.index]
    var axis:Vector2=h.studio.EXIT_CENTER
    var local:=plate.to_local(Vector3(axis.x,plate.global_position.y,axis.y))
    var edge:=(Vector2(local.x,local.z).abs()-Vector2(1.34,1.51)).max(Vector2.ZERO)
    clearance=minf(clearance,edge.length())
  rig.reset(true)
 check(clearance>.823,"Pallet passes the exit lift, including its sleeve")
 print("Minimum lift clearance outside the sleeve ",snappedf(clearance-.823,.001)," m")

func _obstacles() -> void:
 var bay=h.bay
 var crew=h.crew.bridge.visitors
 var dummy:=Node3D.new()
 h.add_child(dummy)
 dummy.global_position=bay.rig.frames[1].global_position
 crew.actors[-47]={"shore":false,"root":dummy}
 check(bay.check(false)==bay.OBSTRUCTED,"Cannot drop the deck under a visitor")
 crew.actors.erase(-47);dummy.free()
 var box:=BoxShape3D.new();box.size=Vector3.ONE
 var obstacle:=StaticBody3D.new()
 var collision:=CollisionShape3D.new()
 collision.shape=box;obstacle.add_child(collision)
 obstacle.collision_layer=h.flight.WALK_LAYER
 obstacle.position=Track.plane(4.5,false).origin
 h.add_child(obstacle)
 await frames(2)
 check(bay.check(false)==bay.SKY,"Detect an obstacle beyond the sill before opening")
 obstacle.free()
 await frames(2)

func _close(label:String) -> void:
 var bay=h.bay
 var hull=h.exterior.wayfarer
 check(not bay.active and not bay.view.current and not bay.rig.trolley.visible and not bay.rig.shaft.visible,label+" releases the camera and guide")
 check(hull.last_inner==0. and hull.last_setting.x==0. and hull.last_setting.y==0. and bay.rig.aperture==0. and bay.rig.fence.collision_layer==0,label+" seals both doors and clears the guard")
 check(not h.fighter.active and not h.flight.avionics.plant.deployed and h.studio.mission_deck.parked_fighter.visible,label+" seats the fighter")

func _launch() -> bool:
 check(h.approach_station("fighter-bay"),"Reach the panel")
 await frames(3)
 var reason:String=h.fighter.deploy()
 check(reason=="" and h.bay.active,"Arm the loader "+reason)
 return h.bay.active

func _ops() -> void:
 var bay=h.bay
 if not await _launch():return
 check(bay.check(true)==bay.BUSY,"One common pressure lock")
 await frames(42)
 var at:float=bay.clock
 h._pause(true);await frames(3)
 check(bay.clock==at and bay.rig.aperture>.98,"Pause freezes the open well")
 h._pause(false)
 tap(JOY_BUTTON_B);await frames(56)
 _close("Early recall")
 if not await _launch():return
 # Standalone uses the rebindable helm brake. In Ship Home the
 # keyboard fallback is Tab. Exercise the actual routed press and release.
 var brake:int=h.desktop_input.slots[1][13] if h.desktop_input else KEY_TAB
 for down in [true,false]:
  var event:=InputEventKey.new()
  event.physical_keycode=brake;event.pressed=down
  Input.parse_input_event(event);Input.flush_buffered_events()
 await frames(2)
 check(not bay.active and h.fighter.camera.current and h.fighter.active,"Keyboard skip returns control")
 h.fighter.returning=true
 await frames(8)
 check(bay.active and bay.turn_on_entry,"Reacquire the guide facing inboard")
 var original:=w.global_position
 w.global_position=bay.rig.frames[1].global_position
 bay.skip=true
 await frames(2)
 check(bay.waiting and bay.actions()[0][1]==bay.text(bay.OBSTRUCTED),"Pilot sees the reason instead of an unavailable skip")
 check(bay.waiting and not bay.rig.shaft.visible and bay.rig.aperture==0.,"Hold with doors sealed until the cradle is clear")
 w.global_position=original
 await frames(3)
 check(not bay.waiting and bay.rig.shaft.visible,"Resume after clearing the landing")
 tap(JOY_BUTTON_B);await frames(3)
 _close("Skip recovery")
 if not await _launch():return
 tap(JOY_BUTTON_RIGHT_SHOULDER);await frames(3)
 check(not bay.active and h.fighter.active,"Brake button matches launch hint")
 h.fighter.finish(false)
 if not await _launch():return
 await frames(45)
 h._load_profile("other-pilot");h._pause(false);h.training.dismiss_intro()
 await frames(4)
 _close("Profile change")
 h.show_hull(Fleet.INDUSTRIAL)
 check(h.approach_station("fighter-bay"),"Reach the original cradle")
 await frames(3)
 check(h.fighter.deploy()=="" and not bay.active and h.fighter.camera.current,"Bison keeps its original launch")
 h.fighter.finish(false)
 h.show_hull(h.store.model)
 _close("Hull change")

func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://guide-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false);h.training.dismiss_intro()
 w=h.walker
 var f=h.flight
 var islands:=0
 for site in f.BERTHS.size():
  f.reset(site);h.store.berth=site
  await frames(4)
  check(Track.clear_sky(h),"Departure and intercept clear at berth "+str(site))
  if f.Regions.ISLANDS.has(f.Regions.BERTH_CONTACT[site]):
   check(h.bay.road.plot(h),"Road and driver's clearance at berth "+str(site))
   islands+=1
 f.reset(0);h.store.berth=0
 await frames(6)
 _portals()
 await _obstacles()
 await _ops()
 if errors.is_empty():print("PASS: two-way carrier guide, 662 poses, ",f.BERTHS.size()," berths, ",islands," islands, obstruction, pause, recall and switching")
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
