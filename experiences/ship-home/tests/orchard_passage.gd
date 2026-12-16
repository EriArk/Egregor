# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const T=preload("res://scripts/orchard_passage.gd")
var errors:=0
var h
var f
var pc
var w
var shots:=OS.get_environment("ORCHARD_SHOTS")
func check(ok:bool,label:String) -> void:
 if not ok:
  push_error(label);errors+=1

func tap(key:int) -> void:
 for down in [true,false]:
  var ev:=InputEventJoypadButton.new();ev.button_index=key;ev.pressed=down;root.push_input(ev,true)

func pick(op:String) -> bool:
 var choice:int=pc.items.find_custom(func(r):return r.get("orchard")==op)
 check(pc.visible and choice>=0,"Select "+op)
 if choice<0:return false
 for step in pc.items.size():
  if choice==pc.index:break
  tap(JOY_BUTTON_DPAD_DOWN if choice>pc.index else JOY_BUTTON_DPAD_UP)
 check(choice==pc.index,"D-pad focused "+op)
 return choice==pc.index

func snap(label:String) -> void:
 if shots=="":return
 for frame in 5:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(shots+"/"+label+".png")==OK,"Frame "+label)

func view(key:String,label:String,eye:Vector3) -> void:
 if shots=="":return
 var node:Node3D=h.orchard.objects[key]
 var lens:=Camera3D.new()
 node.add_child(lens);lens.position=eye;lens.look_at(node.to_global(Vector3(.23,.73,0)));lens.fov=54.
 var climate=f.climates[h.passage_site()]
 var clock:float=f.avionics.orbit_time
 f.avionics.orbit_time=fposmod(10.-climate.phase,24.)*climate.period/24.
 f.update_air(f.to_local(lens.global_position))
 h.walker.hide()
 lens.make_current();h.game_hud.hide()
 await snap(label)
 h.walker.show();h.walker.camera.make_current();h.game_hud.show();lens.queue_free()
 f.avionics.orbit_time=clock

func reload_profile() -> void:
 h._load_profile("orchard");h._pause(false);w=f.avionics.world
 check(h.store.writable,"Reload profile · "+h.store.error)

func land(site:int) -> void:
 if pc.visible:pc.close()
 h._outside(false)
 var berth:int=w.R.CONTACTS[site].site
 f.reset(berth);h.store.berth=berth;h.store.systems=f.avionics.snapshot()
 h.receive_arrivals();h._outside(true)
 check(h.passage_site()==site and w.valid_save(w.snapshot()),"Legal landing "+str(site))

func stand(key:String,offset:Vector3) -> void:
 if pc.visible:pc.close()
 check(h.orchard.objects.has(key),"Visible prop "+key)
 var node:Node3D=h.orchard.objects[key]
 h.walker.global_position=node.to_global(offset+Vector3.UP*.06)
 h.walker.velocity=Vector3.ZERO;h.walker.reset_physics_interpolation()
 check(h._station()=="orchard/"+key,key+" on foot, got "+h._station())

