# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_machine.gd"
const Dig=preload("res://scripts/cluster_fields.gd")
const Regions=preload("res://scripts/egregore_regions.gd")

func run()->void:
 var first:=Regions.PORT_CONTACT.size()+Regions.Relics.SITES.size()
 var seeded:=Regions.Clusters.build(Regions.fixed_contacts,first)
 check(seeded==Regions.clusters,"Deterministic registry")
 check(Regions.BERTH_CONTACT.slice(20,24)==[39,40,41,42],"Earlier relic ids")
 for n in 100:
  var build:=Regions.Clusters.build(Regions.fixed_contacts,first,str(n))
  check(build.contacts.size()==8 and build.entries.size()==24,"Both reservations "+str(n))
  var chart:=Regions.fixed_contacts.duplicate()
  for row:Dictionary in build.contacts:
   check(Regions.Clusters.clear_slot(chart,row.sector,row.p),"Clear flight volume")
   chart.append(row)
   var site:=Dig.new()
   site.generate(row)
   check(site.navigable(),"Return without power "+row.stream)
   site.spans.pop_back()
   check(not site.navigable(),"Reject a broken walking loop")
 await prepare_islands()
 check(f.digs.size()==8,"All sites installed")
 for site in f.digs:await visit(site)
 print("CLUSTERS ", "PASS" if errors.is_empty() else str(errors).left(700))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func visit(site:Dig)->void:
 var slot:int=h.store.BERTH_KEYS.find(site.key)
 formation=site
 approach(slot)
 h.store.berth=slot
 var id:int=Regions.BERTH_CONTACT[slot]
 var item:Dictionary=Regions.CONTACTS[id]
 check(item.site==slot and item.key==site.key and id in f.avionics.chart_contacts(item.sector),"Atlas selection "+site.key)
 await board_lift(true)
 check(h.island_trail()==site,"Board at strata")
 var tag:=site.key
 print("STRATA ",tag," ",item.name," ",slot)
 if not item.mirror:
  await view(Vector3(141,92,-8),Dig.HUB+Vector3.UP*12.,tag+"-sky")
  await view(Vector3(-33,24,-28),Dig.HUB+Vector3.UP*11.,tag+"-pier")
  await view(Vector3(13,6,56),Dig.HUB+Vector3.UP*15.,tag+"-hall")
 w.camera.make_current()
 w.set_physics_process(false)
 for edge in site.spans:
  check(traverse(edge,false) and traverse(edge,true),"Walk both directions "+tag+"/"+str(edge.a))
 w.set_physics_process(true)
 var nest:Vector3=site.nodes[site.habitat].p
 place(nest);await frames(3)
 h._physics_process(.016)
 check(h.wildlife.group!=null and h.wildlife.grid_id==site.key+"/garden","Local habitat")
 if not item.mirror:
  var path:Vector3=site.nodes[site.circuit[0]].p-site.nodes[1].p
  await view(site.nodes[1].p+path*.12+Vector3.UP*2.,site.nodes[site.circuit[0]].p+Vector3.UP*6.,tag+"-arch")
  await view(nest+site.outward(site.habitat).cross(Vector3.UP)*6.+Vector3.UP*2.75,site.marker(site.habitat),tag+"-relic")
 await view(nest-site.outward(site.habitat)*9.+Vector3.UP*3.,nest+Vector3.UP,tag+"-field")
 w.camera.make_current()
 check(not site.complete() and not site.relic.visible,"Core waits for both strata")
 await use(site,site.stops.crown)
 check(site.destination==site.circuit[0],"Clue points to missing layer")
 for j in 2:
  var at:=site.circuit[j]
  var p:Vector3=site.nodes[at].p
  place(p);await frames(3);h._physics_process(.016)
  check(site.inside(p)==j and site.inside(p+Vector3.UP*7.)<0,"Bounded field")
  check((w.field_gravity<1. and w.field_current==Vector3.ZERO) if site.laws[j]==0 else (w.field_gravity==1. and w.field_current==Vector3.BACK),"Active field")
  await use(site,at);h._physics_process(.016)
  check(w.field_current==Vector3.ZERO and w.field_gravity==1. and not site.fields[j].visible,"Damping")
  await use(site,at)
  check(site.fields[j].visible and site.inside(p+Vector3.RIGHT*8.1)<0,"Restore and leave")
 if slot==24:
  place(site.nodes[site.stops.gate].p);await frames(3)
  h.set_physics_process(true);h._open_walk_menu();await frames(3)
  var pc=h.computer
  check(pc.visible and pc.port_chart.trail==site,"Strata deck map")
  if pc.visible:
   var choice:int=pc.items.find_custom(func(entry):return entry.stop==site.circuit[1])
   pc.select(choice);await frames(3);await shot("deck-map");pc.activate();await frames(3)
   check(site.destination==site.circuit[1],"Map routes to upper layer")
  h.set_physics_process(false)
  for j in [1,0]:
   place(site.nodes[site.circuit[j]].p)
   h.set_physics_process(true);await frames(10);h.set_physics_process(false)
   check(site.destination==-1,"Arriving clears guide")
   await scan_samples({site.traces[j]:site.nodes[site.circuit[j]].p})
   h._physics_process(.016)
   check(site.relic.visible==(j==0),"Expose after both scans")
  await use(site,site.stops.crown)
  check(h.kit.slot==1,"Resonator offers scanner")
  h._physics_process(.016)
  await scan_samples({site.traces[2]:site.nodes[site.stops.crown].p})
  h._physics_process(.016)
  check(site.complete() and site.gates[0].visible,"Online after three real scans")
  await use(site,site.stops.crown)
  check(site.frame.to_local(w.global_position).distance_to(site.nodes[site.stops.gate].p)<.3,"Exit to pier")
  await use(site,site.stops.gate)
  check(site.frame.to_local(w.global_position).distance_to(site.nodes[site.stops.crown].p)<.3,"Reversible fold")
  var store:=preload("res://scripts/layout_store.gd").new()
  store.directory=h.store.directory;store.load_home("trial")
  site.sync({});site.sync(store.field_scans)
  check(store.writable and store.berth==slot and site.complete(),"Restored on site")
  store.load_home("other");site.sync(store.field_scans)
  check(not site.complete() and not site.relic.visible,"Separate pilot")
 await board_lift(false)
 check(w.field_current==Vector3.ZERO and w.field_gravity==1. and not h.wildlife.group,"No cabin leakage")
