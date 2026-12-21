# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"

func wait_station() -> void:
 # The console opens after the reach animation.
 for frame in 45:
  await physics_frame
  if h.computer.engineering.visible:return

func bay(id:String) -> void:
 check(h.approach_station(id),"Clear path to "+id)
 await frames(4);tap(JOY_BUTTON_X);await wait_station()
 var pc=h.computer
 check(pc.visible and pc.access.device==id and pc.engineering.visible and not pc.engineering.local.actions(pc.engineering).is_empty(),"Ready at "+id)
 tap(JOY_BUTTON_B);await frames(3)

func transfer() -> void:
 for n in 498:
  if not h.bay.active:break
  await physics_frame
 check(not h.bay.active and not h.bay.view.current,"Complete the launch and restore the driving camera")
 await frames(2)

func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://deck-qa-"+str(Time.get_ticks_usec());h._load_profile("pilot");h._pause(false);h.training.dismiss_intro()
 w=h.walker;r=h.echoes
 var f=h.flight;var a=f.avionics;var p=a.plant;var kite=h.fighter
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":h._appearance(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 f.reset(0);await frames(10)
 a.absorb_hit(35.,Vector3.LEFT)
 check(p.weakest()=="" and a.hull==100,"Shield protects modules")
 a.shield=0.;a.absorb_hit(21.,f.attitude*Vector3.LEFT)
 check(a.drive_output()<.9 and p.health[p.STARBOARD]==100,"Directional drive damage")
 p.health[p.BUS]=15.;check(a.supply()<.6,"Bus limits available power")
 p.health[p.SHIELD]=23.;check(a.shield_capacity()<50.,"Generator output")
 for id in [p.SHIFT,p.PORT,p.SHIELD]:
  check(h.approach_station(id),"Reach "+id)
  await frames(4);tap(JOY_BUTTON_X);await wait_station()
  check(h.computer.engineering.visible and h.computer.engineering.station==id,"Open "+id)
  if id==p.SHIELD:
   tap(JOY_BUTTON_RIGHT_SHOULDER);await frames(6)
   check(h.eva.active and w.equipment.definition==h.eva.Mender,"Equip mender at the real generator")
   trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(23);trigger(JOY_AXIS_TRIGGER_RIGHT,0.);await frames(3)
   check(p.health[id]==23. and h.eva.progress==0.,"Interrupted repair is not committed")
   trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(130);trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
   check(p.health[id]==75.,"Local repair");await shot("engineering")
  h.computer.close();await frames(3)
 h.store.systems=a.snapshot()
 check(h.store.save(h.rows),"Save faults")
 h._load_profile(h.profile);h._pause(false);h.training.dismiss_intro();await frames(6)
 check(p.health[p.SHIELD]==75. and p.health[p.BUS]==15.,"Persistent plant")
 p.restore({});f.reset(0)
 await bay("fighter-bay")
 check(h.bay.active and h.bay.view.current,"See the powered cradle before separation")
 await transfer()
 check(kite.active and p.deployed and not h.studio.mission_deck.parked_fighter.visible,"Launch at berth")
 if kite.active:
  var marked:int=kite.scan()
  if marked>=0:
   tap(JOY_BUTTON_RIGHT_STICK);check(a.target==marked,"Send sighted contact to helm")
  var expected:=4 # Veil signal
  kite.basis=Basis.looking_at(kite.position.direction_to(a.position_of(expected)))
  tap(JOY_BUTTON_X);await frames(10)
  check(a.target==expected and kite.contact==expected and kite.marked==expected,"Kite keeps the contact under the gun sight")
  kite.basis=Basis.looking_at(Vector3.UP,Vector3.FORWARD)
  tap(JOY_BUTTON_X)
  check(a.target==expected and kite.marked==expected and kite.report=="No contact in sight","Kite keeps its mark on an empty tap")
  kite.basis=Basis.IDENTITY
  key(JOY_BUTTON_X,true);await frames(22)
  check(h.contact_ring.visible and h.contact_ring.subject==expected and not h.contact_ring.rows.any(func(row):return row.id in ["jump","cruise"]),"Kite actions fit its drive")
  key(JOY_BUTTON_X,false)
  check(not h.contact_ring.visible and kite.contact==expected and not kite.returning,"Cancel kite actions")
  trigger(JOY_AXIS_TRIGGER_LEFT,.8);await frames(38);trigger(JOY_AXIS_TRIGGER_LEFT,0.)
  check(kite.position.distance_to(f.location+f.attitude*kite.START)>3. and p.cell<100,"Move on analogue thrust")
  trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(4);trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
  check(kite.cooldown>0,"Pulse")
  await shot("kite")
  tap(JOY_BUTTON_START);check(h.paused,"Pause in remote flight")
  tap(JOY_BUTTON_START);await frames(3)
  tap(JOY_BUTTON_B);await frames(60);await transfer()
  check(not kite.active and not w.stationary and w.camera.current and not p.deployed,"Recall releases pilot")
 var count:=0;var islands:=0
 for site in f.BERTHS.size():
  if not f.Regions.ISLANDS.has(f.Regions.BERTH_CONTACT[site]):continue
  f.reset(site);h.store.berth=site;await frames(4)
  islands+=1
  check(h.bay.road.plot(h),"Ramp seating and swept driver envelope at "+str(site))
  check(not h.rover.departure().is_empty(),"Driveable terrain at "+str(site))
  if count<2:
   await bay("buggy-bay")
   if count==1:tap(JOY_BUTTON_X)
   await transfer()
   check(h.rover.driving and h.rover.touring() and not h.rover.payload.visible,"Tour "+str(site))
   if h.rover.driving:
    trigger(JOY_AXIS_TRIGGER_RIGHT,.9);await frames(65);trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
    check(h.rover.distance(h.rover.garage())>.35,"Drive "+str(site))
    await shot("rover"+str(count));tap(JOY_BUTTON_Y);await frames(4)
    check(not h.outside and not h.rover.driving and not h.rover.touring(),"Recover "+str(site))
   count+=1
 check(count>=2 and a.world.expedition.is_empty(),"Independent of mission state")
 f.reset(0);f.mode=f.Mode.FLYING;f.location+=Vector3.UP*150;f.sync_view()
 await bay("fighter-bay")
 check(kite.active,"Launch from space")
 if kite.active:
  tap(JOY_BUTTON_A);await frames(3)
  check(not h.bay.active and kite.camera.current,"Operator can skip launch")
  await shot("space")
  p.cell=1.;await frames(25);await transfer();check(not kite.active and not w.stationary,"Automatic recovery")
 # The second launch originates on the bridge, with the carrier underway.
 f.reset(0);p.restore({});w.position=Vector3(0,.08,-2.4);await frames(3);tap(JOY_BUTTON_X)
 await preload("helm_wait.gd").settle(w)
 check(w.seated,"Board at helm")
 f.mode=f.Mode.FLYING;f.location+=Vector3.UP*420.;f.velocity=Vector3.FORWARD*19.;f.sync_view()
 tap(JOY_BUTTON_DPAD_RIGHT)
 var desk=h.instruments
 var index:int=desk.rows().find_custom(func(row):return row[2]=="fighter")
 check(index>=0 and desk.page=="Ship","Launch row in ship panel")
 for n in maxi(0,index):tap(JOY_BUTTON_DPAD_DOWN)
 tap(JOY_BUTTON_B);await frames(3)
 await transfer()
 check(w.seated and kite.active and kite.camera.current and kite.separation()>4.,"Hot launch from cockpit")
 if kite.active:
  tap(JOY_BUTTON_BACK);var before:Vector3=f.location
  trigger(JOY_AXIS_TRIGGER_LEFT,1.);await frames(245)
  check(kite.follow and f.location.distance_to(before)>20. and f.velocity.length()>1.,"Carrier follows in flight")
  await shot("flight")
  trigger(JOY_AXIS_TRIGGER_LEFT,0.)
  tap(JOY_BUTTON_B)
  for n in 732:
   if not kite.active:break
   await physics_frame
  check(not kite.active and w.pilot_camera.current and w.seated and not w.stationary,"Return to moving carrier and helm")
 if errors.is_empty():print("PASS: engineering, repair, save, fighter, pad controls, recovery and ",islands," island landings")
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
