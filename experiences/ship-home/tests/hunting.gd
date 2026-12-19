# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok:errors.append(why);push_error(why)
func press(key:=JOY_BUTTON_X) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=key;event.pressed=down;root.push_input(event,true)
func frames(n:int) -> void:
 for i in n:await physics_frame
func physical_button(key:int,down:bool) -> void:
 var event:=InputEventJoypadButton.new();event.button_index=key;event.pressed=down
 Input.parse_input_event(event);Input.flush_buffered_events()
func trigger(value:float,axis:=JOY_AXIS_TRIGGER_RIGHT) -> void:
 var e:=InputEventJoypadMotion.new();e.axis=axis;e.axis_value=value;root.push_input(e,true)
func pick_slot(home,index:int) -> void:
 # Hold the wheel, push the left stick towards an entry, then release.
 physical_button(JOY_BUTTON_DPAD_DOWN,true)
 var offset=Vector2.UP.rotated(index*TAU/home.foot.choices.size())
 for pair in [["left",-offset.x],["right",offset.x],["forward",-offset.y],["back",offset.y]]:
  if pair[1]<=0:continue
  for name in ["walk_","walk_key_"]:Input.action_press(name+pair[0],pair[1])
 await frames(3)
 physical_button(JOY_BUTTON_DPAD_DOWN,false)
 for suffix in ["left","right","forward","back"]:
  for name in ["walk_","walk_key_"]:Input.action_release(name+suffix)
 check(home.kit.slot==index,"Gear wheel selects slot %d"%index)

