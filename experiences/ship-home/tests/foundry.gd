# SPDX-License-Identifier: GPL-3.0-or-later
extends "workroom.gd"
const F=preload("res://scripts/foundry.gd")
const R=preload("res://scripts/egregore_regions.gd")

func press(key:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new()
  e.button_index=key;e.pressed=down;root.push_input(e,true)

func walk_in(f,room) -> void:
 h.walker.global_position=room.to_global(Vector3(0,.05,23.19))
 h.walker.velocity=Vector3.ZERO
 check(h._station()=="foundry","Aft workbench accessible")
 room.sync_teams(w,true)
 check(room.foundry.hot.get_child_count()>0,"Dynamic chamber survives batching")
 h._interact()
 check(pc.visible and pc.page==pc.LOCAL and pc.items[pc.index].id=="foundry","Direct entry from deck")
 check(F.available(pc) and pc.freight_port()==R.BERTH_CONTACT[f.berth],"Current ship")

func run() -> void:
 h=load("res://main.tscn").instantiate()
 if shots!="":h.staged_start=true;h.hide()
 root.add_child(h)
 while not h.cabin_ready:await process_frame
 h.show()
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://forge-"+str(Time.get_ticks_usec())
 h._load_profile("local");h._pause(false)
 preload("cargo_fixture.gd").fit(h)
 await process_frame
 h.training.dismiss_intro()
 var f=h.flight
 f.reset(0);h.store.berth=0
 pc=h.computer;w=f.avionics.world
 var hold=h.store.drift
 var caches:=[]
 for field in R.fields:
  for node in field.plan.nodes:
   check(node.get("plating",false)==(field.kind=="wreck"),"Scrap only from wrecks")
   if field.kind=="wreck":caches.append(node)
 var first:Dictionary=caches[0]
 h.store.writable=false
 check(hold.collect(h,first)!="" and hold.stock.is_empty() and hold.deadlines.is_empty(),"Pickup rolls back both items")
 h.store.writable=true
 for i in 4:check(hold.collect(h,caches[i])=="","Collect from distinct caches")
 check(hold.collect(h,first)!="" and hold.stock.hull_scrap==4,"One plate per cooldown")
 pc.open(1,0)
 pick("drift-hull_scrap",true)
 check(pc.page==pc.LOCAL and pc.items[pc.index].id=="foundry","Cargo shortcut")
 pc.leave_page();check(pc.page==1,"Back to cargo");pc.close()
 pc.open_terminal();check(pc.portal.keys.has("foundry"),"Dock service")
 pc.open_service("foundry")
 check(pc.items[pc.index].id=="foundry","Service opens correct desk")
 pc.close()
 h._outside(true)
 var room=f.station_rooms[0]
 walk_in(f,room)
 var port:Dictionary=w.ports["0"]
 var sale:=F.offer(pc,"parts")
 check(sale.has("cr"),"Yard offer")
 if not sale.has("cr"):h._finish_exit(1);return
 await snap("choice")
 press(JOY_BUTTON_BACK)
 check(pc.action.text.begins_with("Confirm sale") and hold.stock.hull_scrap==4,"Sale review")
 press(JOY_BUTTON_A)
 check(pc.confirmation.is_empty() and hold.stock.hull_scrap==4,"Cancel sale")
 var before:int=port.stock[1]
 port.stock[1]=31
 check(F.offer(pc,"parts").has("reason") and "changed" in F.commit(pc,sale),"Output storage and stale bid")
 port.stock[1]=before
 var funds:int=port.credits
 port.credits=0
 check(F.offer(pc,"parts").has("reason"),"Yard budget")
 port.credits=funds
 var meal:int=port.stock[0]
 port.stock[0]=1
 check(F.offer(pc,"parts").has("reason"),"Full shift required")
 port.stock[0]=meal
 var snapshot:Dictionary=w.snapshot()
 h.store.writable=false
 check("changed" in F.commit(pc,sale) and snapshot==w.snapshot(),"Locked save blocks sale")
 h.store.writable=true
 var original:Array=h.rows
 h.rows=[{}]
 check("failed" in F.commit(pc,sale) and snapshot==w.snapshot() and hold.stock.hull_scrap==4,"Rollback on write failure")
 h.rows=original
 pc.draw_selection();pc.activate();pc.activate()
 check(hold.stock.hull_scrap==2 and port.has("melt") and F.offer(pc,"parts").has("reason"),"One mould at a time")
 if not port.has("melt"):h._finish_exit(1);return
 if port.melt.kind!="spare":check(false,"Expected a personal spare");h._finish_exit(1);return
 check(F.offer(pc,"collect").has("reason") and w.valid_save(w.snapshot()),"No early spares")
 pc.close();room.sync_teams(w,true)
 check(room.foundry.hot.visible and not room.foundry.billet.visible,"Hot furnace")
 if shots!="":
  h.walker.global_position=room.to_global(Vector3(2.4,.04,21.6))
  var lens:=Camera3D.new();room.add_child(lens)
  lens.position=Vector3(1.03,1.36,21.77);lens.fov=41.;lens.look_at(room.to_global(Vector3(0,.94,24.35)))
  lens.make_current();h.game_hud.hide()
  await snap("bench")
  lens.queue_free();h.walker.camera.make_current();h.game_hud.show()
 var due:int=port.melt.due
 h._outside(false);h._load_profile("local");h._pause(false);w=f.avionics.world;hold=h.store.drift
 port=w.ports["0"]
 check(port.has("melt") and port.melt.due==due and hold.stock.hull_scrap==2,"Saved melting order")
 w.advance(due-w.now,2)
 var from_hold:int=hold.stock.get("spares",0)
 f.reset(2)
 check(F.offer(pc,"collect").has("reason"),"Pickup is bound to the original yard")
 f.reset(0);pc.open_deck_station("foundry")
 var pickup:=F.offer(pc,"collect")
 check(pc.action.text=="Collect drive spares","Collection available")
 pc.activate()
 check(hold.stock.get("spares",0)==from_hold+1 and not port.has("melt") and "changed" in F.commit(pc,pickup),"Single pickup")
 port.stock=[6,22,0]
 var credits:int=w.captain_credits
 var delivered:int=port.batches
 var inputs:int=port.stock[0]
 var previous_due:int=port.batch_due
 var parts:=F.offer(pc,"parts")
 if parts.has("reason"):check(false,parts.reason);h._finish_exit(1);return
 pc.draw_selection();pc.review_parts();pc.activate()
 check(w.captain_credits==credits+parts.cr and port.stock[0]==inputs-2 and hold.stock.hull_scrap==0,"Local payment and reservation")
 check(port.has("melt") and w.valid_save(w.snapshot()),"In-flight reservation saves")
 var bad:Dictionary=w.snapshot()
 bad.ports["0"].stock[1]=30
 check(not w.valid_save(bad),"Reject overbooked line")
 bad=w.snapshot();bad.ports["0"].melt.due=w.now+31
 check(not w.valid_save(bad),"Reject invalid deadline")
 var sample:int=port.stock[2]
 w.advance(maxi(30,previous_due-w.now),2)
 check(port.melt.kind=="assembling" and port.batch_due>w.now and port.stock[2]==sample,"Real assembly after the current shift, samples untouched")
 var finished:int=port.batch_due
 check(w.valid_save(w.snapshot()) and h.store.save(h.rows),"Assembly checkpoint")
 h._load_profile("local");h._pause(false);w=f.avionics.world;port=w.ports["0"]
 w.advance(finished-w.now-1,1)
 var components:int=port.stock[1]
 check(port.has("melt") and port.batches==delivered+int(previous_due>0),"No early components")
 w.advance(1,1)
 check(not port.has("melt") and port.stock[1]==components+4 and w.captain_credits==credits+parts.cr,"Components added once across reload")
 if issues==0:print("PASS: wreck plating, cargo, station foundry, gamepad, budgets, rollback, reload, pickup and real yard production")
 h._finish_exit(1 if issues else 0)
