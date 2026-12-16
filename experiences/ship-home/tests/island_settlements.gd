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
 if flight.quay_desks.size()!=flight.island_depots.size()-1:
  fail("Each district needs a wharf except the existing Bazaar harbour");return
 # Long paths must not pull the centre of a distance-culled batch inland.
 # Physics still works when a whole batch disappears from a nearby camera.
 var piers:Array=flight.find_children("DistrictQuay","Node3D",true,false)
 if piers.size()!=flight.quay_desks.size():
  fail("Wharf geometry missing");return
 for pier in piers:
  var has_path:=false
  for batch:MultiMeshInstance3D in pier.find_children("*","MultiMeshInstance3D",false,false):
   if batch.visibility_range_end==0:
    has_path=true;continue
   # The dummy rendering server returns identity for every instance.
   if DisplayServer.get_name()=="headless":continue
   var limits:=AABB()
   for i in batch.multimesh.instance_count:
    limits=limits.expand(batch.multimesh.get_instance_transform(i).origin)
   if limits.get_center().length()+12.>=batch.visibility_range_end:
    fail("Wharf can disappear at its own counter");return
  if pier.position.z-48.>94. and not has_path:
   fail("Long approach needs a separate set of lights");return
 for berth:int in flight.quay_desks:
  if not flight.island_depots.has(berth) or flight.Regions.BERTH_CONTACT[berth]==flight.Regions.BAZAAR_CONTACT:
   fail("Unexpected wharf at "+str(berth));return
  flight.reset(berth);home.outside=true
  home.walker.global_position=flight.to_global(flight.quay_desks[berth]+Vector3(0,.03-flight.Quay.DESK.y,-.8))
  var clerk=flight.quay_workers[berth]
  clerk.duty(true);clerk.step(1.-clerk.phase)
  var start:Vector3=clerk.person.position
  clerk.step(10.-clerk.phase)
  if start.distance_to(clerk.person.position)<1. or clerk.position.z>4.75:
   fail("Clerk outside the pier or not working at "+str(berth));return
  clerk.duty(false)
  if not home.at_quay() or home._station()!="island_depot":
   fail("Missing wharf prompt at "+str(berth));return
  home._interact()
  if home.computer.page!=home.computer.SERVICES or not "stock" in home.computer.portal.keys:
   fail("Cannot dispatch from wharf "+str(berth));return
  home.computer.close()
  await physics_frame
  var foot:Vector3=flight.to_global(flight.quay_desks[berth]+Vector3(0,-flight.Quay.DESK.y,-.8))
  var floor_hit:=root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.2,foot-Vector3.UP*.2,flight.WALK_LAYER))
  if floor_hit.is_empty() or floor_hit.position.distance_to(foot)>.025:
   fail("Missing walkable deck at "+str(berth));return
  var site:int=flight.Regions.BERTH_CONTACT[berth]
  var world=flight.avionics.world
  if not world.company.office(world,site):continue
  if not flight.workrooms.has(berth):
   fail("Missing leaseable workroom at "+str(berth));return
  var work=flight.workrooms[berth]
  var path=work.parent.get_parent()
  var space=root.world_3d.direct_space_state
  var clearance:=PhysicsShapeQueryParameters3D.new()
  var body:=CapsuleShape3D.new()
  body.radius=.25;body.height=1.30
  clearance.shape=body;clearance.collision_mask=flight.WALK_LAYER;clearance.exclude=[home.walker.get_rid()]
  for step in 26:
   var p:Vector3=path.to_global(Vector3(.25+step*.47,0,-3.48))
   clearance.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.714)
   if not space.intersect_shape(clearance,1).is_empty():
    fail("Blocked approach to workroom at %d / %d"%[berth,step]);return
   var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.37,p-Vector3.UP*.15,flight.WALK_LAYER,[home.walker.get_rid()]))
   if hit.is_empty() or hit.position.distance_to(p)>.035:
    fail("No level access to workroom at %d / %d"%[berth,step]);return
  home.walker.global_position=work.parent.to_global(Vector3(.0,.03,-1.56))
  if home._station()!="workroom" or work.packer or work.pilot:
   fail("Vacant workroom unavailable or staffed at "+str(berth));return
  home._interact()
  if home.computer.page!=home.computer.COMPANY or home.computer.items[0].id!="open/0":
   fail("No direct workroom charter at "+str(berth));return
  home.computer.close()
 for berth:int in flight.station_rooms:
  flight.reset(berth);home.store.berth=berth;home._outside(true)
  var room=flight.station_rooms[berth]
  var bay=room.workbench
  home.walker.global_position=bay.to_global(Vector3(-1,.02,1.55))
  var world=flight.avionics.world
  var site:int=flight.Regions.BERTH_CONTACT[berth]
  var good:int=world.PORTS[site][0]
  var expected:="%d  /  %d"%[world.ports[str(site)].stock[good],world.reserved_exports(site,good)]
  if bay.stock_text.text!=expected or home._station()!="loading_bay" or not bay.worker.visible:
   fail("Workshop does not match local port logistics at "+str(berth));return
  home._interact()
  if home.computer.page not in [home.computer.SHARED_FREIGHT,home.computer.WAREHOUSE]:
   fail("Workshop has no access to stock");return
  home.computer.close()
  home._outside(false)
  if bay.worker.visible:
   fail("Unattended workshop still ticking");return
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
 print("PASS: ",flight.island_depots.size()," depots, ",flight.quay_desks.size()," wharves, ",flight.workrooms.size()," workrooms, local ship dispatch and visiting passenger recall")
 home.queue_free();await process_frame;quit()