func face(w:ShipWalker,point:Vector3) -> void:
 var axis:=w.pivot.global_position.direction_to(point).cross(Vector3.UP).normalized()
 var direction:=w.pivot.global_position.direction_to(point-axis*w.camera.h_offset)
 w.yaw=atan2(-direction.x,-direction.z);w.pitch=asin(direction.y)
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 var client=home.avatar_client
 client.unavailable.disconnect(home._identity_lost);client.disconnect_host()
 home.store.directory="user://hunt-"+str(Time.get_ticks_usec());home._load_profile("tracker")
 home._pause(false);home.flight.reset(1);home._outside(true)
 var hare=home.hare
 var walker=home.walker
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":check(walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"Load SDK character")
 walker.global_position=hare.to_global(Vector3(-5,0.04,6))
 for frame in 8:await physics_frame
 var start_height:float=walker.position.y
 physical_button(JOY_BUTTON_A,true);await frames(3);physical_button(JOY_BUTTON_A,false)
 check(walker.position.y>start_height+0.08 and not home.paused,"South jumps in the field")
 await frames(45)
 physical_button(JOY_BUTTON_LEFT_SHOULDER,true);await frames(4)
 check(walker.motor.crouched and home.kit.slot==0,"Left bumper crouches without interacting")
 physical_button(JOY_BUTTON_LEFT_SHOULDER,false);await frames(6)
 var first=hare.tracks.values()[0]
 var destination:Vector3=first.global_position
 var direction:Vector3=destination-walker.global_position
 walker.yaw=atan2(-direction.x,-direction.z)
 Input.action_press("walk_forward")
 for frame in 160:
  if walker.global_position.distance_to(destination)<1.05:break
  await physics_frame
 Input.action_release("walk_forward");await frames(8)
 check(walker.is_on_floor() and home._station()=="hare_tracks","Reach paired prints on foot")
 press()
 check(home.kit.slot==1,"Interact at prints equips scanner")
 walker.global_position=destination+Vector3(0,0.4,-3.4)
 await frames(32);face(walker,destination+Vector3.UP*0.05);await frames(8)
 check(home.kit.locked==first.key,"Aim at paired prints")
 trigger(1);await frames(38);trigger(0)
 check(first.identified and "Reedhare" in home.kit.readout.text,"Quick scan identifies species")
 check(home.store.hare_note=="" and home.store.field_scans.keys()==["reedhare-prints"] and home.store.hunts.is_empty(),"Tracks document signs without recording a live sighting")
 var clue_key:String=first.key
 var stamp:float=first.stamp
 first.stamp=hare.elapsed-55
 check("Old" in hare.track_reading(first,walker.camera),"Scanner distinguishes old prints")
 first.stamp=stamp
 var start:Vector3=hare.foot
 hare.resting=0
 for i in 12:hare.tick(0.1)
 check(hare.state==hare.State.FORAGE and start.distance_to(hare.foot)>0.5,"Grazer moves between feeding sites")
 for i in 200:
  if hare.state==hare.State.GRAZE:break
  hare.tick(0.1)
 check(hare.state==hare.State.GRAZE and start.distance_to(hare.foot)>4,"Arrives at next feeding site")
 var flee_start:Vector3=hare.foot
 walker.global_position=hare.target();walker.velocity=Vector3.RIGHT*3
 hare.tick(0.1)
 check(hare.state==hare.State.FLEE,"Fast approach startles animal")
 walker.velocity=Vector3.ZERO
 for i in 100:
  if hare.state==hare.State.SHELTER:break
  hare.tick(0.1)
 check(hare.state==hare.State.SHELTER and hare.foot in hare.COVER,"Flees to reed cover")
 var fresh=hare.tracks.values().back()
 var reading:String=hare.track_reading(fresh,walker.camera)
 check("Fresh" in reading and fresh.heading.dot((hare.goal-flee_start).normalized())>0.6,"Fresh trail leads into shelter")
 walker.global_position=hare.target()
 home.kit.select_slot(0)
 check(home._station()=="hare_observe","Quiet approach")
 press();check(walker.equipment.definition==home.kit.Scanner and home.store.hare_note=="","Equip scanner · no instant record")
 check(walker.equipment._attachment!=null and walker.equipment._attachment.get_child_count()==1,"Scanner model attached to hand")
 walker.global_position=hare.target()+Vector3(0,0.35,-3.4)
 await frames(36);face(walker,hare.target());await frames(12)
 check(home.kit.locked==hare.SKU,"Scanner acquires animal")
 trigger(1,JOY_AXIS_TRIGGER_LEFT);await frames(18)
 check(walker.field_aiming and walker.camera.fov<53,"Left trigger aims over shoulder")
 trigger(1);await frames(24);check(home.kit.progress>0,"Hold trigger to scan")
 var shot:=OS.get_environment("SHIP_SCANNER_SHOT")
 if shot!="":
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(shot)==OK,"Capture quick slots and scanner")

 walker.yaw+=PI;await frames(4)
 check(home.kit.progress==0 and home.store.hare_note=="","Aim loss resets progress")
 trigger(0);face(walker,hare.target());await frames(6)
 trigger(1);await frames(112);trigger(0)
 check(home.store.hare_note=="seen" and home.store.hunts.is_empty(),"Completed scan enters journal")
 trigger(0,JOY_AXIS_TRIGGER_LEFT);press(JOY_BUTTON_Y);check(walker.equipment.definition==home.kit.Pulse,"North button draws sidearm")
 press(JOY_BUTTON_Y);check(walker.equipment.definition==home.kit.Prism,"North cycles to Prism")
 press(JOY_BUTTON_Y);check(walker.equipment.definition==home.kit.Wand,"North cycles from Prism to wand")
 press(JOY_BUTTON_Y);check(walker.equipment.definition==home.kit.Scanner,"North button returns to scanner")
 press(JOY_BUTTON_DPAD_RIGHT);check(home.foot.ability==1 and home.kit.slot==1,"Power selection preserves scanner")
 await pick_slot(home,2);check(walker.equipment.definition==home.kit.Rod,"Rod replaces scanner")
 await pick_slot(home,3);check(walker.equipment.definition==home.kit.Pulse,"Weapon replaces rod")
 trigger(1);await frames(3);trigger(0);check(hare.state==hare.State.FLEE,"Pulse startles nearby wildlife")
 physical_button(JOY_BUTTON_Y,true);await frames(28);physical_button(JOY_BUTTON_Y,false);check(walker.equipment.definition==null,"Stow weapon")
 for i in 350:
  if hare.state==hare.State.SHELTER:break
  await physics_frame
 walker.global_position=hare.target()

 press()
 var today:int=home.garden.today()
 check(not hare.tracks.has(clue_key),"Harvest clears the local trail")
 check(home.store.hunts.get("reedhare",{}).get("days",[])==[today],"Durable pending meat and hide")
 home.store.load_home("tracker");hare.set_site(1)
 check(hare.prompt()=="" and not hare.trail.visible,"Daily limit after reload")
 home.flight.reset(home.flight.lab.SITE);home._outside(true);home.survey.open();home.survey.activate()
 check(home.store.hare_note=="filed","Submit sighting to biologist")
 home.survey.close();home._outside(false)
 home.computer.open();home.computer.select_page(home.computer.JOURNAL)
 var library=preload("res://scripts/seeker_index.gd").new()
 library.compile(home)
 check(library.facts.has("reedhare") and not home.computer.items.any(func(row):return row.id=="hare-note"),"Filed report stays in bestiary and leaves work queue")
 var player:="12345678-1111-4222-9333-123456789012"
 client.supported=true;client.profile_id="tracker";client.inventory_profile="tracker"
 client.inventory={"player_id":player,"hunting":true}
 home.sync_samples()
 check(client.pending.get(str(client.serial),{}).get("sample",[])==["tracker","reedhare",today,player],"Bound inventory delivery")
 home.sample_sent(["tracker","reedhare",today,player],player,"")
 check(home.store.hunts.reedhare.days.is_empty(),"Receipt drains queue")
 home.computer.close()
 for site in [1,3]:
  home.flight.reset(site);home._outside(true)
  var sample=home.garden if site==1 else home.mine
  var target:Vector3=sample.global_position+Vector3.UP*0.6
  walker.global_position=target+Vector3(0,0.25,-3.5);await frames(40)
  await pick_slot(home,1);face(walker,target);await frames(8)
  trigger(1);await frames(115);trigger(0)
  var sku:="sunbell" if site==1 else "bauxite"
  check(home.store.field_scans.has(sku),"Scan field resource at site "+str(site))
  check(home.store.scan_ports.get(sku)==home.store.BERTH_KEYS[site],"Scan saves the actual shore")
  if site==3:
   home.computer.portable=true;home.computer.open(home.computer.JOURNAL,0)
   check(home.computer.action.text=="Show on scanner","Use a local guide instead of a flight course")
   press(JOY_BUTTON_B);await frames(4)
   check(home.kit.guided_sample==sku and home.kit.current_mark.is_finite(),"Scanner follows the selected vein")
   home.kit.stow();check(home.kit.guided_sample=="","Stowing clears local guidance")
 home.flight.reset(6);home._outside(true)
 var lab=home.flight.lab
 var fish:Node3D=lab.swimmers.back()
 walker.global_position=lab.to_global(Vector3(2.55,0.10,15.1))
 await frames(30);await pick_slot(home,1)
 # Track the animal nearest the viewing side as it swims past.
 for i in 800:
  if fish.position.x<4.55:break
  await physics_frame
 face(walker,fish.global_position);await frames(3);trigger(1)
 for i in 140:
  face(walker,fish.global_position);await physics_frame
  if home.store.field_scans.has("ribbon"):break
 trigger(0)
 check(home.store.field_scans.has("ribbon") and home.store.observations.is_empty(),"Scan live collection without completing the fish survey")
 for discovery in [[6,"microscope"],[3,"table-pier"]]:
  home.flight.reset(discovery[0]);home._outside(true)
  var markers:=get_nodes_in_group(home.kit.Target.GROUP)
  var marker=markers[markers.find_custom(func(m):return m.key==discovery[1])]
  var at:Vector3=marker.global_position
  var offset:=Vector3(0,0.3,-3.2) if discovery[0]==6 else Vector3(-1.1,0.3,-3.4)
  walker.global_position=at+offset;await frames(46)
  await pick_slot(home,1);face(walker,at);await frames(8)
  trigger(1);await frames(115);trigger(0)
  check(home.store.field_scans.has(discovery[1]),"Field scan: "+str(discovery[1]))
 home.store.load_home("tracker")
 check(home.store.scan_ports.get("bauxite")=="table" and home.store.scan_ports.get("sunbell")=="orchard","Discovery ports survive reload")
 check(home.store.field_scans.size()==6 and home.store.hare_note=="filed","Atlas scans survive reload")
 press(JOY_BUTTON_BACK);await frames(2)
 check(home.computer.portable and home.computer.visible,"Select opens the field panel")
 if home.computer.page==home.computer.PORT_MAP:
  var journal=home.computer.items.find_custom(func(row):return row.id=="journal")
  check(journal>=0,"Trail directory includes the field atlas")
  if journal>=0:home.computer.select(journal);press(JOY_BUTTON_B);await frames(2)
 check(home.computer.page==home.computer.JOURNAL,"Open field atlas from the directory")
 library.compile(home)
 check(library.facts["table-pier"].title=="Table Isle fishing pier","Library retains the latest discovery")
 check(home.computer.items[home.computer.index].get("finds",[]).has("table-pier"),"A landmark opens its actual site")
 var atlas_shot:=OS.get_environment("SHIP_FIELD_ATLAS_SHOT")
 if atlas_shot!="":
  home.computer.select(home.computer.items.find_custom(func(row):return row.id=="scan-sunbell"))
  await frames(6)
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(atlas_shot)==OK,"Capture the populated exploration atlas")
 for i in home.computer.atlas_groups.size():
  home.computer.cycle_category(1)
  if home.computer.atlas_group=="Sites":break
 check(library.facts.microscope.title=="Field microscope" and library.facts.microscope.volume==6,"Technology belongs to the library")
 check(home.computer.items.any(func(row):return "microscope" in row.finds),"Find the lab from its scan")
 press(JOY_BUTTON_A);await frames(2)
 check(home.computer.page==home.computer.PORT_MAP and home.computer.visible,"Back returns to the trail directory")
 press(JOY_BUTTON_A);await frames(2)
 check(home.outside and walker.walking and not home.computer.visible and home.kit.slot==1,"Back returns to equipped scanner")
 home._load_profile("another-tracker")
 check(home.store.scan_ports.is_empty() and home.store.field_scans.is_empty() and home.store.hare_note=="" and walker.equipment.definition==null,"Changing profile clears personal scans and gear")
 print("PASS: tracking, field tools, wildlife, flora, minerals, technology, landmarks and portable atlas" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
