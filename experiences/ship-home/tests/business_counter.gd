# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
## One local profile, real menu events, real quote and flight. No live account.
const Fleet=preload("res://scripts/fleet.gd")
var pc
var desk

func chosen()->String:
 return pc.items[pc.index].id

func snap(title:String):
 for b in desk.buttons:
  if b.visible:check(desk.P.SHELF.encloses(b.get_rect()),"Shelf bounds at "+title)
 for b in desk.choices:
  if b.visible:check(desk.P.DETAILS.encloses(b.get_rect()),"Choice bounds at "+title)
 if pc.action.visible:check(pc.action.get_rect()==desk.P.ACTION,"Main action bounds at "+title)
 await frame("business-"+title)

func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://business-"+str(Time.get_ticks_usec())
 ship._load_profile("trial");await frames(7);ship._pause(false);ship.training.dismiss_intro()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 pc=ship.computer;desk=pc.business
 var f=ship.flight
 var w=f.avionics.world
 var shop=w.company
 f.reset(0)
 pc.open(pc.COMPANY,0)
 press(JOY_BUTTON_DPAD_DOWN)
 check(chosen().begins_with("plot/") and shop.book.is_empty(),"Find a workroom without registration")
 await snap("map")
 pc.close()
 f.reset(9);ship.store.berth=9
 ship.store.parked.bison=Fleet.build_order(ship.store,0)
 w.pay_local(0,60)
 pc.open_terminal();pc.open_service("news")
 pc.select(pc.items.find_custom(func(r):return r.id=="company"));pc.activate()
 await snap("charter")
 click_item(desk.buttons[1]);check(shop.book.is_empty(),"Name previews are free of side effects")
 click_item(pc.action)
 check(shop.book.mark==1 and shop.book.home==pc.local_port(),"Registered at the right port")
 var count:int=desk.rows.size()
 click_item(desk.buttons[1])
 var buyer:=chosen()
 check(buyer=="self/10","Choose Bazaar Island")
 press(JOY_BUTTON_RIGHT_SHOULDER)
 check(chosen()=="hand" and not shop.book.hand,"Team preview")
 click_item(pc.action)
 check(shop.book.hand and chosen()=="hand" and not pc.action.visible,"Remain on the hired packer")
 press(JOY_BUTTON_RIGHT_SHOULDER);press(JOY_BUTTON_DPAD_DOWN)
 check(chosen()=="hull/bison" and pc.action.text=="View pilot","Pilot vacancy on spare hull")
 press(JOY_BUTTON_B)
 check(chosen()=="pilot" and not shop.book.pilot,"Inspect without hiring")
 await snap("team")
 press(JOY_BUTTON_A)
 check(chosen()=="hull/bison","Back to the inspected hull")
 click_item(pc.action);click_item(pc.action)
 check(shop.book.pilot and not pc.action.visible and w.captain_credits==60,"No standing wages")
 click_item(desk.tabs[desk.MONEY])
 check(chosen()=="Deposit","Open accounts")
 press(JOY_BUTTON_DPAD_LEFT)
 check(pc.action.text=="Deposit 10 cr" and w.captain_credits==60,"Pad previews the amount")
 await snap("transfer")
 click_item(pc.action)
 check(w.captain_credits==50 and shop.book.cash==10 and pc.action.text=="Deposit 10 cr","Settle once and retain amount")
 press(JOY_BUTTON_DPAD_DOWN);click_item(desk.choices[1]);click_item(pc.action)
 check(w.captain_credits==55 and shop.book.cash==5 and chosen()=="Withdraw","Withdraw five local credits")
 press(JOY_BUTTON_DPAD_UP);click_item(desk.choices[3]);pc.activate();pc.activate()
 check(shop.book.cash==45 and w.captain_credits==15,"Deposit two twenties")
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_DOWN)
 click_item(desk.choices[4])
 pc.update_dispatch()
 check(shop.book.limit==24 and pc.action.text=="Set cap · 96 cr","Limit preview")
 await snap("limit")
 pc.activate()
 check(shop.book.limit==96 and pc.action.disabled,"One direct cap change")
 click_item(desk.tabs[0])
 check(chosen()==buyer and desk.rows.size()==count and desk.labels.size()>=2,"One row per buyer after hiring")
 press(JOY_BUTTON_DPAD_RIGHT)
 check(chosen()=="staff/10" and shop.book.order.is_empty(),"Select paid packing without paying")
 await snap("orders")
 pc.activate()
 check(shop.book.cash==41 and shop.book.order.stage=="packing","One shift charged")
 await snap("packing")
 w.advance(36,0);pc.update_dispatch()
 click_item(desk.tabs[desk.FLEET])
 check(chosen()=="hull/bison" and pc.action.text=="Review dispatch","Preserve hull selection on return")
 await snap("fleet")
 pc.activate()
 check(chosen()=="dispatch" and shop.assigned()=="" and shop.book.cash==41,"Review is not departure")
 await snap("quote")
 var cost:int=pc.items[pc.index].data.cost
 pc.activate()
 check(shop.assigned()=="bison" and shop.book.cash==41-cost,"Charge just the pilot and fuel")
 w.advance(6,0);pc.update_dispatch()
 await snap("flight")
 click_item(desk.tabs[desk.LOG]);await snap("ledger")
 check(chosen()=="history" and not pc.action.visible,"Read-only business log")
 pc.leave_page()
 check(pc.page==pc.LOCAL and chosen()=="company","Back to original port directory")
 pc.close()
 print("BUSINESS COUNTER: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
