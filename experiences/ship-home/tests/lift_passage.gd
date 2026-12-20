# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
## Exercise both real carriages, including trips with no person aboard.
var path
var cabin
var lock

func settle(limit:=170)->void:
 for i in limit:
  if not path.active:return
  await physics_frame
 check(false,"Lift did not unlock")

func phase(t:float)->void:
 for i in 130:
  if not path.active or path.phase>=t:return
  await physics_frame
 check(false,"Unreached phase "+str(t))

func place(gate,offset:=Vector3.ZERO)->void:
 w.position=gate.platform.position+offset+Vector3.UP*.04
 w.velocity=Vector3.ZERO
 await frames(5)

func call_empty(top:bool)->void:
 w.position=cabin.platform.position+Vector3.FORWARD*(cabin.radius+.34)
 w.position.y=(cabin.upper if top else cabin.lower)+.05
 await frames(6)
 var origin:=w.position
 check(h._station()=="lift" and path.call_needed(cabin,w.position),"Call from opposite floor")
 h._interact()
 check(path.active and not h.riding and not w.stationary,"Empty trip leaves caller free")
 await phase(.45)
 check(cabin.barrier.collision_layer==1 and cabin.landing.visible,"Upper landing stays guarded")
 await settle()
 check(origin.distance_to(w.position)<.08 and not path.call_needed(cabin,w.position),"No caller snap")

func observer()->void:
 var b=h.crew.bridge
 var n=b.net
 var old_poses=n.poses
 var old_members=n.members
 var captain:bool=h.crew.captain
 h.crew.captain=true
 n.members={"remote":"Pilot"}
 var at:Vector3=lock.platform.position+Vector3.DOWN*1.44
 # A valid legacy lock packet. No inventory or extra message is required.
 var p=[b.LOCK,at.x,at.y,at.z,0,0.,0.,0,h.flight.berth]
 n.poses={"remote":h.crew.NONE+[p]}
 b.visitors.step(.05)
 check(lock.viewer_peer=="remote" and lock.rail.visible and lock.cuff.visible,"Watch a second rider from the cabin")
 check(absf(lock.plate.global_position.y-at.y+.019)<.01,"The remote car supports the rider")
 check(lock.platform.position.y==lock.parked and not w.stationary and not path.active,"A remote cannot move local physics")
 p[0]=b.SHORE;p[2]=lock.lower
 b.visitors.step(.05)
 check(lock.viewer_peer=="" and lock.plate.position.is_zero_approx() and not lock.rail.visible,"Recover original view on disembarkation")
 var old:=w.position
 w.position=lock.platform.position+Vector3.UP*.05
 h._interact()
 check(not h.riding,"A crew member under the lock is protected even if culled")
 w.position=old
 n.poses=old_poses;n.members=old_members;h.crew.captain=captain

func open_hull()->bool:
 var center:Vector3=lock.head.global_position
 var query:=PhysicsRayQueryParameters3D.create(center-Vector3.UP*.25,center+Vector3.UP*.86,h.Exterior.HULL_COLLISION,[lock.platform.get_rid()])
 if not h.get_world_3d().direct_space_state.intersect_ray(query).is_empty():return false
 # The outer rings alone are insufficient if the keel underneath is capped.
 for part:MeshInstance3D in h.exterior.freighter.find_children("*","MeshInstance3D",true,false):
  if not part.is_visible_in_tree():continue
  var faces:=part.mesh.get_faces()
  for offset in [Vector3.ZERO,Vector3.RIGHT*.63,Vector3.FORWARD*.63]:
   var a:=part.to_local(center+offset-Vector3.UP*.25)
   var b:=part.to_local(center+offset+Vector3.UP*.86)
   for i in range(0,faces.size(),3):
    if Geometry3D.segment_intersects_triangle(a,b,faces[i],faces[i+1],faces[i+2])!=null:return false
 return true

