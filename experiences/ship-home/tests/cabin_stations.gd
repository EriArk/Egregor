# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]

func check(ok:bool,reason:String) -> void:
 if not ok:errors.append(reason);push_error(reason)

func pad(index:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=index;event.pressed=down
  root.push_input(event,true)

func capture(name:String) -> void:
 var destination:=OS.get_environment("SHIP_CAPTURE_DIR")
 if destination.is_empty():return
 for frame in 12:await physics_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(destination.path_join(name+".png"))==OK,"Capture "+name)

func _initialize() -> void:run.call_deferred()

func run() -> void:
 var ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost)
 ship.avatar_client.disconnect_host()
 ship.store.directory="user://cabin-test";ship._load_profile("pilot");ship._pause(false)
 preload("cargo_fixture.gd").fit(ship)
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():
  check(ship.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"Install SDK rig")
 for i in 5:await physics_frame
 for id in ["computer","radio-scanner","workbench","refinery","pilot"]:
  check(ship.approach_station(id) and ship._station()==id,"Reach "+id)
  check(ship.walker.can_stand(ship.walker.position),"Clear footing at "+id)
 # Walk each aisle continuously. The starboard end gained a real
 # charging cradle after this station test was introduced.
 check(not ship.walker.can_stand(Vector3(1.44,.08,-1.54)),"Keep the protruding cradle solid")
 for side in [-1,1]:
  for i in 39:
   var z:float=-.52-.05*i
   var around:=.39*smoothstep(-.52,-1.08,z)*smoothstep(-2.42,-1.98,z) if side==1 else 0.
   var step:=Vector3(side*1.44+around,.08,z)
   check(ship.walker.safe_deck(step),"Pass the console at "+str(step))
 check(ship.approach_station("computer"),"Return to computer")
 pad(JOY_BUTTON_BACK)
 ship.quick.destinations.computer.grab_focus()
 pad(JOY_BUTTON_DPAD_UP)
 check(ship.quick.selected=="radio-scanner","Signal scanner above the computer in Stations")
 pad(JOY_BUTTON_B)
 check(ship._station()=="radio-scanner" and ship.computer.receiver.scanning(),"Quick route opens the physical scanner")
 pad(JOY_BUTTON_A)
 check(not ship.computer.visible and ship.walker.walking,"Back to deck without passing through the computer")
 var ordered=["pilot","wardrobe","computer","workbench","refinery","tank","cargo","trophies","galley","decorate","switchboard","fuel-loop"]
 for id in ordered:
  pad(JOY_BUTTON_BACK)
  check(ship.quick.visible and not ship.walker.walking,"Open chooser for "+id)
  if id=="pilot":await capture("stations")
  var tile:Button=ship.quick.destinations[id]
  tile.grab_focus();pad(JOY_BUTTON_B)
  check(not ship.quick.visible,"Confirm closes chooser")
  match id:
   "pilot":
    check(ship.walker.seated,"Reach helm");ship._leave_pilot()
    await preload("helm_wait.gd").settle(ship.walker)
   "wardrobe":
    check(ship.fitting.active,"Enter wardrobe");ship.fitting.finish()
   "switchboard","fuel-loop":
    check(ship.computer.engineering.visible and ship.computer.engineering.station==id and ship._station()==id,"Inspect "+id)
    pad(JOY_BUTTON_A)
   "computer","cargo":
    check(ship.computer.visible and ship._station()==id,"Open "+id);ship.computer.close()
   "workbench","refinery":
    check(ship.fabricator.visible and ship._station()==id,"Open "+id);ship.fabricator.close()
   "tank":
    check(ship.fishing.phase==ship.fishing.Phase.AQUARIUM,"Open aquarium");ship.fishing.close()
   "trophies":
    check(ship._station()==id and ship.computer.visible and ship.computer.gallery.visible,"Reach trophy case and view collection")
    ship.computer.close()
   "galley":check(ship.galley.visible and ship._station()==id,"Open kitchen");ship.galley.close()
   "decorate":check(ship.editing,"Enter decoration");ship._edit(false)
  await physics_frame
 if ship.walker.motion:
  check(ship.approach_station("computer"),"Reach computer on foot")
  for i in 14:await physics_frame
  pad(JOY_BUTTON_X)
  check(ship.pressing=="computer" and not ship.computer.visible,"Manual activation starts a reach")
  pad(JOY_BUTTON_X)
  for i in 6:await physics_frame
  check(not ship.computer.visible and ship.walker.motion.gesturing(),"No duplicate dispatch")
  for i in 12:await physics_frame
  check(ship.computer.visible and ship.pressing.is_empty(),"Contact opens the terminal")
  ship.computer.close()
  for i in 6:await physics_frame
  pad(JOY_BUTTON_X)
  Input.action_press("walk_back")
  for i in 16:await physics_frame
  Input.action_release("walk_back")
  check(ship.pressing.is_empty() and not ship.computer.visible,"Moving cancels the pending press")
 var places:=0
 for place:Node3D in get_nodes_in_group("ship_rest"):
  # The ferry has its own saloon in the same scene tree.
  if not ship.cabin.is_ancestor_of(place):continue
  places+=1
  ship.walker.position=place.to_global(place.get_meta("approach"))+Vector3.UP*0.08
  check(ship._station()=="rest","Reach "+str(place.get_meta("rest")))
  var approach:Vector3=ship.walker.position
  if place.get_meta("rest")=="bed":
   ship.walker.vitals.health=20;ship.walker.vitals.energy=0;ship.walker.vitals.mana=0;ship.walker.vitals.shield=0
  pad(JOY_BUTTON_X);check(ship.leisure==place and not ship.walker.seated,"Rest on "+str(place.get_meta("rest")))
  if place.get_meta("rest")=="bed":
   var v=ship.walker.vitals
   ship.walker.recover_in_bed(20)
   check(is_equal_approx(v.health,60.) and is_equal_approx(v.shield,25.),"Halfway after 20 seconds")
   ship.walker.walking=false;ship.walker.recover_in_bed(20)
   check(is_equal_approx(v.health,60.),"Paused rest")
   ship.walker.walking=true;ship.walker.recover_in_bed(20)
   check(v.health==v.max_health and v.shield==v.max_shield and v.energy==v.max_energy and v.mana==v.max_mana,"Recover suit after 40 seconds")
  if ship.walker.motion:
   check(ship.walker.transfer.active,"Begin rest transition")
   ship.walker._move_to_anchor(.32)
   check(ship.walker.transfer.active and ship.walker.visual.transform!=ship.walker.transfer.goal,"Intermediate pose")
   ship.walker._move_to_anchor(.55)
   check(not ship.walker.transfer.active,"Reach fitted pose")
  if ship.walker.motion and place.has_meta("seat_edge"):
   var rig:Skeleton3D=ship.walker.skeleton
   var forward:Vector3=ship.walker.visual.global_basis.z.normalized()
   for side in ["L","R"]:
    var knee:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("shin."+side)).origin)
    check((knee-place.global_position).dot(forward)>=place.get_meta("seat_edge"),"Knee clears the cushion")
  pad(JOY_BUTTON_BACK);check(not ship.quick.visible,"No travel from leisure pose")
  pad(JOY_BUTTON_X);check(ship.leisure==null and ship.walker.position==approach,"Stand at original approach")
  if ship.walker.motion:
   check(ship.walker.transfer.active,"Exit is animated")
   ship.walker._move_to_anchor(.7)
   check(not ship.walker.transfer.active and ship.walker.motion.current=="Idle","Stand at rest")
 check(places==6,"Bed, armchair and four aisle seats")
 var pilot=ship.walker
 pilot.position=Vector3(0,0.08,-2.4);pad(JOY_BUTTON_X)
 check(pilot.helm_transfer.active and not pilot.seated,"The hands approach the grips before taking control")
 await preload("helm_wait.gd").settle(pilot)
 check(pilot.seated,"Board at the helm with the on-foot action")
 if pilot.motion:
  check(pilot.helm_reach==1.,"Hands settle on controls")
  for side in ["L","R"]:
   var palm=pilot.pose.point(pilot.pose.bones["hand."+side]).lerp(pilot.pose.point(pilot.pose.bones["middle.01."+side]),.76)
   var grip=ship.art.left_grip if side=="L" else ship.art.right_grip
   check(pilot.skeleton.to_global(palm).distance_to(grip.global_position)<.016,"Palm reaches handle")
 var a=ship.flight.avionics
 ship.flight.mode=ship.flight.Mode.FLYING
 ship.flight.location=a.ORIGINS[a.sector]+Vector3(0,300,2500);ship.flight.local_air=0
 a.clear_course();a.reply_time=0
 ship.flight.guidance.simple=true
 check(ship.instruments.next_action().ends_with("Autopilot"),"Assisted glass offers autopilot")
 ship.flight.guidance.simple=false
 check(ship.instruments.next_action().ends_with("Engage cruise"),"Glass offers cruise before first press")
 await capture("cruise-ready")
 a.plot();a.reply_time=0
 ship.flight.attitude=Basis(Vector3.UP,PI)
 check(ship.instruments.next_action().contains("Align"),"Glass explains blocked jump")
 await capture("jump-alignment")
 ship.flight.attitude=Basis.IDENTITY
 check(ship.instruments.next_action().contains("Jump"),"Aligned jump has a shortcut")
 await capture("jump-ready")
 a.clear_course()
 a.deployed=true;a.enabled[4]=false;a.fuel=0
 check(a.drive_blockers("cruise").size()==3,"Report simultaneous cruise interlocks")
 a.toggle_cruise();check(not a.cruise and a.reply==a.blocker("cruise"),"Display and execution share interlocks")
 a.jump();check(a.charge==0 and a.reply==a.blocker("jump"),"Unplotted jump rejected")
 ship.queue_free();await process_frame
 print("CABIN STATIONS: ","PASSED" if errors.is_empty() else str(errors));quit(int(not errors.is_empty()))
