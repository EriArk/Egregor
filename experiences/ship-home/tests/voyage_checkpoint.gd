# SPDX-License-Identifier: GPL-3.0-or-later
extends "region_stream.gd"
## Run on a staged game with an isolated user directory, no server or account.
var h
var f
var a
var pc

func pilot(id:String):
 pc.close()
 h._load_profile(id);h._pause(false)
 preload("cargo_fixture.gd").fit(h)
 check(h.store.error.is_empty(),id+" save remains readable")
 a.raid.grace=3600 # Keep random interdictions out of the navigation fixture.

func save():
 check(h.store.save(h.rows),"Write checkpoint")

func freight():
 pilot("freight")
 h.walker.sit()
 h._show_dock()
 check(h.dock.guidance.contains("Mission board"),"Find work from the landing panel")
 h.dock.choose("services");pc.portal.choose("jobs")
 check(pc.items[0].get("suggested",false) and pc.items[0].id=="freight-15","Recommend the short stocked local flight")
 check(pc.action.text=="Accept" and pc.notice.text.contains("fuel") and pc.previews.visible,"Show price, fuel and route")
 a.navigate_to(8)
 pc.activate()
 check(pc.action.text=="Open journal" and h.instruments.chart.freight_goal().id==15 and a.target==8,"Cargo destination is known but not plotted")
 pc.activate()
 var book=h.menu.journal
 check(h.paused and book.pages[book.index].goal==15,"Review the accepted delivery")
 book.trigger(1);book.trigger(0);h.menu.back()
 save()
 pc.close()
 check(not pc.visible and h.dock.visible and f.mode==f.Mode.BERTH,"Return without automatic launch")
 h.dock.choose("back")
 check(a.target==15 and a.world.manifest()=="15","Components loaded")
 pilot("freight")
 check(a.target==15 and f.destination==6,"Restore the route chosen in the journal")
 # Pre-checkpoint saves have a valid consignment but no route fields.
 var legacy:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(h.store.path()))
 legacy.flight.erase("navigation")
 var writer:=FileAccess.open(h.store.path(),FileAccess.WRITE)
 writer.store_string(JSON.stringify(legacy));writer.close()
 pilot("freight")
 check(a.target==15 and a.world.manifest()=="15","Reconstruct course from a legacy cargo record")
 a.navigate_to(8);save();pilot("freight")
 check(a.target==8 and a.world.manifest()=="15","Manual diversion wins over cargo")
 check(h.instruments.chart.freight_goal().id==15,"Map keeps the receiving port during a diversion")
 var journal=preload("res://scripts/journal_entries.gd")
 var row:Dictionary=journal.freight(h,pc.freight.manifest())
 check(journal.plot(h,row)=="","Return to the saved freight route")
 h.walker.sit()
 f.interact()
 for i in 30:h._physics_process(.1)
 check(f.autopilot.resume(f),"Engage freight course")
 for i in 120:h._physics_process(.1)
 var fuel:float=a.fuel
 var pos:Vector3=f.location
 a.missiles=1;a.hull=69.;a.reset_allocation();a.pips.assign([3,1,2])
 save();pilot("freight")
 check(f.mode==f.Mode.FLYING and f.location.distance_to(pos)<.01 and f.autopilot.destination==15,"Resume actual cruise")
 check(absf(a.fuel-fuel)<1e-6 and fuel<100. and a.hull==69. and a.missiles==1 and a.pips==[3,1,2],"Restore one snapshot of fuel, damage, rack and power")
 h.walker.sit()
 for i in 1100:
  if not f.autopilot.active():break
  h._physics_process(.1)
 check(f.in_approach(6),"Delivered to Biostation approach")
 f.interact();f.interact()
 check(f.mode==f.Mode.LANDING,"Request clearance, start landing")
 save();pilot("freight")
 check(f.mode==f.Mode.FLYING and f.in_approach(6) and a.target==15 and a.permit<0,"Return above pad without granting a berth")
 h.walker.sit()
 f.interact();f.interact()
 for i in 130:
  if f.mode==f.Mode.BERTH:break
  h._physics_process(.1)
 check(f.berth==6 and h.store.berth==6,"Finish docking after reconnection")
 check(h.dock.visible and h.dock.keys[h.dock.cursor]=="freight","Landing selects the matching handover")
 var shown:Dictionary=h.dock.shipment
 h.dock.choose("freight")
 check(pc.items[pc.index].id=="freight-result" and pc.figures.text.contains("+12") and pc.notice.text.contains("12 credits"),"One press, fee, updated wallet and follow-up")
 check(h.instruments.chart.freight_goal().is_empty(),"Delivered lot removed from map")
 pc.freight.handover(shown)
 pc.activate()
 check(pc.page==pc.BOARD and pc.items[0].id!="freight-result" and a.world.orbital.job.is_empty(),"Browse again without accepting or repeating payout")
 pilot("freight")
 check(a.world.manifest()=="" and pc.wallet.total()==12 and a.world.record.count("freight")==1,"One handover, one credit entry")

