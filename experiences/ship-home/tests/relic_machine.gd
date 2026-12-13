# SPDX-License-Identifier: GPL-3.0-or-later
extends "root_archipelago.gd"
const MeshBuilder=preload("res://scripts/relic_mesh.gd")
const Machine=preload("res://scripts/relic_machine.gd")

func run() -> void:
 await prepare_islands()
 check(f.machines.size()==2,"Both recipes installed")
 check(not Machine.Catalog.valid({"meridian-engine":{"links":8,"revision":1}}),"Invalid power")
 check(not Machine.Catalog.valid({"inverted-archive":{"links":.5,"revision":1}}),"Partial socket")
 for m in f.machines:await explore(m)
 print("RELIC ", "PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func explore(m:Machine) -> void:
 var site:int=h.store.BERTH_KEYS.find(m.key)
 approach(site)
 h.store.berth=site
 await board_lift(true)
 formation=m
 var c:int=f.Regions.BERTH_CONTACT[site]
 print("RELIC ",m.key," ",c," berth ",site," ",m.decks," floors ",m.circuit," ",f.chart_islands[c][0].surface_get_array_len(0))
 var tag:="archive" if m.archive else "engine"
 place(m.nodes[2].p);await frames(3)
 for rotor in m.rotors:check(MeshBuilder.clears_route(m,rotor.get_meta("radius"),rotor.basis),"Rotor walkway clearance")
 var prev:Basis=m.rotors[0].basis
 m.advance(1.)
 check(not prev.is_equal_approx(m.rotors[0].basis),"Moving planetarium")
 await view(Vector3(135,93,-54),Machine.CORE,tag)
 await view(Vector3(175,139,16),Machine.CORE,tag+"-orbit")
 await view(Vector3(72.,23.,-20.),Vector3(0,35,143),tag+"-rise")
 await view(Vector3(91.,66.,27.),Vector3(0,42,146),tag+"-inside")
 await view(Vector3(-128,-24,-117),Machine.CORE,tag+"-back")
 await view(Vector3(-7.,5.,28.),Vector3(0,17,106),tag+"-hall")
 var hall:Vector3=m.nodes[5].p.lerp(m.nodes[6].p,.06)
 await view(hall+Vector3.UP*2.1,m.nodes[6].p+Vector3.UP*4.,tag+"-vault")
 await view(Vector3(29.,72.,68.),Machine.CORE,tag+"-core")
 w.camera.make_current()

 var clone:=Machine.new()
 clone.generate(f.Regions.CONTACTS[c])
 check(clone.nodes==m.nodes and clone.circuit==m.circuit,"Stable layout and socket order")
 check(not f.Regions.ISLANDS.has(c) and c in f.avionics.chart_contacts(f.avionics.sector),"Free standing atlas location")
 w.set_physics_process(false)
 for span in m.spans:
  if span.kind=="lift":continue
  for p in span.points:check(not floor_hit(p,.78,.84).is_empty(),"Floor under walk")
  for reverse in [false,true]:check(traverse(span,reverse),"Walk %d"%span.a)
 w.set_physics_process(true)
 place(m.nodes[3].p);await frames(3)
 tap(JOY_BUTTON_X);await frames(2)
 check(not h.riding and m.destination==2,"Cold lift directs pilot to ignition")
 h.store.writable=false;h.store.error="Test failure"
 await use(m,2)
 check(m.power==0 and not h.store.relics.has(m.key),"Power rolls back on failed save")
 h.store.writable=true
 for deck in m.decks:
  var first:=maxi(0,deck*2-1)
  if deck>0:
   await use(m,m.circuit[first+1])
   check(m.power==first and m.destination==m.circuit[first],"Second socket waits for the first")
  for step in range(first,deck*2+1):
   var relay:=m.circuit[step]
   if step==1:
    place(m.nodes[5].p);face(m.frame.to_global(m.nodes[7].p))
    await frames(8);h.message_time=0;await frames(2);await shot(tag+"-relay")
   await use(m,relay)
   check(m.power==step+1 and m.lights[step].visible,"Powered %d"%step)
   if step==0:
    await use(m,relay);check(m.power==1,"No duplicate link")
  if deck==1:
   # Run the normal HUD refresh while the deck map owns input.
   h.set_physics_process(true);h._open_walk_menu();await frames(4)
   check(not h.echo_hud.visible,"No visor markers over deck map")
   h.set_physics_process(false)
   var pc=h.computer
   check(pc.visible and pc.page==pc.PORT_MAP and pc.port_chart.trail==m,"Deck map")
   var idx:int=pc.items.find_custom(func(row):return row.id=="trail-crown")
   if idx>=0:
    pc.select(idx);await frames(3);await shot(tag+"-map");pc.activate();await frames(2)
    check(m.destination==m.stops.crown and m.next_step.is_finite(),"Crown navigation")
   else:
    check(false,"Missing crown");pc.close()
  if deck<m.decks-1:
   var stop:int=m.floors[deck][3]
   await take_lift(m,stop)
   if deck==0:
    await take_lift(m,stop+1)
    await take_lift(m,stop)
 check(m.complete() and m.fold_light.visible,"Completed circuit")
 await view(m.nodes[-1].p.lerp(m.nodes[-2].p,.45)+Vector3.UP*2.,m.nodes[-1].p+Vector3.UP*3.,tag+"-fold")
 w.camera.make_current()
 await use(m,m.stops.crown)
 check(m.frame.to_local(w.global_position).distance_to(m.nodes[1].p)<.3,"Fold to dock")
 await use(m,1)
 check(m.frame.to_local(w.global_position).distance_to(m.nodes[-1].p)<.3,"Fold to crown")
 await scan_samples({m.key:m.nodes[-1].p})
 var reload:=preload("res://scripts/layout_store.gd").new()
 reload.directory=h.store.directory;reload.load_home("trial");clone.sync(reload.relics)
 check(reload.writable and reload.berth==site and clone.complete(),"Berth and circuit persisted")
 reload.load_home("other");clone.sync(reload.relics)
 check(clone.power==0,"Circuit isolated per profile")
 await board_lift(false)

func board_lift(exit:bool) -> void:
 w.position=h.studio.exit_lift.position+Vector3.UP*.065
 w.velocity=Vector3.ZERO;await frames(3)
 check(h._station()=="dock_lift","Boarding platform accessible")
 tap(JOY_BUTTON_X)
 for i in 109:h._physics_process(1./60.)
 await frames(4)
 check(h.outside==exit and not h.riding and h.studio.exit_lift.visible,"Boarding lift leaves and returns")

func approach(site:int) -> void:
 var id:int=f.Regions.BERTH_CONTACT[site]
 var spec:Dictionary=f.Regions.CONTACTS[id]
 f.reset(f.Regions.CONTACTS[f.Regions.GATE_CONTACT[spec.sector]].site)
 f.mode=f.Mode.FLYING;f.location+=Vector3.UP*70.
 var freight=h.computer.captain_freight
 var relay=freight.transit
 relay.waypoints=true
 var last:int=f.Regions.GATE_CONTACT[spec.sector]
 var leg:={"port":last,"target":last,"departed":1}
 check(f.autopilot.engage(f,id),"Plot machine")
 var pose:Dictionary=relay.sample(f,false)
 check(not pose.pilot and pose.waypoint.engaged,"No invented freight destination")
 relay.restore_frame(f,leg,pose)
 check(f.autopilot.destination==id,"Shared approach survives handover")
 for step in 3600:
  if not f.autopilot.active():break
  f.autopilot.steer(f,.1)
 check(f.in_approach(site) and f.avionics.target==id and not f.autopilot.active(),"Arrive above relic")
 check(f.hits_structure(f.BERTHS[site]+Machine.CORE,f.BERTHS[site]+Machine.CORE),"Spindle excludes hull")
 f.interact()
 check(f.mode==f.Mode.LANDING,"Assisted approach")
 for step in 360:
  if f.mode!=f.Mode.LANDING:break
  f.tick(1./30.,Vector2.ZERO,0.,0.,Vector2.ZERO,false)
 check(f.mode==f.Mode.BERTH and f.berth==site,"Touch down without clearance")
 check(h.computer.freight_port()==-1 and id not in f.Regions.PORT_CONTACT,"Landing is outside the port economy")
 var parked:Dictionary=relay.sample(f,false)
 check(not parked.pilot and not parked.waypoint.engaged,"Relic anchorage checkpoint")
 f.reset(f.Regions.CONTACTS[last].site)
 relay.restore_frame(f,leg,parked)
 check(f.mode==f.Mode.BERTH and f.berth==site,"Resume at the machine")

func use(m:Machine,id:int) -> void:
 place(m.nodes[id].p);await frames(3)
 check(h._station()=="machine/"+str(m.nodes[id].kind),"Prompt "+str(id))
 tap(JOY_BUTTON_X);await frames(2)

func take_lift(m:Machine,id:int) -> void:
 await use(m,id)
 check(h.riding and w.stationary and m.plate.visible,"Board lift "+str(id))
 var a:Vector3=m.nodes[id].p
 var b:Vector3=m.nodes[m.lifts[id]].p
 for i in 54:h._physics_process(1./60.)
 check(m.frame.to_local(w.global_position).distance_to(a.lerp(b,.5))<1.2,"Between landings")
 for i in 54:h._physics_process(1./60.)
 await frames(3)
 check(not h.riding and not w.stationary and m.frame.to_local(w.global_position).distance_to(b)<.3,"Disembark "+str(id))
