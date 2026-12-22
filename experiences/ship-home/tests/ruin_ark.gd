# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_machine.gd"
const Ark=preload("res://scripts/ruin_ark.gd")

func run() -> void:
 for spec in Ark.Catalog.SITES:
  if not Ark.Catalog.is_ark(spec):continue
  for k in 128:
   var recipe:Dictionary=spec.duplicate()
   recipe.key="test/"+str(k)
   var v:=Ark.new();v.generate(recipe)
   check(v.navigable(),"Safe layout "+str(k))
   for node in v.nodes:check(not v.route(node.p,0).is_empty(),"Route to dock")
   v.spans.pop_back()
   check(not v.navigable(),"Reject cut gallery")
 check(not Ark.Catalog.valid({"vesper-ark":{"habitats":8,"revision":1}}),"Reject unknown floors")
 check(not Ark.Catalog.valid({"brine-ark":{"habitats":1.5,"revision":1}}),"Only whole masks")
 await prepare_islands()
 check(f.arks.size()==2,"Two new sites")
 check(h.store.BERTH_KEYS.slice(20,22)==["meridian-engine","inverted-archive"],"Stable berths")
 for ark in f.arks:await investigate(ark)
 print("ARKS ", "PASS" if errors.is_empty() else str(errors).left(700))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func investigate(m:Ark) -> void:
 var site:int=h.store.BERTH_KEYS.find(m.key)
 var contact:int=f.Regions.BERTH_CONTACT[site]
 print("ARKS ",m.key," / ",m.decks," levels, berth ",site," contact ",contact)
 approach(site)
 h.store.berth=site
 await board_lift(true)
 formation=m
 var twin:=Ark.new()
 twin.generate(f.Regions.CONTACTS[contact])
 check(twin.nodes==m.nodes and twin.circuit==m.circuit,"Repeatable survey")
 check(contact in f.avionics.chart_contacts(f.avionics.sector) and not f.Regions.ISLANDS.has(contact),"Independent orbital site")
 var tag:="brine" if m.reef else "vesper"
 var eye:=Vector3(211,143,-71) if m.reef else Vector3(151,120,-32)
 await view(eye,Ark.BASIN+Vector3.UP*(78. if m.reef else 52.),tag+"-orbit")
 await view(Vector3(-151,83,-49),Ark.BASIN+Vector3.UP*37.,tag+"-west")
 await view(Vector3(0,4,36),Ark.BASIN+Vector3.UP*32.,tag+"-dock")
 await view(Vector3(83.,177.,-37.),Ark.BASIN+Vector3.UP*36.,tag+"-sky")
 w.camera.make_current()
 w.set_physics_process(false)
 for edge in m.spans:
  if edge.kind=="lift":continue
  for point in edge.points:
   if floor_hit(point,.9,1.).is_empty():
    check(false,"Floor gap "+str(edge.a)+" "+str(point));break
  check(traverse(edge,false) and traverse(edge,true),"Gallery "+str(edge.a))
 w.set_physics_process(true)
 # Climb with every habitat asleep. Restore in reverse order.
 for i in m.decks-1:await take_lift(m,m.tier[i].exit)
 place(m.nodes[m.stops.crown].p);await frames(4)
 await use(m,m.stops.crown)
 check(m.destination==m.circuit[0],"Dormant gate guides to a drive")
 h.store.writable=false;h.store.error="Test failure"
 await use(m,m.circuit.back())
 check(m.power==0 and not h.store.relics.has(m.key),"Restore rolls back on failed save")
 h.store.writable=true;h.store.error=""
 for i in range(m.decks-1,-1,-1):
  var level:=m.tier[i]
  await use(m,level.nest)
  check(m.destination==level.pump,"Locate dormant drive")
  check(not m.biology.habitats[i].conduit.visible,"Dormant path unlit")
  await use(m,level.pump)
  if i==0:
   var drive:Vector3=m.nodes[level.pump].p
   var facing:=m.outward(level.pump)
   await view(drive-facing*2.7+Vector3.UP*2.42+facing.cross(Vector3.UP)*2.5,drive+facing*4.+Vector3.UP*2.94,tag+"-drive")
   w.camera.make_current()
  check(m.live(i) and m.power==m.decks-i and m.destination==level.nest,"Power one habitat")
  check(m.places[m.nodes[level.pump].kind].contains(m.nodes[level.nest].name),"Map names the feeding area on this tier")
  var reload:=preload("res://scripts/layout_store.gd").new()
  reload.directory=h.store.directory;reload.load_home("trial");twin.sync(reload.relics)
  check(reload.writable and reload.berth==site and twin.repaired==m.repaired,"Restored tiers persist separately")
  var row:Dictionary=m.biology.habitats[i]
  place(m.nodes[level.nest].p);await frames(3)
  for t in 260:m.habitat_tick(1./60.,w.global_position)
  check(row.visits>0 and row.signal.visible and row.blooms[0].scale.x>.62 and row.conduit.visible and Array(row.nectar).min()<.65,"Feeding and bloom")
  await use(m,level.nest)
  for t in 90:m.habitat_tick(1./60.,w.global_position)
  check(row.call>0. and row.swarm.back().node.position.distance_to(row.perch+Vector3.UP*(2.06 if m.reef else 1.53))<.25,"Perch accessible")
  var p:Vector3=m.nodes[level.nest].p
  var d:=m.outward(level.nest);var side:=d.cross(Vector3.UP)
  if i==m.decks-1:
   await view(p-d*2.+side*2.6+Vector3.UP*2.52,p+d*3.+Vector3.UP*2.09,tag+"-perch")
   await view(p+d*5.4+side*3.4+Vector3.UP*2.2,p+d*1.4+Vector3.UP*1.89,tag+"-canopy")
   await view(p-d*4.+Vector3.UP*5.1,Ark.BASIN+Vector3.UP*(p.y-9.),tag+"-heights")
   w.camera.make_current()
   await scan_samples({m.key+"-fauna":p,m.key+"-flora":p,m.key:m.nodes[m.stops.crown].p})
  if i>0:await take_lift(m,level.entry)
 await view(eye,Ark.BASIN+Vector3.UP*(78. if m.reef else 52.),tag+"-live")
 await view(Vector3(5.5,4.6,60.),Ark.BASIN+Vector3.UP*26.,tag+"-lit")
 w.camera.make_current()
 await use(m,m.stops.gate)
 check(m.frame.to_local(w.global_position).distance_to(m.nodes[m.stops.crown].p)<.32,"Gate to crown")
 await use(m,m.stops.crown)
 check(m.frame.to_local(w.global_position).distance_to(m.nodes[m.stops.gate].p)<.32,"Gate to dock")
 h.set_physics_process(true);h._open_walk_menu();await frames(3)
 var pc=h.computer
 check(pc.visible and pc.port_chart.trail==m,"Habitat deck map")
 if pc.visible:
  var choice:int=pc.items.find_custom(func(item):return item.stop==m.tier[1].nest)
  pc.select(choice);await frames(3);await shot(tag+"-map");pc.activate();await frames(3)
  check(m.destination==m.tier[1].nest,"Route to habitat")
 h.set_physics_process(false)
 var other:=preload("res://scripts/layout_store.gd").new()
 other.directory=h.store.directory;other.load_home("other");twin.sync(other.relics)
 check(twin.power==0,"Separate profile")
 await board_lift(false)
