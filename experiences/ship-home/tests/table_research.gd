# SPDX-License-Identifier: GPL-3.0-or-later
extends "root_archipelago.gd"
const Campus=preload("res://scripts/table_plan.gd")

func run() -> void:
 await prepare_islands()
 h.set_physics_process(true)
 var pc=h.computer
 f.reset(3);h.store.berth=3;h._outside(true)
 formation=f.trails[3]
 var lab=f.research
 check(f.research_berth==3 and h.passage_site()==8 and f.avionics.sector==0,"Table berth")
 place(Campus.POOL)
 await frames(6)
 check(not f.hits_structure(f.BERTHS[3]+Vector3.UP*65.,f.BERTHS[3]+Vector3.UP*8.),"Pad approach")
 w.set_physics_process(false)
 for span in formation.spans:
  for p in span.points:
   var hit:=floor_hit(p)
   check(not hit.is_empty() and absf(formation.frame.to_local(hit.position).y-p.y)<.27 and hit.normal.y>.86,"Floor "+str(p))
  for reverse in [false,true]:check(traverse(span,reverse),"Walk "+str(span.a)+" / "+str(span.b)+" "+str(reverse))
 w.set_physics_process(true)
 place(Campus.POOL);await frames(6)
 h._open_walk_menu();await frames(3)
 check(pc.page==pc.PORT_MAP and pc.items.filter(func(row):return row.has("stop")).size()==5,"Five destinations")
 var idx:int=pc.items.find_custom(func(row):return row.id=="trail-scope")
 if idx>=0:pc.select(idx);pc.activate();await frames(3)
 check(formation.destination==formation.stops.scope and formation.next_step.is_finite(),"Directions to telescope")
 place(Campus.SCOPE);await frames(8)
 check(h._station()=="sky_index","Telescope controls")
 tap(JOY_BUTTON_X)
 check(pc.visible and pc.page==pc.LOCAL and pc.items.size()>1,"Sky table")
 var found:=[]
 for row in pc.items:
  if not row.has("peer"):continue
  var peer:int=row.peer
  check(peer not in found and peer!=8 and f.Regions.CONTACTS[peer].sector==0,"Nearby ports only")
  found.append(peer)
  if peer==9:pc.select(pc.items.find(row));pc.activate()
 check(f.avionics.target==9 and 0 in found and 1 in found and 10 in found,"Course to Crown Isle")
 pc.close()
 var before:float=lab.azimuth.rotation.y
 await frames(12)
 check(absf(lab.azimuth.rotation.y-before)>.001,"Scope turns toward target")
 place(Campus.LAB);await frames(7)
 check(h._station()=="sample_exchange","Field laboratory")
 tap(JOY_BUTTON_X);check(pc.page in [pc.WAREHOUSE,pc.SHARED_FREIGHT],"Sample stock");pc.close()
 place(Campus.TANK);await frames(7)
 check(h._station()=="ray_atlas","Aquarium")
 tap(JOY_BUTTON_X);check(pc.visible and pc.page==pc.BOARD and pc.desk.selected==2,"Gallery research offers");pc.close()
 await scan_samples({"table-lens":Campus.SCOPE+Vector3.RIGHT*1.33,"table-bloom":Campus.FLOWER+Vector3.BACK,"table-slides":Campus.LAB+Vector3(1.692,0,1.),"table-rays":Campus.TANK+Vector3.RIGHT*1.23},lab.parent)
 h._outside(false)
 check(not lab.active,"Off-duty on departure")
 print("TABLE RESEARCH ", "PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)
