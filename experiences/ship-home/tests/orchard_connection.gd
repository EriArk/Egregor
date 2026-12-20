# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]
var home
var f
var w
var pc

func _initialize() -> void:run.call_deferred()

func check(ok:bool,why:String) -> void:
 if not ok:errors.append(why);push_error(why)

func press(key:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=key;event.pressed=down;root.push_input(event,true)

func trigger(axis:int,value:float) -> void:
 var e:=InputEventJoypadMotion.new();e.axis=axis;e.axis_value=value;root.push_input(e,true)

func shot(label:String) -> void:
 var folder:=OS.get_environment("ORCHARD_SHOTS")
 if folder.is_empty():return
 for i in 4:await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(folder+"/"+label+".jpg",0.92)==OK,"Screenshot "+label)

func walk_to(destination:Vector3) -> void:
 home.walker.yaw=0
 for i in 4:await physics_frame
 for i in 480:
  var gap:Vector3=destination-home.walker.global_position
  if Vector2(gap.x,gap.z).length()<0.45:break
  for axis in [["walk_right",gap.x],["walk_left",-gap.x],["walk_back",gap.z],["walk_forward",-gap.z]]:
   if axis[1]>0.16:Input.action_press(axis[0],minf(1,axis[1]))
   else:Input.action_release(axis[0])
  await physics_frame
 for key in ["walk_right","walk_left","walk_back","walk_forward"]:Input.action_release(key)
 for i in 6:await physics_frame
 check(home.walker.global_position.distance_to(destination)<0.8,"Walkable passage to "+str(destination)+" from "+str(home.walker.global_position))

func land() -> void:
 var run:Dictionary=w.Line.service(w.passage.leg*w.Line.LEG,w.Line.route(w.passage))
 w.advance(run.arrive-w.now,0);home.ferry.tick(true)
 press(JOY_BUTTON_BACK);pc.update_dispatch();press(JOY_BUTTON_B)

func board() -> void:
 press(JOY_BUTTON_X)
 if not pc.items.is_empty() and pc.items[pc.index].get("op")=="wait":press(JOY_BUTTON_B)
 press(JOY_BUTTON_B)
 check(w.Line.travelling(w.passage) and not pc.visible,"Board reserved service")

