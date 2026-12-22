# SPDX-License-Identifier: GPL-3.0-or-later
extends "root_archipelago.gd"
const City=preload("res://scripts/city_formation.gd")

func run() -> void:
 await prepare_islands()
 if OS.get_environment("SHIP_CITY_RECIPES")=="1":check_frontier()
 for site in [15,14,19]:await explore(site)
 print("CITY ", "PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func check_frontier() -> void:
 var forms:Dictionary={}
 var signatures:Dictionary={}
 for i in 96:
  var identity:="frontier-test/%d"%i
  var terrain:=[152.+45.*City.Seed.sample(identity+"/r"),TAU*City.Seed.sample(identity+"/a"),"mesa"]
  var plan:=City.new();plan.build(identity,f.coast,terrain)
  check(City.enabled(identity,"mesa",true) and plan.valid(),"Reachable recipe "+identity)
  forms[plan.motif]=true
  var fingerprint:=""
  for road in plan.streets:fingerprint+="1" if road.intact else "0"
  signatures[fingerprint]=true
  for span in plan.spans:
   var previous:Vector3=span.points[0]
   for p in span.points:
    var d:Vector3=p-previous
    check(absf(d.y)<=.55*Vector2(d.x,d.z).length()+.001,"Usable slope "+identity)
    previous=p
 check(forms.size()==3 and signatures.size()>3,"Frontier variation")
 print("96 frontier plans / ",forms.size()," kits / ",signatures.size()," street patterns")

func explore(site:int) -> void:
 f.reset(site);h._outside(true);await frames(4)
 formation=f.trails[site]
 var city:=formation as City
 var c:int=f.Regions.BERTH_CONTACT[site]
 var habitat=f.climates[c]
 f.avionics.orbit_time=fposmod(16.-habitat.phase,24.)*habitat.period/24.
 f.update_air(f.location)
 var copy:=City.new();copy.build(city.key,f.coast,f.Regions.ISLANDS[c])
 check(city.valid() and city.nodes==copy.nodes and city.streets==copy.streets and city.spans==copy.spans,"Stable street plan")
 var top:Vector3=city.nodes[city.stops.skywalk].p
 var origin:=city.origin
 var archive:Vector3=city.nodes[city.stops.archive].p
 var gallery:Vector3=city.nodes[city.stops.gallery].p
 var echo:Vector3=city.nodes[city.stops.echo].p
 check(city.nearest(gallery)==city.stops.gallery and city.nearest(gallery-Vector3.UP*city.STOREY)!=city.stops.gallery,"Separate levels")
 check(f.chart_islands[c].size()==4,"District on sector chart")
 var site_pos:Vector3=f.to_local(city.frame.to_global(archive))
 check(f.hits_structure(site_pos+Vector3.UP*40.,site_pos-Vector3.UP*5.),"City blocks ships")
 check(not f.hits_structure(f.BERTHS[site]+Vector3.UP*65.,f.BERTHS[site]+Vector3.UP*8.),"Clear final")
 var misses:=0
 w.set_physics_process(false)
 for span in city.spans:
  for p in span.points:
   var contact:=floor_hit(p,.72,.68)
   if contact.is_empty() or absf(city.frame.to_local(contact.position).y-p.y)>.29:
    if misses<2:print("Miss ",city.key," ",span.kind," ",p," height ",city.frame.to_local(contact.position).y if not contact.is_empty() else -99.)
    misses+=1
  for reverse in [false,true]:check(traverse(span,reverse),"Walk "+city.key+" "+str(span.a)+" / "+str(span.b)+" "+str(reverse))
 for line in city.gap_lines:
  check(floor_hit(line[0].lerp(line[1],.5),.8,1.2).is_empty(),"Physical break")
 w.set_physics_process(true)
 print(city.key," lots ",city.lots.size()," spans ",city.spans.size()," gaps ",city.gap_lines.size()," misses ",misses," verts ",f.chart_islands[c].back().surface_get_array_len(0))
 check(misses==0,"Walkable links")
 w.camera.make_current()
 place(origin);await frames(5);h._open_walk_menu();await frames(3)
 var pc=h.computer
 check(pc.visible and pc.page==pc.PORT_MAP and pc.port_chart.trail==city,"Open district")
 var idx:int=pc.items.find_custom(func(row):return row.id=="trail-skywalk")
 check(idx>=0,"Bridge available")
 if idx>=0:
  pc.select(idx);await frames(3);await shot("map-"+city.key)
  pc.activate();await frames(3)
  check(city.destination==city.stops.skywalk and city.next_step.is_finite(),"Begin guide")
  city.update_guide(top);check(city.destination==-1,"Reached the skywalk")
 else:pc.close()
 var targets:={city.ECHOES[city.motif]:echo}
 if site==15:
  targets["echo-script"]=archive;targets["echo-chime"]=gallery
 await scan_samples(targets)
 if site==15:
  await view(archive+Vector3(-.4,1.94,-5.1),archive+Vector3(1.,2.,3.2),"inside")
  await view(top+Vector3(2.,1.8,.3),gallery+Vector3(0.,2.,0.),"crossing")
  w.camera.make_current()
  place(origin-Vector3.BACK*5.4);face(city.frame.to_global(top+Vector3.UP*5.))
  city.track(city.stops.skywalk,origin);h.kit.tick(.02);h.echo_hud.refresh()
  Input.action_press("walk_forward");Input.action_press("walk_key_forward")
  await frames(27);await shot("walk")
  Input.action_release("walk_forward");Input.action_release("walk_key_forward")
 var at:=origin+Vector3(0.,0.,city.stride*(city.rows-1)*.5)
 await view(at+Vector3(-city.wing*28.-43.,44.,-79.),at+Vector3.UP*6.,city.key)
 await view(origin+Vector3(1.8,2.4,5.),top+Vector3.UP*2.,"avenue-"+city.key)
 h._outside(false)
