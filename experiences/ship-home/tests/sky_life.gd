# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"

func run():
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://sky-life-"+str(Time.get_ticks_usec());h._load_profile("pilot");h._pause(false)
 var f=h.flight
 var a=f.avionics
 var sky=h.region_session.sky
 var world=a.world
 var life=world.life
 var director=world.get_script()
 await frames(4)
 for pass_id in 2:
  for sector in a.ORIGINS.size():
   a.sector=sector
   var data=JSON.parse_string(JSON.stringify(sky.sample()))
   check(sky.valid(data,sector),"Flight snapshot with local lanes %s"%str(data))
   var bad=data.duplicate(true);bad[3].append([3,0,0,1,0,20]);bad[3].append([3,0,0,1,0,20])
   check(not sky.valid(bad,sector),"Reject duplicate/wrong lane")
   for leg in data[3]:
    var p=world.leg_position(int(leg[0]),int(leg[1]),int(leg[2]),int(leg[3]),leg[4]*.001,leg[5])
    check(p.distance_to(world.position(int(leg[0])))<.15,"Leg reconstructed")
  if not pass_id:world.advance(95,0)
 f.reset(2);f.mode=f.Mode.FLYING
 var pos=a.position_of(a.hostile_id)+Vector3(0,10,55);f.location=pos;f.sync_view()
 # Two threats, one recipient and no second warning after a repeated packet.
 var w=a.watch
 w.challenge("wing",34.)
 w.step(a,.1,"pilot",{"wing":pos+Vector3.RIGHT*3.})
 check(w.focus=="wing" and a.retaliation==0,"Attacker gets the response")
 w.step(a,.81,"pilot",{"wing":pos})
 var beat=JSON.parse_string(JSON.stringify(w.packet()))
 check(w.valid(beat) and w.turn==1 and not a.incoming,"Host is not the target")
 var forged=beat.duplicate();forged[4]=-1
 check(not w.valid(forged),"Reject invalid attack clock")
 var receiver=w.get_script().new()
 receiver.restore(a,beat,"wing")
 check(a.incoming>0.,"Pilot sees incoming")
 var c=h.crew
 c.roles=["helm","nav","power","kite"]
 check(c.command("nav",c.INTERCEPT,0)=="Control unavailable" and a.incoming>0.,"Bridge roles bound")
 c.command("power",c.INTERCEPT,0)
 receiver.restore(a,beat,"wing")
 check(a.incoming==0. and a.flare_time>0.,"Intercept survives re-delivery")
 w.challenge("pilot",25.)
 w.step(a,.22,"pilot",{})
 check(w.focus=="pilot" and a.retaliation>0. and w.offset(a.WARDEN,1.).length()>1.,"Reassign after departure and bank away")
 c.roles[2]=""
 a.plant.health[a.plant.PORT]=20.
 var wear=a.drive_output()
 c.command("nav",c.BYPASS,0)
 check(a.drive_output()>wear and a.plant.snapshot()[a.plant.PORT]==20.,"Engineer handoff restores output only")
 a.plant.step(11.)
 check(is_equal_approx(a.drive_output(),wear) and a.plant.cooldown>0.,"Expired bridge and cooldown")
 a.plant.restore({})
 c.command("nav",c.MARK,0)
 check(a.designation>0. and c._snapshot().alert[2]==12,"Designation sent to ship")
 c.roles=["","","",""]
 a.incoming=2.;a.evade_point=pos
 f.location=pos+Vector3.RIGHT*91.
 a.advance_ordnance(.01)
 check(not a.incoming and a.shield==100,"Escape the release position")
 a.clear_ordnance();f.location=pos
 var p=pos-a.ORIGINS[a.sector]
 var pose=[1,p.x,p.y,p.z,0,0,0,1,0,0,0]
 var hit=sky.event(1,pos)
 sky.receive("pilot",hit,pose,10)
 check(a.npc_shield==66 and a.retaliation==0,"Assist does not redirect retaliation to host")
 sky.receive("pilot",hit,pose,600)
 sky.receive("pilot",sky.event(1,pos),[0],700)
 sky.receive("pilot",sky.event(1,pos+Vector3.RIGHT*1000),pose,750)
 check(a.npc_shield==66,"Reject replay, docked pilot and invalid origin")
 sky.receive("pilot",sky.event(1,pos),pose,800)
 sky.receive("pilot",sky.event(1,pos),pose,810)
 check(a.npc_shield==32,"Delay bound")
 sky.receive("other",sky.event(1,pos),pose,900)
 check(a.disabled_time==30 and a.debris.has(1),"Shared encounter ends once")
 var data=JSON.parse_string(JSON.stringify(h.crew._snapshot()))
 check(sky.valid_cabin(data.space,1),"Relay survives JSON")
 var bad=data.space.duplicate(true);bad.peers=[["Bad",[1]]]
 check(not sky.valid_cabin(bad,1),"Reject invalid ship")
 a.load_bus(100);a.deployed=true
 check("Cooling" in a.blocker("fire"),"Overheat")
 a.cooldown(20);check(a.heat==0,"Radiators")
 a.absorb_hit(100,Vector3.UP);check(a.shield_delay>0 and a.shield==0,"Shield reset")
 var pay_before:int=world.captain_credits
 a.sector=2;a.disabled_time=0;a.npc_shield=1
 a.resolve_hostile(25.,true);a.resolve_hostile(25.,true)
 check(world.captain_credits==pay_before+world.PATROL_FEE,"One local fee for a pirate defeat")
 a.disabled_time=0;a.npc_shield=1;a.resolve_hostile(25.,false)
 check(world.captain_credits==pay_before+world.PATROL_FEE,"Remote replay cannot pay a spectator")
 f.reset(1)
 var town=life.town(1)
 var before=town.herd
 life.harvest(1,true,9)
 var shortage=[5,0,0];var healthy=[5,0,10]
 # Use a separate clock for the simulated shifts. Advancing the actual
 # ship clock by hand strands production jobs past their deadlines on reload.
 var shifts=director.new()
 shifts.now=90;life.shift(shifts,1,world.districts[1],shortage,0)
 var comfort=town.comfort
 shifts.now=120
 life.shift(shifts,1,world.districts[1],healthy,0)
 check(town.comfort>comfort,"Supply recovers resident welfare")
 var ordinary=[2,0,5];var depleted=[2,0,5]
 life.shift(shifts,1,world.districts[1],ordinary,0)
 town.habitat=25;life.shift(shifts,1,world.districts[1],depleted,0)
 check(ordinary[0]>depleted[0],"Ecology limits production")
 shifts.ports["1"].stock[0]=world.MAX_STOCK;shifts.now=world.now
 check(life.basket(shifts,1) and not life.basket(shifts,1),"Surplus produce once")
 var fillet:String=h.fillet_catch()
 check(fillet=="" and h.store.fish.is_empty(),"Fresh fillet not duplicated as live fish · "+fillet+" "+h.store.error)
 if fillet!="":quit(1);return
 var g=h.galley
 g.open(false);g.selected=g.BOOK.data.recipes.size()
 g.step=g.Step.RESULT;g.cook_player=h.profile
 var prior:int=world.captain_credits
 check(g.use_local(false) and not g.use_local(false) and life.pantry.fillet==0,"Serve once")
 h.walker.vitals.try_spend(&"energy",60)
 h.store.writable=false
 check(not g.use_local(true) and life.meals.fillet==1,"Read-only home keeps portion")
 h.store.writable=true
 check(g.use_local(true) and life.meals.fillet==0 and h.walker.vitals.energy==55,"Eat from ship stores")
 g.close()
 check(world.captain_credits==prior+world.GALLEY_FEE,"One fee per cooked field meal, none for eating")
 check(director.valid_save(JSON.parse_string(JSON.stringify(world.snapshot()))),"Campaign earnings survive strict reload")
 var restored=director.new()
 restored.restore(JSON.parse_string(JSON.stringify(world.snapshot())))
 check(restored.life.town(1).herd==before-1 and restored.life.pantry.greens==1,"Persistent population and pantry")
 var corrupt=world.snapshot();corrupt.life.meals.fillet=-1
 check(not director.valid_save(corrupt),"Reject invalid provisions")
 var sim=director.new()
 sim.advance(300,0);sim.jobs.clear()
 sim.ports["1"].stock[2]=0
 check(sim.life.convoy(sim,[0,0])==-1,"No production, no delivery")
 var id=sim.life.convoy(sim,[1,2])
 check(id>=0 and sim.life.shipments>0 and sim.life.convoy(sim,[1,2])==-1,"One cooperative shipment")
 print("SKY AND LIFE ", "PASS" if errors.is_empty() else errors)
 h.queue_free();await process_frame;quit(0 if not errors else 1)
