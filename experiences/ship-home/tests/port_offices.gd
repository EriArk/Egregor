# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
const Fleet=preload("res://scripts/fleet.gd")
var pc

func pick(id:String,run_action:=false):
 var i:int=pc.items.find_custom(func(r):return r.id==id)
 check(i>=0,"Row "+id)
 if i<0:return
 pc.select(i)
 if run_action:pc.activate()

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://offices-"+str(Time.get_ticks_usec())
 ship._load_profile("trial");await frames(7);ship._pause(false)
 preload("cargo_fixture.gd").fit(ship)
 ship.training.dismiss_intro()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 pc=ship.computer
 var f=ship.flight
 var w=f.avionics.world
 f.reset(0)
 pc.open_terminal();pc.open_service("yard")
 check(pc.exchange.visible and pc.exchange.line.quantity==4,"Use actual local yard")
 await frame("yard")
 pc.update_dispatch()
 pc.open_service("stock")
 check(pc.exchange.visible and pc.items[pc.index].id=="stock","Warehouse opens on available stock")
 await frame("warehouse")
 var stock:int=pc.exchange.pinned.find_custom(func(i):return i>=0)
 if stock>=0:click_item(pc.exchange.links[stock])
 check(stock>=0 and not pc.exchange.lot.is_empty() and w.cargo_contract()=="","Select consignment by cargo without booking")
 await frame("consignment")
 pc.close()
 var feed=pc.captain_freight
 feed.ready_manifest=true
 feed.industry={"title":"Mineral assay office","product":"Graded samples","inputs":[{"good":"components","stock":1,"required":2}],"stock":5,"capacity":18,"quantity":3,"cycle":60,"state":"awaiting"}
 pc.open(pc.SHARED_FREIGHT,0)
 check(pc.exchange.line==feed.industry and not pc.action.visible,"Display network stock, never local substitutes")
 await frame("network")
 pc.close();feed.ready_manifest=false;feed.industry={}
 f.reset(6);ship.store.berth=6
 ship.walker.sit()
 pc.open_terminal();pc.open_service("science")
 pick("field-pilot")
 check(pc.science.visible and pc.science.need==w.Trip.requested(w) and pc.science.collected==0 and w.expedition.is_empty(),"Show the two requested samples without accepting")
 await frame("research")
 pc.items[pc.index].samples_needed=0
 pc.activate()
 check(w.expedition.is_empty() and pc.notice.text.contains("Sample request changed"),"Review a changed field case before taking it")
 pick("sounding-18")
 check(pc.action.visible and w.survey.active<0,"Preview survey without taking it")
 pc.activate()
 check(w.survey.active==18,"Accepted chart")
 w.survey.mask=1023
 pc.open_terminal();pc.open_service("science");pick("sounding-18")
 await frame("survey")
 pc.close()
 ship.walker.stand(Vector3(0,.08,-2.1))
 f.reset(9);ship.store.berth=9
 ship.store.parked.bison=Fleet.build_order(ship.store,0)
 w.pay_local(0,60)
 pc.open_terminal();pc.open_service("news")
 await frame("town")
 pick("trade-link")
 await frame("trade")
 pick("company",true)
 pick("open/0",true)
 check(pc.business.visible and w.company.book.home==pc.local_port(),"Own workshop registered at this port")
 pick("self/10")
 await frame("company")
 press(JOY_BUTTON_RIGHT_SHOULDER)
 check(pc.items[pc.index].id=="hand","Shoulder jumps to personnel")
 click_item(pc.business.links[1])
 check(pc.items[pc.index].id=="pilot" and not w.company.book.pilot,"Inspect employee, no hire")
 await frame("pilot")
 pc.activate()
 pick("hand",true);pick("Deposit",true);pick("Deposit",true);pick("cap",true)
 pick("staff/10",true)
 w.advance(36.,0);pc.update_dispatch()
 pick("dispatch")
 check(not pc.action.disabled and w.company.assigned()=="","Dispatch preview keeps fleet available")
 await frame("fleet-order")
 click_item(pc.business.links[3])
 check(pc.items[pc.index].id=="history","Inspect transactions")
 await frame("ledger")
 pc.close()
 print("PORT OFFICES: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