func range_and_shift():
 pilot("course")
 f.mode=f.Mode.FLYING;f.location=Vector3(0,10,165);f.sync_view()
 var ap=f.autopilot
 var end:Vector3=ap.contact_goal(f,14)
 var need:int=ap.fuel_needed(f,1,end)
 check(need==39,"Glass Atoll needs jump, cruise and reserve")
 a.installed.append("economiser")
 check(ap.fuel_needed(f,1,end)<need,"Economiser lowers the quote")
 a.installed.erase("economiser")
 a.plant.health[a.plant.PORT]=20.
 check(ap.fuel_needed(f,1,end)>need,"A damaged engine raises the quote")
 a.plant.health[a.plant.PORT]=100.
 a.plot(2);f.attitude=Basis.looking_at(a.jump_axis());a.fuel=22.
 check(a.drive_blockers("jump").is_empty(),"Manual jump retains its price")
 a.fuel=23.
 check(not ap.engage(f,14) and a.arrival_target==2 and a.reply.contains(str(need)),"Refused before burning fuel or dropping the previous course")
 check(not ap.set_mark(f,1,end-a.ORIGINS[1],false,true) and ap.mark_sector<0,"Same check for a remote free fix")
 a.fuel=need
 check(ap.engage(f,14),"Quoted amount accepted")
 for i in 200:
  if a.charge>0:break
  f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(a.charge>0 and a.fuel==need,"No debit during charge")
 save();pilot("course")
 check(a.fuel==need and a.sector==0 and ap.destination==14,"Unpaid charge restarts on the departure side")
 for i in 200:
  if a.transit>0:break
  f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(a.transit>0 and a.sector==0 and a.fuel==need-a.JUMP_COST,"Drive debited before handover")
 save();pilot("course")
 check(a.sector==1 and a.route<0 and a.fuel==need-a.JUMP_COST and ap.destination==14,"Paid jump resumes in destination region")
 for i in 4000:
  if not ap.active():break
  f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(f.in_approach(15) and a.fuel>=1. and not ap.active(),"Quoted fuel reaches Glass Atoll with reserve")
 var fix:=Vector3(0,200,870)
 check(ap.set_mark(f,1,fix),"Set a custom fix")
 save();pilot("course")
 check(ap.mark_sector==1 and ap.mark==fix and not ap.active(),"Preserve manual waypoint without auto-engaging")
 var system:Dictionary=h.store.systems.duplicate(true)
 system.navigation.point=[10000000,0,0]
 f.reset(0);h.Voyage.restore(f,system,false)
 check(f.mode==f.Mode.BERTH,"Invalid position never enters space")
 pilot("other")
 check(a.fuel==100. and a.sector==0 and f.mode==f.Mode.BERTH and ap.mark_sector<0,"Profile isolation")

func maintenance():
 pilot("service")
 var wallet=pc.wallet
 a.fuel=10.;a.hull=69.;a.missiles=1
 a.world.pay_local(0,10)
 check(wallet.service_price()==40 and wallet.quote("fuel")==10,"Full service and affordable top-up")
 pc.open_terminal();pc.open_service("repair");pc.select(1);pc.activate()
 check(a.fuel==50. and a.hull==69. and a.missiles==1 and wallet.total()==0,"Partial fuel only")
 pilot("service")
 check(a.fuel==50. and a.hull==69. and wallet.total()==0,"Partial service persists")
 a.world.pay_local(0,40)
 wallet.pay("rearm",0)
 check(a.missiles==3 and a.hull==69. and a.fuel==50. and wallet.total()==36,"Restock only")
 wallet.pay("repair",0)
 check(a.hull==100. and a.fuel==50. and wallet.total()==23,"Repair only")
 wallet.pay("fuel",0)
 check(a.fuel==100. and wallet.total()==10,"Fill only the missing fuel")
 check(wallet.purpose_for("fuel")=="service" and wallet.purpose_for("repair")=="service" and wallet.purpose_for("rearm")=="service","Use the existing debit protocol")
 pilot("service")
 check(wallet.total()==10 and a.world.valid_save(a.world.snapshot()),"Balances survive re-entry")

func run() -> void:
 h=await staged_ship()
 if not h:return
 f=h.flight;a=f.avionics;pc=h.computer
 freight();range_and_shift();maintenance()
 print("CAPTAIN VOYAGE: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
