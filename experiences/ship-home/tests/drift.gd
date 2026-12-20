# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const R=preload("res://scripts/egregore_regions.gd")
const G=preload("res://scripts/drift_generator.gd")
var f
var a
var e
var passages:=0

func verify_seeds() -> void:
 check(R.fields.size()==R.NAMES.size()*4,"Two belts and two wrecks per region")
 check(R.CONTACTS.slice(0,R.settled.size())==R.settled,"Stable catalogue prefix")
 for i in 24:
  var result:=G.build(R.settled,R.NAMES,str(i))
  check(result.size()==R.fields.size(),"Generate all reservations "+str(i))
  for entry in result:
   check(G.validate(entry.plan),"All caches in range, every room has an exit")
   check(G.generate(entry.drift,entry.kind=="belt")==entry.plan,"Reproducible plan")
 var invalid:Dictionary=R.fields[1].plan.duplicate(true)
 invalid.route[Vector3i.FORWARD]=Vector3i.FORWARD
 check(not G.validate(invalid),"Reject a loop even when all rooms exist")

func position_ship(id:int,offset:=Vector3.ZERO) -> void:
 f.reset(R.CONTACTS[R.GATE_CONTACT[R.CONTACTS[id].sector]].site)
 f.mode=f.Mode.FLYING;f.location=a.position_of(id)+offset;f.velocity=Vector3.ZERO;f.attitude=Basis.IDENTITY
 a.update_traffic(0.);a.select(id);f.sync_view()

func check_routes() -> void:
 for id in range(R.settled.size(),R.RAID_START):
  var row:Dictionary=R.CONTACTS[id]
  position_ship(R.GATE_CONTACT[row.sector],Vector3.UP*115.)
  a.fuel=a.TANK
  check(f.autopilot.engage(f,id),"Plot course from gate to "+row.name)
  for tick in 24000:
   if not f.autopilot.active():break
   f.autopilot.steer(f,.05)
  check(not f.autopilot.active() and a.range_to(id)<1.1,"Reach holding point "+str(id))

func check_passages() -> void:
 for id in range(R.settled.size(),R.RAID_START):
  position_ship(id)
  await frames(3)
  var row:Dictionary=a.CATALOG[id]
  check(id in a.chart_contacts(a.sector),"Visible in atlas")
  check(not f.hits_structure(f.location+Vector3.UP*400.,f.location),"Approach lane clear")
  if row.kind=="belt":
   check(f.hits_structure(f.location,f.location+row.plan.rocks[0].at),"Physical belt obstacle")
   continue
  check(f.hits_structure(f.location,f.location+G.ENTRY),"Freighter cannot swallow carrier")
  for cell:Vector3i in row.plan.rooms:
   var origin:=G.ENTRY+Vector3(cell)*G.STEP
   var next:=G.ENTRY+Vector3(row.plan.route[cell])*G.STEP
   if cell==Vector3i.ZERO:next+=Vector3.BACK*12.
   for margin in [Vector3.ZERO,Vector3.UP*.86,Vector3.DOWN*.86,Vector3.RIGHT*.74,Vector3.LEFT*.74]:
    var hit:=PhysicsRayQueryParameters3D.create(origin+margin,next+margin,32)
    check(f.get_world_3d().direct_space_state.intersect_ray(hit).is_empty(),"Unblocked door "+row.name+" "+str(cell))
   passages+=1

func suit_up() -> void:
 check(h.approach_station("dock_lift"),"Reach airlock")
 await frames(3);tap(JOY_BUTTON_X);await frames(4);tap(JOY_BUTTON_X);await frames(5)
 check(e.phase==e.Phase.SPACE,"Seal and exit")

func pose(at:Vector3,look:Vector3) -> void:
 var rot:=Basis.looking_at(look-at).get_euler()
 e.turn=Vector2(rot.y,rot.x);e.at=at;e.speed=Vector3.ZERO
 e.message_time=0.;e.update_view();e.refresh()

func use_cargo(sku:String) -> void:
 var computer=h.computer;computer.open(1);await frames(3)
 var index:int=computer.items.find_custom(func(row):return row.get("salvage","")==sku)
 check(index>=0,"Cargo lists "+sku)
 if index>=0:
  computer.select(index);await frames(2)
  check(not computer.action.disabled,"Use "+sku)
  await shot("hold" if sku=="ice" else ("cargo" if sku=="bauxite" else "spares"))
  computer.activate()
  if sku=="spares":
   var console=computer.engineering
   check(h._station()=="fighter-bay" and console.visible and h.flight.avionics.plant.fighter==45.,"Physical repair at the fighter cradle")
   tap(JOY_BUTTON_B)
  if sku=="ice":
   var chamber=computer.splitter
   check(chamber.visible and chamber.quote.fuel==50. and chamber.quote.after==58.,"Review ice")
   chamber.apply();chamber.cancel()
   check(h.flight.avionics.fuel==50. and not chamber.armed,"Cancel ice")
   chamber.apply();chamber.apply()
 computer.close();await frames(3)

