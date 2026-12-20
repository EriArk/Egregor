# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
## Use the actual pad and pointer handlers. The profile and world are disposable.
func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://freight-counters-"+str(Time.get_ticks_usec())
 ship._load_profile("trial");await frames(7);ship._pause(false);ship.training.dismiss_intro()
 preload("cargo_fixture.gd").fit(ship)
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 var pc=ship.computer
 var ui=pc.exchange
 var f=ship.flight
 var w=f.avionics.world
 f.reset(0)
 var stock:Dictionary=ship.store.drift.stock
 stock.copper=3;stock.relay=2;stock.quartz=1;stock.hull_scrap=2
 var yard:Dictionary=w.ports["0"]
 var raw:int=yard.stock[2]
 var cash:int=yard.credits
 var amount:int=w.captain_credits
 pc.open_terminal();pc.open_service("stock")
 check(ui.sales.visible,"A docked ship can sell salvage at Lantern")
 press(JOY_BUTTON_RIGHT_SHOULDER)
 check(pc.page==pc.YARD_SALES and pc.items.size()==3,"Only tradable loose ship resources")
 check(ui.art.sku=="copper" and pc.action.visible and not pc.action.disabled,"Illustrated buyer quote")
 await frame("freight-sale")
 click_item(pc.action)
 check(pc.action.text=="Confirm sale" and stock.copper==3,"Pointer review does not consume copper")
 press(JOY_BUTTON_A)
 check(pc.confirmation.is_empty() and pc.page==pc.YARD_SALES and stock.copper==3,"Cancel review stays at buyer")
 press(JOY_BUTTON_B)
 yard.stock[2]=w.MAX_STOCK
 press(JOY_BUTTON_B)
 check(pc.action.disabled and pc.confirmation.is_empty() and stock.copper==3 and yard.credits==cash,"Demand can disappear during review")
 yard.stock[2]=raw;pc.refresh()
 var bid:Dictionary=pc.items[0].bid
 ship.store.writable=false;pc.activate();pc.activate()
 check(w.captain_credits==amount and yard.credits==cash and stock.copper==3 and yard.stock[2]==raw,"Failed save rolls back both accounts, hold and supply")
 ship.store.writable=true
 pc.activate();pc.activate()
 check(w.captain_credits==amount+bid.cr and yard.credits==cash-bid.cr and stock.copper==3-bid.units and yard.stock[2]==raw+bid.units,"One settlement for the reviewed quantity")
 check(stock.hull_scrap==2 and stock.relay==2,"Foundry plates and other lots untouched")
 press(JOY_BUTTON_A)
 check(pc.page==pc.WAREHOUSE and pc.index==0,"Back restores the warehouse")
 pc.open_deck_station("foundry");await frame("freight-foundry")
 check(pc.parts_button.visible and pc.parts_button.get_rect()==ui.SECONDARY,"Foundry sale above the main action")
 pc.close()
 f.reset(0)
 pc.open_terminal();pc.open_service("stock")
 var idx:int=pc.items.find_custom(func(row):return row.has("shipment") and row.shipment.source==0 and w.districts.has(row.shipment.dest))
 check(idx>=0,"An actual island order from Lantern")
 if idx<0:quit(1);return
 var parcel:Dictionary=pc.items[idx].shipment
 var target:int=f.avionics.target
 pc.select(idx)
 check(pc.action.text=="Accept" and w.cargo_contract()=="","Uniform acceptance, no preview reservation")
 click_item(pc.action)
 check(pc.action.text=="Open journal" and w.manifest()==str(parcel.dest) and f.avionics.target==target and ship.store.tracked_job=="cargo/"+str(parcel.id),"Cargo loads without redirecting the player")
 await frame("freight-loaded")
 pc.close()
 f.reset(f.Regions.CONTACTS[parcel.dest].site);ship.store.berth=f.berth
 pc.open_terminal();pc.open_service("news")
 var peer:int=pc.items.find_custom(func(row):return row.get("peer")==0)
 check(peer>=0,"Buyer trades with Lantern")
 if peer<0:quit(1);return
 pc.select(peer)
 check(ui.order.visible and ui.order_id==parcel.id,"Only the actual shipment links to its buyer")
 await frame("freight-partner")
 press(JOY_BUTTON_LEFT_SHOULDER)
 check(pc.page==pc.WAREHOUSE and pc.items[pc.index].lot==parcel.id and not ui.sales.visible,"Pad opens exact lot with no yard sales at the island")
 press(JOY_BUTTON_A)
 check(pc.page==pc.LOCAL and pc.index==peer,"Back to the same trading partner")
 click_item(ui.order)
 check(pc.page==pc.WAREHOUSE and w.manifest()==str(parcel.dest),"Pointer previews without unloading")
 var earned:int=w.captain_credits
 await frame("freight-unload")
 pc.activate()
 check(pc.items[pc.index].id=="freight-result" and w.captain_credits==earned+parcel.fee and w.cargo_contract()=="","Receipt pays carrier fee only")
 await frame("freight-paid")
 pc.select(1)
 for pin in ui.pinned:
  check(pin<0 or pc.items[pin].freight_preview.has("fee"),"No signed receipt as a live stock link")
 pc.leave_page()
 check(not ui.order.visible,"Link disappears after successful delivery")
 pc.close()
 # Two network pallets carry the same product. Only the one headed here
 # should be offered. No request goes to the real dispatcher in this test.
 f.reset(0);ship.store.berth=0
 var feed=pc.captain_freight
 feed.profile=ship.profile;feed.site=0;feed.ready_manifest=true
 feed.industry={"title":"Lantern workshop","product":"Prototype","inputs":[{"good":"samples","stock":1,"required":2}],"stock":5,"capacity":18,"quantity":3,"cycle":60,"state":"awaiting"}
 feed.offers=[{"id":"outbound","source":"port-0","dest":"port-1","good":"samples","units":2,"fee":11}]
 pc.open(pc.SHARED_FREIGHT,1)
 check(not pc.action.visible and ui.line==feed.industry,"Local or outbound lots never substitute for an inbound shipment")
 feed.offers.append({"id":"inbound","source":"port-15","dest":"port-0","good":"samples","units":2,"fee":17})
 pc.refresh_freight()
 check(pc.items[pc.index].id=="station-production" and pc.action.text=="View supply order","Network report links to its own order")
 pc.activate()
 check(pc.items[pc.index].id=="inbound" and pc.action.text=="Accept" and feed.active.is_empty() and not feed.writing,"Preview exact pallet without reserving it")
 pc.close()
 print("FREIGHT COUNTERS: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
