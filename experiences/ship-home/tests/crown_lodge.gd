# SPDX-License-Identifier: GPL-3.0-or-later
extends "root_archipelago.gd"
const Plan=preload("res://scripts/crown_plan.gd")

func run() -> void:
 await prepare_islands()
 h.set_physics_process(true)
 f.reset(12);h.store.berth=12;h._outside(true)
 var lodge=f.lodge
 var g=h.region_session.garden
 var pc=h.computer
 formation=lodge.trail
 check(f.lodge_berth==12 and h.passage_site()==9 and h.echoes.on_crown(),"Crown approach")
 place(Plan.HALL);await frames(8)
 check(not f.hits_structure(f.BERTHS[12]+Vector3.UP*65.,f.BERTHS[12]+Vector3.UP*8.),"Landing clearance")
 w.set_physics_process(false)
 for segment in formation.spans:
  for foot:Vector3 in segment.points:
   if segment.b!=formation.stops["-5"]:check(g.safe(g.xz(foot)),"No hunt spawns on walk "+str(foot))
   var hit:=floor_hit(foot)
   check(not hit.is_empty() and absf(formation.frame.to_local(hit.position).y-foot.y)<.245,"Deck "+str(foot))
  for reverse in [false,true]:
   check(traverse(segment,reverse),"Passage "+str(segment.a)+" to "+str(segment.b)+" "+str(reverse))
 w.set_physics_process(true)
 place(Plan.HALL);await frames(5)
 h._open_walk_menu();await frames(2)
 check(pc.visible and pc.page==pc.PORT_MAP,"Map opens")
 var idx:int=pc.items.find_custom(func(row):return row.id=="crown-3")
 check(idx>=0,"Watch tree on chart")
 if idx>=0:pc.select(idx);pc.activate();await frames(2)
 check(h.echoes.tracked==-3 and not pc.visible,"Guidance selected")
 place(Plan.STOPS[-2][1]);await frames(8)
 check(h._station()==lodge.HUNTS,"Guild clerk")
 tap(JOY_BUTTON_X);check(pc.visible and pc.page==pc.BOARD,"Local contracts");pc.close()
 place(Plan.STOPS[-4][1]);await frames(7)
 check(h._station()==lodge.FOOD,"Quartermaster")
 tap(JOY_BUTTON_X);check(pc.visible and pc.page in [pc.WAREHOUSE,pc.SHARED_FREIGHT],"Provisions");pc.close()
 place(Plan.STOPS[-3][1]);await frames(8)
 check(h._station()==lodge.FIND,"Lookout")
 tap(JOY_BUTTON_X);check(h.echoes.tracked==-5,"Fen trail when no blooms")
 g.kills=3;await frames(5)
 check(lodge.bulbs[2].visible and not lodge.bulbs[3].visible,"Count lamps")
 check(g.spawn(Vector3(98,0,40),true) and g.spawn(Vector3(-38,0,-12),true),"Two buds in the fen")
 await frames(7)
 tap(JOY_BUTTON_X);check(h.echoes.tracked==g.serial,"Nearest bloom")
 check(g.entities.size()==2 and g.buds==2,"Observation leaves loot untouched")
 await scan_samples({"crown-raven":lodge.PERCH+Vector3(-2.3,0,-1.63),"crown-guild":Plan.HALL,"crown-beacon":Plan.WATCH,"crown-stores":Plan.STORES,"crown-cap":Plan.GATE+Vector3(3,0,-1.927)},lodge.parent)
 h._outside(false)
 check(not lodge.active,"No active lodgers after boarding")
 print("CROWN LODGE ", "PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)
