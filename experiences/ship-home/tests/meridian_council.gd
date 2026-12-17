# SPDX-License-Identifier: GPL-3.0-or-later
extends "root_archipelago.gd"
const Court=preload("res://scripts/meridian_plan.gd")
const Transit=preload("res://scripts/public_line.gd")

func run() -> void:
 await prepare_islands()
 h.set_physics_process(true)
 var pc=h.computer
 f.reset(10);h.store.berth=10;h._outside(true)
 formation=f.trails[10]
 var council=f.council
 var world=f.avionics.world
 check(f.council_berth==10 and h.passage_site()==19 and f.avionics.sector==1,"Capital berth")
 for key in ["council","records","envoys","iris","pool"]:
  check(formation.stops.has(key),"Destination "+key)
 place(Court.DESK);await frames(7)
 check(h._station()=="assembly_board","Registrar")
 tap(JOY_BUTTON_X);check(pc.visible and pc.page==pc.BOARD,"Local missions");pc.close()
 place(Court.RECORDS);await frames(8)
 check(h._station()=="archive_exchange","Archive clerk")
 tap(JOY_BUTTON_X);check(pc.page in [pc.WAREHOUSE,pc.SHARED_FREIGHT],"Survey freight");pc.close()
 var found:=[]
 for i in 3:
  place(Court.FORUM+Vector3.RIGHT*(i-1)*3.58);await frames(7)
  check(h._station()=="delegation/"+str(i),"Delegate "+str(i))
  tap(JOY_BUTTON_X)
  check(pc.visible and pc.page==pc.LOCAL and pc.items.size()>0,"Open island directory")
  for row in pc.items:
   if not row.has("peer"):continue
   check(world.R.CONTACTS[row.peer].sector==i and row.peer not in found,"Unique region")
   found.append(row.peer)
   if row.peer==14:
    pc.select(pc.items.find(row));pc.activate()
    check(f.avionics.target==14,"Course to Glass Atoll")
  pc.close()
 check(found.size()==world.League.FOUNDERS.size(),"All founding islands")
 await scan_samples({"meridian-hall":Court.DESK+Vector3.RIGHT,"meridian-records":Court.RECORDS+Vector3.BACK,"meridian-flags":Court.FORUM,"meridian-orrery":Court.ORBIT+Vector3.RIGHT*4.29,"iris-pier":Court.PIER},council.parent)
 h.kit.select_slot(0)
 place(Court.PIER);await frames(8)
 check(h.nearby_pier()==Transit.IRIS and h._station()=="ferry_pier","Pier 04")
 check(Transit.path_between(0,19).is_empty() and Transit.path_between(19,14)==[19,14],"Keep regional lines separate")
 var price:=Transit.FARE*2
 world.ports["19"].credits+=world.captain_credits-price;world.captain_credits=price
 var fuel:float=f.avionics.fuel
 tap(JOY_BUTTON_X)
 check(pc.visible and pc.page==pc.PASSAGE and pc.items.size()==1 and pc.items[0].id=="to-14","Only reachable destinations")
 tap(JOY_BUTTON_B)
 check(world.passage.get("phase")=="booked" and world.captain_credits==0,"Return ticket")
 for leg in 2:
  if leg==1:tap(JOY_BUTTON_X)
  var origin:=19 if leg==0 else 14
  if Transit.wait_at(origin,world.now,Transit.IRIS)>0:tap(JOY_BUTTON_B)
  tap(JOY_BUTTON_B)
  if not Transit.travelling(world.passage):
   check(false,"Board Iris "+str(leg)+" "+pc.action.text);break
  var arrival:int=(world.passage.leg+1)*Transit.LEG
  check(h.visit_berth()==-1 and h.ferry.line_id==Transit.IRIS,"In the correct saloon")
  world.advance(arrival-46-world.now,1);h.ferry.tick(true);await frames(8)
  var foot:Vector3=h.ferry.to_local(w.global_position)
  check(foot.y>-.15 and foot.y<.45 and absf(foot.x)<2.,"Moving cabin")
  if not leg:
   check(h.store.save(h.rows),"Save in flight");h._load_profile("trial");h._pause(false)
   world=f.avionics.world
   check(h.ferry.line_id==Transit.IRIS and h.visit_berth()==-1 and f.berth==10,"Resume aboard Iris")
  world.advance(arrival-world.now,1);h.ferry.tick(true)
  tap(JOY_BUTTON_BACK);pc.update_dispatch();tap(JOY_BUTTON_B);await frames(6)
  check(h.passage_site()==(14 if not leg else 19) and h.nearby_pier()==Transit.IRIS and f.berth==10,"Land on the correct quay")
  if not leg:
   check(not council.active,"Leave the council")
   formation=f.trails[15]
   place(f.atoll.Plan.BAKERY);await frames(8)
   tap(JOY_BUTTON_X)
   if h.pressing=="bread_exchange":await frames(20) # Let the pilot reach the counter.
   check(pc.visible and pc.page==pc.LOCAL and pc.local_port()==14,"Visitor sees the local bakery")
   pc.close();place(Court.QUAY);await frames(8)
 check(world.passage.is_empty() and world.captain_credits==0 and f.avionics.fuel==fuel,"One return fare, no fuel")
 h._outside(false)
 print("MERIDIAN COUNCIL: ","PASS" if errors.is_empty() else errors)
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)
