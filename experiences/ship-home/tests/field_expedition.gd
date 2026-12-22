# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var home
var w
var pc
var failed:=false

func _initialize() -> void:run.call_deferred()

func check(ok:bool,label:String) -> void:
 if not ok:push_error(label);failed=true

func valid(label:String) -> void:
 check(w.valid_save(JSON.parse_string(JSON.stringify(w.snapshot()))),"Save graph · "+label)

func press(key:int) -> void:
 for down in [true,false]:
  var ev:=InputEventJoypadButton.new();ev.button_index=key;ev.pressed=down;root.push_input(ev,true)

func pick(id:String) -> bool:
 var choice:int=pc.items.find_custom(func(row):return row.id==id)
 check(pc.visible and choice>=0,"Visible row "+id)
 if choice<0:return false
 while pc.index!=choice:press(JOY_BUTTON_DPAD_DOWN if choice>pc.index else JOY_BUTTON_DPAD_UP)
 return true

func reopen(id:String) -> void:
 home._load_profile(id);home._pause(false);w=home.flight.avionics.world
 preload("cargo_fixture.gd").fit(home)
 check(home.store.writable,"Readable profile "+id+" "+home.store.error)

func photo(name_value:String) -> void:
 var path:=OS.get_environment("EXPEDITION_SHOTS")
 if path=="":return
 for i in 5:await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(path+"/"+name_value+".jpg",0.93)==OK,"Saved screenshot")

func embark() -> void:
 if not pc.visible:press(JOY_BUTTON_X)
 if not pick("field-status"):return
 if pc.action.text=="Wait for Reed":press(JOY_BUTTON_B)
 press(JOY_BUTTON_B)
 check(w.Line.travelling(w.passage) and home.ferry.line_id==1 and not pc.visible,"Board sponsored Reed")
 valid("Reed cabin")

func alight() -> void:
 w.advance((int(w.passage.leg)+1)*w.Line.LEG-w.now,0);home.ferry.tick(true)
 press(JOY_BUTTON_BACK);pc.update_dispatch()
 if pick("ticket"):press(JOY_BUTTON_B)
 valid("Gangway")

func walk_to(at:Vector3) -> void:
 # Attached pads use a separate keyboard channel even when their axes are idle.
 var prefix:="walk_" if Input.get_connected_joypads().is_empty() else "walk_key_"
 home.walker.yaw=0
 for i in 4:await physics_frame
 for i in 300:
  var gap:Vector3=at-home.walker.global_position
  if Vector2(gap.x,gap.z).length()<0.4:break
  for axis in [[prefix+"right",gap.x],[prefix+"left",-gap.x],[prefix+"back",gap.z],[prefix+"forward",-gap.z]]:
   if axis[1]>0.16:Input.action_press(axis[0],minf(1,axis[1]))
   else:Input.action_release(axis[0])
  await physics_frame
 for key in [prefix+"right",prefix+"left",prefix+"back",prefix+"forward"]:Input.action_release(key)
 check(home.walker.global_position.distance_to(at)<0.9,"Reachable ground at "+str(at)+" from "+str(home.walker.global_position))

func private_landing(berth:int) -> void:
 home.flight.reset(berth);home.store.berth=berth;home.receive_arrivals();home.step_onto_pier(1)

