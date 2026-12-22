# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
const Paper=preload("res://scripts/station_paper.gd")
var pc

func layout(panel):
 check(pc.instrument==panel and panel.visible,"Selected station instrument")
 check(pc.action_hints().is_empty() and not pc.nameplate.visible and not pc.notice.visible,"One set of hints")
 check(pc.close_button.get_rect()==Paper.BACK,"Back is in its usual position")
 if pc.action.visible:check(pc.action.get_rect()==Paper.ACTION,"Primary action stays in its slot")
 var used:Array[Rect2]=[]
 for b in panel.buttons+panel.arrows:
  if not b.visible:continue
  var r:Rect2=b.get_rect()
  check(Paper.SHELF.encloses(r.grow(4)),"Focus stays on the page")
  for other in used:check(not other.intersects(r),"Independent selection targets")
  used.append(r)

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://station-counters-"+str(Time.get_ticks_usec())
 ship._load_profile("traveller");await frames(7);ship._pause(false)
 ship.training.dismiss_intro()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 pc=ship.computer
 var f=ship.flight
 var a=f.avionics
 var w=a.world
 var old_back:Rect2=pc.close_button.get_rect()
 var old_action:Rect2=pc.action.get_rect()
 f.reset(0)
 pc.open_terminal();pc.open_service("riders")
 layout(pc.lounge)
 check(pc.lounge.proposed and w.passengers()==0 and pc.action.text=="Accept","Seating preview only")
 var party:String=pc.items[pc.index].advert
 var plan:Dictionary=pc.lounge.occupants.duplicate(true)
 var target:int=a.target
 await frame("counter-passengers")
 click_item(pc.action);await frames(2)
 check(w.passengers()==plan.size() and pc.lounge.occupants==plan,"Real cabin matches preview")
 check(pc.action.text=="Open journal" and ship.store.tracked_job.begins_with("party/") and target==a.target,"Passenger assignment pinned without routing")
 click_item(pc.action);await frames(2)
 var journal=ship.menu.journal
 check(paused and journal.pages[journal.index].key=="party/"+party,"Exact group in journal")
 if paused:press(JOY_BUTTON_B if root.get_node("GameDisplay").south_accept(0) else JOY_BUTTON_A)
 check(pc.visible and pc.page==pc.LOUNGE and pc.items[pc.index].trip.id==party,"Return to the same group")
 pc.leave_page();pc.open_service("repair")
 layout(pc.public_yard)
 pc.close();pc.open(pc.MAINTENANCE,0)
 check(pc.action.get_rect()==old_action and pc.close_button.get_rect()==old_back and pc.notice.visible and pc.nameplate.visible,"Ship controls restored")
 pc.close()
 w.corridor="local"
 ship.studio.set_exit_height(f.GROUND_Y);ship._outside(true)
 ship.walker.global_position=f.station_rooms[0].to_global(ship.ferry.GATE+Vector3.UP*.05)
 ship.ferry_menu()
 layout(pc.waybill)
 check(pc.waybill.arrows[1].visible,"Other services beyond four routes")
 click_item(pc.waybill.arrows[1]);layout(pc.waybill)
 check(pc.index==4 and w.passage.is_empty(),"Next page cannot purchase a ticket")
 click_item(pc.waybill.arrows[0]);click_item(pc.waybill.buttons[3])
 check(pc.waybill.stops==[0,15,19,14] and pc.action.disabled and w.passage.is_empty(),"Three legs without a debit when unfunded")
 w.pay_local(0,52);pc.refresh()
 check(not pc.action.disabled and pc.items[pc.index].fare==24,"All three legs and return priced")
 await frame("counter-transit")
 var before:int=w.captain_credits
 click_item(pc.action);await frames(2)
 check(w.passage.get("phase")=="booked" and w.captain_credits==before-24 and pc.waybill.stops==[0,15,19,14],"One return ticket retains its itinerary")
 check(pc.waybill.ticket_title(pc.items[pc.index],"")==w.R.CONTACTS[14].name,"Print the destination, not the transfer")
 check(pc.waybill.destination_label(pc.items[pc.index])==w.R.CONTACTS[15].name,"Keep the next stop visible")
 await frame("counter-paid")
 click_item(pc.waybill.buttons[1])
 check(pc.items[pc.index].id=="refund" and w.captain_credits==before-24,"Preview refund without cancelling")
 click_item(pc.action)
 check(w.passage.is_empty() and w.captain_credits==before,"Refund the same amount")
 pc.close();ship._outside(false)
 f.reset(6);ship.store.berth=6;ship.walker.sit()
 pc.open_terminal();pc.open_service("science")
 layout(pc.science)
 var pilot:int=pc.items.find_custom(func(r):return r.id=="field-pilot")
 check(pilot>=0,"Pilot role")
 if pilot>=0:click_item(pc.science.buttons[pilot])
 check(pc.action.disabled and pc.notice.text==w.devices.HINT and not w.devices.online(),"Private expedition explains the missing cargo board")
 var shuttle:int=pc.items.find_custom(func(row):return row.id=="field-research")
 check(shuttle>=0 and pc.items[shuttle].available,"Sponsored trip does not need private cargo")
 preload("cargo_fixture.gd").fit(ship)
 pc.refresh()
 check(not pc.action.disabled and pc.action.text=="Accept" and pc.science.need==w.Trip.requested(w) and w.expedition.is_empty(),"Case preview without acceptance")
 await frame("counter-research")
 var fish:int=pc.items.find_custom(func(row):return row.id=="fish/neri")
 check(fish>=0,"Biologist's request available")
 if fish>=0:click_item(pc.science.buttons[fish])
 check(pc.action.text=="Accept" and not ship.store.survey_started,"Direct research request")
 pc.close()
 ship.walker.stand(Vector3(0,.08,-2.1))
 f.reset(1);ship.store.berth=1;ship._outside(true)
 check(w.Trip.start(w,"pilot") and w.Trip.land(w,w.Trip.ISLAND,"private"),"Field team landed")
 ship.ferry_menu("field-status",true)
 layout(pc.field_trip)
 var route:Array=pc.field_trip.order.duplicate()
 check(route.size()==2 and pc.field_trip.collected==0,"Numbered visit order")
 await frame("counter-camp")
 if route.size()==2:
  w.expedition.samples=1<<route[0];pc.refresh()
  check(pc.field_trip.order==[route[1]] and pc.field_trip.collected==w.expedition.samples,"Only the remaining stop is numbered")
 pc.close()
 print("STATION COUNTERS: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
