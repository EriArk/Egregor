# SPDX-License-Identifier: GPL-3.0-or-later
extends "region_stream.gd"
## The real account feed and desk, with only the dispatch transport replaced.
class Dispatch extends RefCounted:
 var dispatch_enabled:=true
 var boarding_authorized:=true
 var flight_capable:=false
 var dispatch_player:="player-a"
 var profile_id:="test"
 var pending:={"hold_poll":true}
 var orders:Array=[]
 func send_dispatch(method:String,args:Dictionary) -> String:
  orders.append([method,args])
  return str(orders.size())

var h
var pc
var feed
var host:=Dispatch.new()
var cargo:={"id":"lot-a","source":"port-0","dest":"port-15","fee":19,"units":2,"good":"components","attempt":0}

func report(site:int,stage:int,balance:int) -> void:
 feed.site=site
 var position:={"port":site,"revision":site+1,"departed":null,"target":null}
 var active:Dictionary=cargo.duplicate()
 active.stage=stage
 feed.ticket="manifest-test"
 feed._reply(feed.ticket,"manifest",{"player_id":host.dispatch_player,"offers":[cargo] if site==0 and stage==0 else [],
  "balance":balance,"spending":true,"active":active if stage else null,"berth":position},"")

func respond(stage:int) -> void:
 feed._reply(feed.ticket,"freight",{"player_id":host.dispatch_player,"stage":stage,"fee":19},"")

func from_hold() -> void:
 var a=h.flight.avionics
 var w=a.world
 # Do not recommend an unfunded lot or a flight the current tank cannot make.
 a.fuel=0.
 pc.open_terminal();pc.open_service("jobs")
 check(not pc.items.any(func(row):return row.get("suggested",false)),"No recommendation on an empty tank")
 a.fuel=100.
 var offers:Array=pc.items.filter(func(row):return row.id=="orbit-job")
 pc.freight.promote(offers)
 check(offers.front().plan.family=="recorder" and offers.front().get("suggested",false),"One objective if the station has no short haul")
 var reserve:int=w.ports["15"].credits
 w.ports["15"].credits=0
 pc.refresh()
 check(pc.items[0].id!="freight-15","Skip an unfunded quote")
 w.ports["15"].credits=reserve
 pc.refresh()
 var cargo_row:Dictionary=pc.items[0]
 check(cargo_row.id=="freight-15","Funded order returns")
 pc.activate();pc.close()
 h.flight.reset(a.CATALOG[15].site)
 pc.open_deck_station("freight-pallet")
 check(pc.items[pc.index].get("operation","")=="deliver","Receiver accepts cargo from the hold")
 pc.activate()
 check(pc.items[pc.index].id=="freight-result" and pc.notice.text.contains("12 credits"),"Hold shows the actual wallet and receipt")
 pc.close()

