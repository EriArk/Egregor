# SPDX-License-Identifier: GPL-3.0-or-later
extends "root_archipelago.gd"
const Hollow=preload("res://scripts/hollow_formation.gd")

func run() -> void:
 await prepare_islands()
 for site in [18,11,10]:await descend(site)
 print("HOLLOW ", "PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func descend(site:int) -> void:
 f.reset(site);h._outside(true)
 formation=f.trails[site]
 var plan:=formation as Hollow
 var c:int=f.Regions.BERTH_CONTACT[site]
 var climate=f.climates[c]
 f.avionics.orbit_time=fposmod(13.-climate.phase,24.)*climate.period/24.
 f.update_air(f.location)
 var copy:=Hollow.new()
 copy.build(plan.key,f.Regions.ISLANDS[c][2])
 check(copy.nodes==plan.nodes and copy.spans==plan.spans and copy.samples==plan.samples,"Stable chamber")
 check(plan.waters.size()==plan.lakes.size() and plan.lakes.size()==(2 if site==18 else 1),"Reservoirs")
 await frames(3)
 w.set_physics_process(false)
 var misses:=0
 for span in plan.spans:
  for p in span.points:
   var hit:=floor_hit(p,1.2,1.2)
   if hit.is_empty() or absf(plan.frame.to_local(hit.position).y-p.y)>.37:
    if misses<2:print("No ground ",plan.key," ",p)
    misses+=1
   if p.y< -1.6:check(plan.below_shore(p),"No overboard recall "+str(p))
  for reverse in [false,true]:check(traverse(span,reverse),"Walk "+plan.key+" "+str(span.a)+" / "+str(span.b)+" "+str(reverse))
 check(misses==0,"Footing "+str(misses))
 print(plan.key," length ",plan.length," depth ",plan.depth," spans ",plan.spans.size()," misses ",misses)
 var deep:Vector3=plan.point(.6,plan.lakes[0].x)
 check(not plan.below_shore(Vector3(deep.x,-2.,deep.z)) and not plan.below_shore(deep-Vector3.UP*4.),"Rescue above or below cavern")
 var above:=Vector3(deep.x,0.,deep.z)
 check(plan.nearest(above) in [plan.stops.east,plan.stops.west],"No route through a roof")
 check(plan.nearest(deep)==plan.stops.pool,"Track the lower layer")
 var roof:=floor_hit(deep,plan.roof(.6,plan.lakes[0].x).y-deep.y+1.,-4.)
 check(not roof.is_empty(),"Stone roof")
 for threshold in [plan.stops.west,plan.stops.east]:
  for dx in [-2.,0.,2.]:
   var at:Vector3=plan.nodes[threshold].p+Vector3(dx,-5.3,-10.)
   var open:=floor_hit(at,15.,.8)
   check(not open.is_empty() and absf(plan.frame.to_local(open.position).y-at.y)<.1,"Open shore slot")
 check(not f.hits_structure(f.BERTHS[site]+Vector3.UP*65.,f.BERTHS[site]+Vector3.UP*8.),"Clear landing")
 w.set_physics_process(true)
 place(plan.PAD+Vector3(-1.,0.,-5.));w.camera.make_current()
 await frames(4)
 h._open_walk_menu();await frames(3)
 var pc=h.computer
 check(pc.visible and pc.page==pc.PORT_MAP and pc.port_chart.trail==plan,"Open island map")
 var idx:int=pc.items.find_custom(func(item):return item.id=="trail-pool")
 check(idx>=0,"Lake selected")
 if idx>=0:
  pc.select(idx);await frames(3);await shot("map-"+plan.key)
  pc.activate();await frames(3)
  check(plan.destination==plan.stops.pool and plan.next_step.is_finite(),"Track underground")
  plan.update_guide(deep);check(plan.destination==-1,"Arrive at lake")
 else:pc.close()
 place(deep);await frames(3)
 h.set_physics_process(true);await frames(6);h.set_physics_process(false)
 check(plan.frame.to_local(w.global_position).distance_to(deep)<1.,"Stay below ground")
 if site==10:
  await scan_samples({"lantern-cap":plan.point(-.625,plan.length*.41),"spring-eye":plan.point(.396,plan.lakes[0].x),"choir-stone":plan.point(0.,plan.length*.96)})
  await view(Vector3(-35.,4.,41.),Vector3(-35.,-4.,25.),"gates")
  w.camera.make_current()
  place(plan.point(.55,plan.length*.38));face(plan.frame.to_global(plan.point(-.10,plan.length*.66)+Vector3.UP*4.))
  plan.track(plan.stops.column,plan.frame.to_local(w.global_position))
  h.kit.tick(.02);h.echo_hud.refresh()
  await frames(10);h.echo_hud.refresh();await shot("walk")
  await view(plan.point(.6,-12.)+Vector3.UP*2.,plan.point(.6,14.)+Vector3.UP*3.,"threshold")
 await view(plan.point(.28,plan.length*.32)+Vector3.UP*4.8,plan.point(.0,plan.length*.72)+Vector3.UP*3.,plan.key)
 await view(plan.point(-.47,plan.lakes[0].x)+Vector3.UP*1.8,plan.point(.54,plan.lakes[0].x+10.)+Vector3.UP*3.5,"water-"+plan.key)
 h._outside(false)