func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://expedition-"+str(Time.get_ticks_usec());pc=home.computer
 for role:String in ["researcher","pilot","recall"]:
  reopen(role)
  await process_frame
  if role=="researcher":
   w.captain_credits=8;w.ports["0"].credits-=8
   check(w.Line.buy(w,0,15) and w.Line.board(w,0,0),"Paid Willow journey")
   w.advance(w.Line.LEG,0);check(w.Line.disembark(w),"Arrive at interchange")
  else:
   home.flight.reset(6);home.store.berth=6
  home.step_onto_pier(1)
  if role=="researcher":home.walker.global_position=home.flight.lab.to_global(home.flight.lab.FIELD_OFFICE+Vector3(0,-0.61,0.8))
  press(JOY_BUTTON_X)
  if not pick("field-pilot" if role=="pilot" else "field-research"):quit(1);return
  if role=="researcher":await photo("commission")
  press(JOY_BUTTON_B)
  check(not w.expedition.is_empty(),"Accept field commission · "+pc.notice.text)
  if w.expedition.is_empty():quit(1);return
  var member:String=w.Trip.team_id(w.expedition)+"/0"
  if role=="pilot":
   check(w.passengers()==2 and home.field_case.visible,"Scientists and equipment on the private ship")
   pc.close();private_landing(1)
  else:
   if role=="researcher":pc.close();home.step_onto_pier(1)
   embark()
   check(home.lines[1].guests.any(func(g):return g.get_meta("traveller")==member),"Assigned scientist on Reed")
   reopen(role);alight()
  check(w.expedition.phase=="field" and home.field_camp.visible and home.field_camp.people.get_child(0).get_meta("traveller")==member,"Same crew at the island camp")
  if w.expedition.phase!="field":quit(1);return
  if role=="recall":
   home.call_ship();w.advance(home.store.recall.due-w.now,0);home.tick_recall()
   check(w.passage.is_empty() and w.expedition.carrier=="private" and w.captain_credits==0 and home.flight.berth==1,"Recall refunds sponsored fare to lab")
   valid("Recall");continue
  var camp=home.field_camp
  if role=="researcher":
   # Follow the boards inland before crossing the west bank to the field desk.
   var shore:Vector3=home.flight.BERTHS[1]+home.flight.ISLAND_CENTER
   for z:float in [79.,72.,65.,58.]:
    await walk_to(home.flight.to_global(shore+Vector3(-30.,-.51,z)))
   await walk_to(camp.to_global(Vector3(2.4,0,1.5)))
   await walk_to(camp.to_global(Vector3(0,0,1.45)))
   check(home._station()=="field_desk","Walk from Reed to the camp desk")
  if role=="researcher" and OS.get_environment("EXPEDITION_SHOTS")!="":
   home.walker.global_position=home.lines[1].gate_world(1)+Vector3.UP*0.08
   var lens:=Camera3D.new();camp.add_child(lens)
   lens.position=Vector3(2.9,1.54,4.4);lens.look_at(camp.to_global(Vector3(0,0.92,-0.05)));lens.fov=55
   lens.make_current();home.game_hud.hide();await photo("field-camp")
   home.walker.camera.make_current();home.game_hud.show();lens.queue_free()
  valid("Camp")
  check(not w.Trip.pack(w),"Cannot seal an empty case")
  for i in w.Trip.KEYS.size():
   if not (int(w.expedition.need)&(1<<i)):continue
   var key:String=w.Trip.KEYS[i]
   var marker:Vector3=camp.markers[i].global_position
   home.walker.global_position=marker+Vector3(0,-0.50,1.75)
   home.kit.select_slot(1)
   home.walker.camera.global_position=marker+Vector3(0,0.36,1.25);home.walker.camera.h_offset=0;home.walker.camera.look_at(marker)
   home.store.field_scans[key]=0
   check(not home.kit.known(key) and home.kit.scan_target()==key,"Aim at a fresh sample already in the atlas: "+key)
   home.store.writable=false;home.kit.record(key)
   check(not home.kit.known(key) and home.store.field_scans.has(key),"Failed sample save rolls back")
   home.store.writable=true
   var trigger:=InputEventJoypadMotion.new();trigger.axis=JOY_AXIS_TRIGGER_RIGHT;trigger.axis_value=1;root.push_input(trigger,true)
   home.kit.tick(2);trigger.axis_value=0;root.push_input(trigger,true)
   check(home.kit.known(key),"Hold trigger to record "+key)
  var samples:int=w.expedition.samples;reopen(role)
  check(w.expedition.samples==samples and samples==w.expedition.need,"Both fresh samples persisted")
  home.walker.global_position=camp.to_global(camp.DESK+Vector3(0,-0.6,0.95))
  if role=="pilot":home._outside(true)
  press(JOY_BUTTON_X)
  if not pick("field-status"):quit(1);return
  press(JOY_BUTTON_B);check(w.expedition.phase=="packed","Seal the case at the field desk")
  if role=="pilot":
   press(JOY_BUTTON_B);check(w.passengers()==2 and home.field_case.visible,"Reload private team with sealed case")
   pc.close();private_landing(6)
  else:
   pc.close();home.step_onto_pier(1);embark();alight()
   check(w.passage.get("home")==0 and w.passage.get("phase")=="visiting" and w.Line.escrow(w.passage)==4 and home.flight.berth==0,"Original Willow return preserved")
  check(w.expedition.phase=="lab","Delivery reached the biostation")
  press(JOY_BUTTON_X)
  if not pick("field-status"):quit(1);return
  home.store.writable=false;press(JOY_BUTTON_B)
  check(w.expedition.phase=="lab" and w.captain_credits==0,"Failed handoff remains payable")
  home.store.writable=true;press(JOY_BUTTON_B)
  check(w.expedition.phase=="done" and w.captain_credits==w.Trip.reward(w.expedition) and not w.Trip.file(w),"Grant paid once")
  check(w.expedition.archive.count(1)==2,"Lab keeps both samples for future commissions")
  valid("Completed "+role)
  reopen(role);check(w.expedition.phase=="done","Filed commission survives restart")
  check(w.record.count("field")==1 and w.record.recent.back().role==w.expedition.role,"Field role retained without double credit")
  w.advance(w.Trip.SHIFT,0)
  var next:int=w.Trip.requested(w)
  check((next&~samples)!=0,"Next commission requests an underrepresented sample")
  check(w.Trip.start(w,"researcher") and w.expedition.samples==0 and w.expedition.archive.count(1)==2,"New shift retains the archive and requests fresh scans")
  valid("Next shift")
 # A real profile switch spans frames; let queued passenger visuals retire before shutdown.
 for i in 4:await process_frame
 if not failed:print("PASS: researcher, pilot, fresh scans, scheduled transport, crew identity, field case, prior ticket, recall, payment, rollback and restart.")
 if failed:quit(1)
 else:home.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