func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://connection-"+str(Time.get_ticks_usec());home._load_profile("angler");home._pause(false);w=home.flight.avionics.world
 preload("cargo_fixture.gd").fit(home)
 pc=home.computer;f=home.flight;w=f.avionics.world
 for phase:String in ["booked","outbound","visiting","return"]:
  var legacy:={"home":0,"phase":phase,"leg":-1 if phase=="booked" else (1 if phase=="return" else 0)}
  check(w.Line.valid(legacy,280),"Legacy single-line ticket "+phase)
 for pair in [[0,1],[1,0],[1,15],[15,1]]:
  var stages:Array=w.Line.path_between(pair[0],pair[1])
  check(stages.front()==pair[0] and stages.back()==pair[1],"Bidirectional route")
 w.captain_credits=16;w.ports["0"].credits-=16
 var cargo:=""
 for key:String in w.jobs:
  if w.jobs[key].source==0 and w.load_freight(key,0):cargo=key;break
 home.step_onto_pier();press(JOY_BUTTON_X)
 var row:int=pc.items.find_custom(func(r):return r.id=="to-1")
 var fare:String=pc.FerryJourney.t("Return ticket · %d cr   /   Transfers %d")%[16,1]
 check(row>=0 and pc.items[row].body.contains(fare),"Through fare shown before purchase")
 press(JOY_BUTTON_DPAD_DOWN);await shot("timetable");press(JOY_BUTTON_B)
 check(w.Line.escrow(w.passage)==16 and w.captain_credits==0,"All four crossings prepaid")
 press(JOY_BUTTON_B);land()
 check(home.visit_berth()==6 and w.passage.phase=="transfer" and home.nearby_pier()==0,"Arrive at Willow pier")
 home._load_profile("angler");home._pause(false);w=home.flight.avionics.world
 press(JOY_BUTTON_X);check(pc.action.disabled and pc.action.text.contains("03"),"Restored connection directs passenger to the other pier")
 pc.close();await walk_to(home.lines[1].gate_world(15))
 board()
 check(home.ferry.line_id==1 and w.Line.escrow(w.passage)==8,"Correct vessel and two remaining fares after boarding")
 home._load_profile("angler");home._pause(false);w=home.flight.avionics.world
 check(home.ferry.line_id==1 and home.visit_berth()==-1,"Reload in Reed")
 land()
 check(w.passage.phase=="visiting" and home.visit_berth()==1 and f.berth==0,"Island arrival leaves own ship in port")
 if not OS.get_environment("ORCHARD_SHOTS").is_empty():
  var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
  if descriptor!="":home.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
  var lens:=Camera3D.new();home.add_child(lens);lens.fov=58
  var quay:Vector3=home.lines[1].gate_world(1)
  lens.position=quay+Vector3(7.2,4.7,7.0);lens.look_at(quay+Vector3(-2.7,0.65,0))
  lens.make_current();home.game_hud.hide();await shot("island-pier")
  home.walker.camera.make_current();home.game_hud.show();lens.queue_free()
 var island_gate:Vector3=home.lines[1].gate_world(1)
 var fishing:Vector3=f.to_global(f.fishing_spots[1])
 # Cross the public quay to the existing promenade, then turn towards the water.
 await walk_to(Vector3(fishing.x,island_gate.y,island_gate.z))
 await walk_to(fishing)
 check(home._station()=="fish" and f.local_air>0.9,"Echo Orchard pier and atmosphere")
 press(JOY_BUTTON_X);var rod=home.fishing
 check(rod.phase==rod.Phase.READY,"Interact at actual fishing pier")
 trigger(JOY_AXIS_TRIGGER_RIGHT,1);rod.tick(0.14);trigger(JOY_AXIS_TRIGGER_RIGHT,0)
 for i in 360:
  if rod.phase==rod.Phase.BITE:break
  rod.tick(1.0/60)
 trigger(JOY_AXIS_TRIGGER_LEFT,1);trigger(JOY_AXIS_TRIGGER_LEFT,0)
 for i in 4500:
  if rod.phase!=rod.Phase.FIGHT:break
  var left:bool=rod.fight.direction>0
  Input.action_press("look_left" if left else "look_right");Input.action_release("look_right" if left else "look_left")
  Input.action_press("fish_reel",0.0 if rod.fight.tension>0.75 else 0.86)
  rod.tick(1.0/60)
 Input.action_release("fish_reel");Input.action_release("look_left");Input.action_release("look_right")
 check(rod.phase==rod.Phase.LANDED and rod.specimen.site==1,"Actual island catch while visiting on a ticket")
 await shot("catch");press(JOY_BUTTON_B);press(JOY_BUTTON_A)
 check(home.store.fish.size()==1,"Catch kept")
 if home.store.fish.is_empty():quit(1);return
 var fish_id:String=home.store.fish[0].id
 home._load_profile("angler");home._pause(false);w=home.flight.avionics.world
 check(home.nearby_pier()==1 and home.store.fish[0].id==fish_id,"Catch and return pier persist")
 board();land()
 check(w.passage.phase=="transfer" and home.nearby_pier()==1,"Return interchange")
 await walk_to(home.lines[0].gate_world(15));board();land()
 check(w.passage.is_empty() and home.visit_berth()==0 and w.manifest()==cargo and cargo!="" and home.store.fish[0].id==fish_id and w.captain_credits==0 and w.valid_save(w.snapshot()),"Home with catch, private cargo and balanced books")
 if errors.is_empty():print("PASS: through fare, two physical connections, saved cabin, island walk and fishing, return to parked cargo with the same catch.")
 quit(0 if errors.is_empty() else 1)