func run()->void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.appearance_changed.disconnect(h._appearance)
 h.avatar_client.disconnect_host()
 h.store.directory="user://test-lifts-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false);h.training.dismiss_intro()
 w=h.walker;path=h.lift_passage;cabin=h.studio.deck_gate;lock=h.studio.dock_gate
 var file:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if file:check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(file)),"pilot"),"Bind the test pilot")
 observer()
 var offset:=Vector3(.22,0,-.09)
 await place(cabin,offset)
 h._interact();h._interact();await phase(.51)
 check(h.riding and w.lift_view and cabin.rail.visible and w.stationary,"One guarded lift ride")
 check((w.position-cabin.platform.position).slide(Vector3.UP).distance_to(offset)<.002,"Safe footing retained")
 check(absf(w.position.y-cabin.platform.position.y)<.024,"Feet travel on the plate")
 await settle()
 check(not w.stationary and not w.lift_view and cabin.closed==1. and cabin.barrier.collision_layer==1,"Lower floor release and upper interlock")
 await call_empty(true)
 await call_empty(false)
 await place(cabin,Vector3.FORWARD*.76)
 h._interact();await phase(.39)
 check(path.active and path.feet.length()<=cabin.radius-.35 and path.feet.length()>.38,"Step off the rim, retain side")
 await settle()
 check(is_zero_approx(cabin.parked) and not cabin.rail.visible and cabin.barrier.collision_layer==0,"Lift aligned and free")
 await place(cabin)
 var blocker=h.art.box(h,cabin.platform.position+Vector3.DOWN*.79,Vector3(.21,.20,.21),h.art.TRIM,true)
 await frames(3);h._interact()
 check(not h.riding and not path.active and w.can_explore(),"Low clearance refuses a trip")
 blocker.queue_free();await frames(3)
 h._interact();await phase(.32)
 blocker=h.art.box(h,cabin.platform.position+Vector3.DOWN*1.96,Vector3(.21,.20,.21),h.art.TRIM,true)
 await settle()
 check(not h.riding and is_zero_approx(cabin.parked),"Late obstruction returns to original floor")
 blocker.queue_free();await frames(3)
 check(h.approach_station("dock_lift"),"Physical access to the dock lift")
 await place(lock,offset)
 var b=h.crew.bridge
 var far=Vector3(lock.platform.position.x,lock.lower,lock.platform.position.z)
 b.visitors._spawn("crew",true)
 b.visitors.actors.crew.root.global_position=far
 h._interact()
 check(not h.riding and not path.active,"A passenger under the lock prevents descent")
 b.visitors._drop("crew")
 blocker=h.art.box(h,far+Vector3.UP*.24,Vector3(.28,.44,.28),h.art.TRIM,true)
 await frames(3);h._interact()
 check(not h.riding and not path.active,"A cargo box blocks the shaft")
 blocker.queue_free();await frames(3)
 w.visual.rotation.y=0.
 h._interact();await phase(.61)
 check(h.riding and h.viewing_exterior and lock.cuff.visible and not h.lift_shutter.visible,"Camera traverses a shared pressure sleeve")
 if w.skeleton:
  var hand=path.support
  check(hand.side!="","Take the reachable handrail")
  if hand.side!="":
   var a=w.pose.point(w.pose.bones["hand."+hand.side])
   var b1=w.pose.point(w.pose.bones["middle.01."+hand.side])
   check(w.skeleton.to_global(a.lerp(b1,.72)).distance_to(lock.platform.position+hand.point)<.03,"Palm against the handrail")
 var height:float=lock.parked
 h._pause(true);await frames(5)
 check(height==lock.parked and path.active,"Pause arrests the lift")
 h._pause(false);tap(JOY_BUTTON_A);await settle()
 check(not h.outside and not h.viewing_exterior and not w.stationary and w.collision_mask==3,"Reverse from mid-shaft without leaving the ship")
 for site in 2:
  h.flight.reset(site)
  if site:h.show_hull("bison")
  w.sight.enabled=bool(site)
  await place(lock,offset)
  if site:check(open_hull(),"Bison has a genuine opening through both hull and collision")
  h._interact();await settle();await frames(4)
  check(h.outside and h.viewing_exterior and h._station()=="dock_lift","Disembark at berth "+str(site))
  check(w.is_on_floor() and absf(w.position.y-lock.parked)<.03 and lock.closed>.99,"Platform levels on real ground")
  check(w.sight.active==bool(site),"Keep camera preference ashore")
  h._interact();await settle();await frames(4)
  check(not h.outside and w.is_on_floor() and not path.active and w.collision_mask==3 and not lock.rail.visible,"Reboard at berth "+str(site))
  check(w.sight.active==bool(site),"Restore camera aboard")
 await place(lock)
 h._interact();await phase(.56)
 h._load_profile("other");await frames(5)
 check(not path.active and not h.riding and not w.stationary and not w.lift_view and not h.viewing_exterior,"Profile change resets car, camera and rider")
 h.queue_free();await process_frame
 print("LIFT PASSAGE: ","PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))