func _initialize() -> void:run.call_deferred()
func run() -> void:
 h=load("res://main.tscn").instantiate()
 if shots!="":h.staged_start=true;h.hide()
 root.add_child(h)
 while not h.cabin_ready:await process_frame
 h.show()
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://ticket-"+str(Time.get_ticks_usec());f=h.flight;pc=h.computer
 reload_profile()
 await process_frame
 land(19)
 pc.open_terminal();pc.open_service("jobs")
 if pick("open"):tap(JOY_BUTTON_B)
 check(pc.page==pc.THROUGH and w.record.memories.is_empty(),"Read proposal without signing up")
 pc.leave_page();check(pc.page==pc.BOARD,"Return to local board")
 for clue in ["mechanic","archive"]:
  stand(clue,Vector3(1.,0,0) if clue=="mechanic" else Vector3.BACK*.89)
  tap(JOY_BUTTON_X)
  check(pc.page==pc.THROUGH and w.record.memories.has(clue) and pc.items[pc.index].orchard==clue,"Read "+clue)
 land(1)
 h.walker.global_position=h.lines[1].gate_world(1)+Vector3.UP*.07
 tap(JOY_BUTTON_X)
 check(pc.page==pc.PASSAGE,"Existing timetable still opens first")
 if pick("open"):tap(JOY_BUTTON_B)
 check(pc.page==pc.THROUGH and w.passengers()==0,"Discover at the kiosk")
 pc.leave_page();check(pc.page==pc.PASSAGE,"Back to timetable")
 stand("recorder",Vector3.RIGHT*.81);tap(JOY_BUTTON_X)
 check(w.record.memories.has("recorder"),"Recover recorder")
 stand("met",Vector3(.61,0,-.89))
 await view("met","sella",Vector3(.89,1.31,-1.99))
 stand("met",Vector3(.61,0,-.89));tap(JOY_BUTTON_X)
 check(pc.page==pc.THROUGH and w.record.memories.has("met"),"Meet gardener")
 await snap("request")
 if pick("asked"):tap(JOY_BUTTON_B)
 check(w.record.memories.has("asked") and w.passengers()==0,"Ask and leave")
 pc.close();reload_profile()
 land(1);stand("met",Vector3(.61,0,-.89));tap(JOY_BUTTON_X)
 if pick("boarded"):
  h.store.writable=false;tap(JOY_BUTTON_B);h.store.writable=true
  check(not w.record.memories.has("boarded") and w.passengers()==0,"Rollback private seat")
 if pick("boarded"):tap(JOY_BUTTON_B)
 check(w.passengers()==1 and not h.orchard.objects.met.visible,"Only one Sella")
 check(h.passengers.guests.has(T.PARTY+"/0"),"Own seat with a passenger model")
 if pick("route"):tap(JOY_BUTTON_B)
 check(f.avionics.arrival_target==14,"Set helm destination")
 pc.close();reload_profile()
 check(w.guest_parties.has(T.PARTY) and w.travellers()[0].model==T.MODEL,"Same passenger on restart")
 land(19)
 check(w.passengers()==1,"Waiting for correct destination")
 h._outside(false);f.reset(15);h.store.berth=15;h.store.systems=f.avionics.snapshot()
 h.store.writable=false;h.receive_arrivals();h.store.writable=true
 check(w.passengers()==1 and w.record.count("passengers")==0,"Rollback on failed arrival save")
 h.receive_arrivals();h.receive_arrivals();reload_profile()
 check(w.passengers()==0 and w.record.count("passengers")==1 and w.captain_credits==0,"One arrival, no fabricated payment")
 land(14)
 stand("thanks",Vector3.LEFT*.87)
 await view("thanks","saplings",Vector3(-2.14,1.27,-1.26))
 stand("thanks",Vector3.LEFT*.87);tap(JOY_BUTTON_X)
 check(w.record.memories.has("thanks"),"Sella remembers the captain")
 await snap("home")
 pc.close();h._outside(false);pc.open(pc.LOGBOOK,0)
 if pick("history"):tap(JOY_BUTTON_B)
 check(pc.page==pc.RECORD and pc.items.size()==2,"All ships record")
 await snap("log")
 pc.leave_page();check(pc.page==pc.LOGBOOK,"Return to logbook")
 pc.close()
 if shots=="":
  h._load_profile("relay");h._pause(false);w=f.avionics.world
  land(1);stand("met",Vector3(.61,0,-.89));tap(JOY_BUTTON_X)
  if pick("arranged"):tap(JOY_BUTTON_B)
  check(w.record.memories.has("arranged"),"Courier accepted")
  if w.record.memories.has("arranged"):
   w.advance(T.due(w.record.memories.arranged)-w.now,0)
   for i in 2:await process_frame
   check(not w.courier_notice and pc.notice.text.contains("We made it"),"Sella sent confirmation")
   pc.close();h._load_profile("relay");w=f.avionics.world
   check(w.record.count("referral")==1 and not w.courier_notice,"Saved without duplicate mail")
 if errors==0:print("PASS: council, pier, independent clues, passenger, course, landing rollback, reunion, career and reload")
 h._finish_exit(1 if errors else 0)