func run() -> void:
 verify_seeds()
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://drift-qa-"+str(Time.get_ticks_usec());h._load_profile("pilot");h._pause(false)
 w=h.walker;r=h.echoes;f=h.flight;a=f.avionics;e=h.eva
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":h._appearance(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 preload("cargo_fixture.gd").fit(h)
 await frames(6);check_routes();await check_passages()
 var first:=R.settled.size()
 position_ship(first,Vector3(0,80,10))
 w.position=Vector3(0,.08,-2.4);await frames(3);tap(JOY_BUTTON_X)
 await preload("helm_wait.gd").settle(w);await frames(4)
 check(w.seated,"At helm")
 var hud=h.instruments
 hud.open("Local");hud.chart.focus=first;await frames(20);await shot("atlas")
 check("Fly on autopilot" in hud.chart.controls(),"Autopilot option")
 hud.chart.act(1)
 check(f.autopilot.destination==first,"Atlas handoff")
 for i in 3000:
  if not f.autopilot.active():break
  f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(not f.autopilot.active() and a.range_to(first)<1.1 and f.mode==f.Mode.FLYING,"Hold outside the field")
 await frames(4);await shot("approach")
 check(h._leave_pilot(),"Can leave helm")
 await preload("helm_wait.gd").settle(w)
 await suit_up()
 if e.phase!=e.Phase.SPACE:quit(1);return
 check(e.field.sites.size()>=10,"Generated ore field")
 var hold=h.store.drift
 pose(Vector3(0,8.,10.),Vector3(0,3.,-30.));await frames(5);await shot("belt")
 var reserves:=[]
 for sku in ["ice","bauxite"]:
  var items:Array=e.field.sites.filter(func(s):return s.sku==sku)
  check(items.size()>1,"Several independent deposits")
  var site:Dictionary=items[0]
  var direction:Vector3=site.at.normalized()
  pose(site.at-direction*(site.radius+1.9),site.at)
  await frames(4)
  check(e.task.get("key")==site.key,"Hand pickup "+sku)
  check(h.prompts.station==e.loot_id() and h.prompts.bubble.visible and h.prompts.bubble.text.begins_with("Collect "),"Collect prompt on vein "+sku)
  e.interact("eva/stale");check(e.field.available(site),"Old prompt cannot collect another object")
  if sku=="ice":await shot("ice")
  h.store.writable=false;tap(JOY_BUTTON_X);await frames(2);h.store.writable=true
  check(e.field.available(site) and hold.stock.get(sku,0)==0,"Failure retains vein")
  tap(JOY_BUTTON_X);await frames(2);tap(JOY_BUTTON_X)
  check(not e.field.available(site) and hold.stock.get(sku)==1 and e.field.available(items[1]),"No duplicate and separate timers")
  reserves.append(site)
 check(h.store.ore.is_empty(),"Island sample allowance intact")
 e.finish();h._load_profile(h.profile);h._pause(false);await frames(5)
 check(hold.stock.get("ice")==1 and hold.wait_for(reserves[0],a.world.now)>0,"Persistent stock and timers")
 a.fuel=50.;await use_cargo("ice");check(a.fuel==58. and hold.stock.get("ice")==0,"Fuel applied")
 await use_cargo("bauxite")
 check(h.store.ore.has("bauxite") and hold.stock.get("bauxite")==0,"Send one sample")
 a.world.advance(301.,a.sector)
 check(hold.wait_for(reserves[0],a.world.now)==0 and hold.wait_for(reserves[1],a.world.now)>0,"Staggered replenishment")
 var wreck:=first+3
 position_ship(wreck);await frames(5);await suit_up()
 if e.phase!=e.Phase.SPACE:quit(1);return
 pose(Vector3(42.,19.,-13.),Vector3(10.,4.,-58.));await frames(5);await shot("wreck")
 pose(Vector3(-6.,4.,-9.),Vector3(-4.,4.,-35.));await frames(5);await shot("airlock")
 pose(G.ENTRY+Vector3.BACK*8.,G.ENTRY+Vector3.FORWARD*20.)
 e.path.assign([e.HATCH,Vector3(0,-4,-14),e.at])
 var axis:=InputEventJoypadMotion.new();axis.axis=JOY_AXIS_LEFT_Y;axis.axis_value=-1.
 var pads:=Input.get_connected_joypads()
 if not pads.is_empty():axis.device=pads[0]
 Input.parse_input_event(axis);Input.flush_buffered_events();await frames(84)
 # Ease off before release. In fixed-fps headless mode 15 physics frames
 # can take less than the pad's 24 ms neutral-report filter in wall time.
 axis.axis_value=-.45;Input.parse_input_event(axis);Input.flush_buffered_events();await frames(4)
 axis.axis_value=0.;Input.parse_input_event(axis);Input.flush_buffered_events();await frames(15)
 check(e.field.room.contains("Airlock") and e.at.distance_to(G.ENTRY)<1. and e.speed.is_zero_approx(),"Stop inside the airlock at %s, velocity %s"%[e.at,e.speed])
 await shot("gallery")
 var site:Dictionary=e.field.sites.back()
 var cell:=Vector3i(((site.at-G.ENTRY)/G.STEP).round())
 var steps:=[cell]
 while cell!=Vector3i.ZERO:
  cell=e.field.zone.plan.route[cell];steps.push_front(cell)
 for step in steps:
  e.path.append(G.ENTRY+Vector3(step)*G.STEP)
 pose(e.path.back(),site.at);await frames(5);await shot("cache")
 check(e.field.room!="" and e.task.get("key")==site.key,"Cache on upper deck")
 tap(JOY_BUTTON_X);await frames(3)
 check(not e.field.available(site),"Recover wreck cargo")
 tap(JOY_BUTTON_BACK);await frames(330)
 check(not e.active and w.visible and w.can_explore(),"Return from far deck")
 check(site.sku=="spares" and hold.stock.get("spares")==1,"Kite parts aboard")
 a.plant.fighter=45.
 h.store.writable=false
 check(hold.use(h,"spares")!="" and a.plant.fighter==45. and hold.stock.get("spares")==1,"No lost spares or free repair on save failure")
 h.store.writable=true
 await use_cargo("spares")
 check(a.plant.fighter==70. and hold.stock.get("spares")==0,"Repair from stored parts")
 if errors.is_empty():print("PASS: 24 seeds, ",R.fields.size()," routes, ",passages," physical exits, atlas, course, EVA, holds and timers")
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