func run() -> void:
 h=await staged_ship()
 if not h:return
 pc=h.computer;feed=pc.captain_freight
 preload("cargo_fixture.gd").fit(h)
 from_hold()
 h._load_profile("isolated");h._pause(false);host.profile_id=h.profile
 preload("cargo_fixture.gd").fit(h)
 var a=h.flight.avionics
 var old_host=feed.host
 feed.host=host;feed.profile=h.profile;feed.account_id=host.dispatch_player
 h.walker.sit()
 report(0,0,4)
 h._show_dock();h.dock.choose("services");pc.portal.choose("jobs")
 check(pc.items[0].id=="native-freight" and pc.items[0].get("suggested",false),"Use the live station offer")
 check(pc.action.text=="Accept","A quoted network job uses the same action as local freight")
 a.navigate_to(8)
 pc.activate();pc.activate()
 check(pc.page==pc.BOARD and pc.action.disabled,"Hold the selected ticket until dispatch confirms")
 check(host.orders.size()==1 and host.orders[0][1].action=="reserve","No double order in flight")
 respond(1);report(0,1,4)
 var entries=preload("res://scripts/journal_entries.gd")
 var pending:=entries.find(h,"carrier/lot-a/0")
 check(not pending.is_empty() and pending.goal==0 and pending.drop=="","Shared reservation points to pickup without a local release")
 check(pc.action.text=="Load freight" and pc.freight.paid.is_empty() and a.target==8 and h.store.tracked_job=="carrier/lot-a/0","Reservation is not payment")
 pc.activate();respond(2);report(0,2,4)
 check(a.target==8 and pc.freight.manifest().stage==2 and pc.wallet.total()==4 and h.store.tracked_job=="carrier/lot-a/0","Confirmation preserves the first pin and course")
 check(pc.action.text=="Open journal","Network pallet leads to the Journal")
 a.navigate_to(8);report(0,2,4)
 check(a.target==8 and h.instruments.chart.freight_goal().id==15,"Reading the manifest preserves a manual diversion")
 pc.close();h.dock.hide()
 # A missing manifest is not evidence of delivery or a different pilot.
 var saved_lot:Dictionary=feed.active.duplicate()
 feed.active={};feed.ready_manifest=false
 h.job_tracker._process(1.);h.beacons._process(1.)
 check(h.store.tracked_job=="carrier/lot-a/0" and h.job_tracker.current.is_empty() and not h.beacons.marker.is_finite(),"No stale position while dispatch reconnects")
 feed.active=saved_lot;report(0,2,4);h.job_tracker._process(1.)
 check(h.job_tracker.current.get("goal")==15 and a.target==8,"Resume the same job after refresh")
 check(entries.pin(h,"")=="","Untrack network pallet")
 report(0,2,4)
 check(h.store.tracked_job=="" and a.target==8,"A read cannot silently restore tracking")
 check(entries.pin(h,"carrier/lot-a/0")=="","Turn tracking back on")
 pc.open(1,0)
 check(pc.items[0].get("pallet",{}).get("id")==cargo.id,"Loaded account pallet in Cargo")
 feed.active.attempt=1
 check(entries.find(h,"carrier/lot-a/0").is_empty() and entries.find(h,"carrier/lot-a/1").goal==15,"Reissued dispatch has its own ID and target")
 pc.activate()
 check(pc.page==1 and pc.notice.text.contains("changed"),"Stale pallet cannot open a later attempt")
 feed.active.attempt=0;pc.refresh_freight()
 pc.activate()
 var book=h.menu.journal
 check(h.paused and h.menu.page=="journal" and book.pages[book.index].key=="carrier/lot-a/0","Open the loaded consignment in the Journal")
 h.menu.back()
 check(pc.page==1 and host.orders.size()==2 and a.target==8,"Preview returns to Cargo without rerouting or sending a new order")
 pc.close()
 h.flight.reset(a.CATALOG[15].site)
 h._show_dock()
 check("freight" not in h.dock.keys,"Wait for confirmation of the actual berth")
 report(15,2,4)
 check("freight" in h.dock.keys,"Confirmed landing unlocks the receiving desk")
 var original:Dictionary=h.dock.shipment
 feed.active.id="different"
 h.dock.choose("freight")
 check(host.orders.size()==2 and h.dock.visible,"Stale dock button cannot submit a different lot")
 report(15,2,4)
 h.dock.choose("freight")
 check(host.orders.size()==3 and host.orders.back()[1].action=="deliver" and pc.freight.paid.is_empty(),"No early reward while delivery is pending")
 feed._reply(feed.ticket,"freight",{"player_id":"other","stage":3},"")
 check(pc.freight.paid.is_empty() and a.world.captain_credits==0,"Foreign reply cannot display a reward")
 report(15,2,4)
 pc.activate();respond(3)
 check(pc.freight.paid.get("id")==original.id and pc.items[pc.index].id=="freight-result","Confirmed fee shown during manifest refresh")
 report(15,0,23)
 check(h.store.tracked_job=="","The matched delivery releases its pin")
 check(pc.notice.text.contains("23 credits") and pc.figures.text.contains("+19") and a.world.captain_credits==0,"Updated account balance without minting local credits")
 pc.activate()
 check(pc.page==pc.BOARD and pc.freight.paid.is_empty() and host.orders.size()==4,"Browse available jobs without submitting one")
 pc.close();feed.host=old_host;feed.reset_account()
 print("FIRST JOB: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
