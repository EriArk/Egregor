# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
const Counter=preload("res://scripts/shop_counter.gd")

func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var client=ship.avatar_client
 client.unavailable.disconnect(ship._identity_lost);client.disconnect_host()
 ship.store.directory="user://port-cards-"+str(Time.get_ticks_usec())
 ship._load_profile("operator");await frames(7);ship._pause(false)
 preload("cargo_fixture.gd").fit(ship)
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 var pc=ship.computer
 var board=pc.desk
 var port=pc.portal
 var initial_back:Rect2=pc.close_button.get_rect()
 var standard:Rect2=pc.action.get_rect()
 # All generated combinations including the yard, camp, station and island.
 var a=ship.flight.avionics
 for site in a.world.PORTS:
  ship.flight.reset(a.CATALOG[site].site);pc.open_terminal()
  check(port.keys.size()==port.boxes.size() and port.boxes.back()==Counter.BACK,"Every service gets its own hit area")
  for i in port.keys.size()-1:
   check(Counter.SHELF.encloses(port.boxes[i].grow(4)),"Focus ring stays inside the shelf")
   for j in i:check(not port.boxes[i].intersects(port.boxes[j]),"No overlapping destinations")
  pc.close()
 ship.flight.reset(1);pc.open_terminal();await frame("island-services");pc.close()
 ship.flight.reset(0);pc.open_terminal();await frame("station-services")
 pc.portal.choose("jobs");await frame("station-jobs")
 check(pc.action.get_rect()==Counter.ACTION and pc.close_button.get_rect()==Counter.BACK,"Standard action and back targets")
 check(pc.items[0].get("suggested",false) and not board.journal.visible,"First offer is a preview")
 check(pc.action.text=="Accept","Local freight has one acceptance action")
 for i in pc.items.size():
  pc.select(i)
  if pc.items[i].has("plan") or pc.items[i].has("shipment"):check(pc.action.text=="Accept","Same verb for freight and orbital work")
 pc.select(0)
 for card in board.cards:
  if card.visible:check(Counter.SHELF.encloses(card.get_rect().grow(4)),"Ticket inside the page")
 click_item(board.cards[1]);await frame("station-rescue")
 check(board.mapped and pc.freight.manifest().is_empty() and a.world.orbital.job.is_empty(),"Inspecting a rescue accepts nothing")
 check(Counter.DETAILS.encloses(Rect2(pc.detail.position,pc.detail.size*pc.detail.scale)),"Map stays in the ticket")
 press(JOY_BUTTON_RIGHT_SHOULDER);await frame("station-office")
 check(board.selected==1 and not pc.items.is_empty(),"Operations by shoulder")
 press(JOY_BUTTON_LEFT_SHOULDER);await frames(2)
 a.navigate_to(8)
 click_item(pc.action);await frame("station-loaded")
 var lot:Dictionary=pc.freight.manifest()
 check(lot.get("stage")==2 and board.has_shipment and not board.journal.visible and pc.action.text=="Open journal","Accept once, one entry point to Journal")
 check(a.target==8 and ship.store.tracked_job=="cargo/"+str(lot.id),"Loading pins the pallet without changing the manual route")
 if board.has_shipment:
  click_item(pc.action);await frames(2)
  var book=ship.menu.journal
  check(paused and ship.menu.page=="journal" and book.pages[book.index].key=="cargo/"+str(lot.id),"Selected freight opens its exact journal entry")
  check(book.actions[0].text=="Untrack" and a.target==8,"Journal reflects the first assignment")
  click_item(book.actions[0]);check(ship.store.tracked_job=="","The shipment can be hidden")
  click_item(book.actions[0])
  check(ship.store.tracked_job=="cargo/"+str(lot.id) and a.target==8,"Tracking leaves manual navigation alone")
  press(JOY_BUTTON_B if root.get_node("GameDisplay").south_accept(0) else JOY_BUTTON_A)
  check(not paused and pc.visible and pc.page==pc.BOARD and pc.items[pc.index].get("shipment")==lot,"Returns to the same offer")
  for pad in [true,false]:
   if pad:press(JOY_BUTTON_X)
   else:
    for down in [true,false]:
     var key:=InputEventKey.new();key.keycode=KEY_TAB;key.pressed=down
     root.push_input(key,true)
   check(paused and ship.menu.page=="journal" and book.pages[book.index].key=="cargo/"+str(lot.id),"Shortcut opens the same shipment")
   if paused:press(JOY_BUTTON_B if root.get_node("GameDisplay").south_accept(0) else JOY_BUTTON_A)
  check(pc.freight.manifest()==lot,"No repeated booking after using the shortcuts")
 var second:int=pc.items.find_custom(func(item):return item.has("plan") and item.get("blocked","")=="")
 if second>=0:
  pc.select(second);pc.activate()
  check(ship.store.tracked_job=="cargo/"+str(lot.id) and a.target==8 and not a.world.orbital.job.is_empty(),"Another order preserves both the first pin and the course")
 else:check(false,"A concurrent contract is available")
 click_item(pc.close_button);await frames(2)
 check(port.visible and port.keys[port.cursor]=="jobs","Return to the selected service")
 port.choose("repair");await frames(2)
 check(pc.instrument==pc.public_yard and pc.action.get_rect()==Counter.ACTION and pc.close_button.get_rect()==Counter.BACK,"Yard uses port controls")
 pc.close();pc.open(pc.MAINTENANCE,0)
 check(pc.action.get_rect()==standard and pc.close_button.get_rect()==initial_back,"Unrelated console controls restored")
 check(pc.detail.scale==Vector2.ONE and pc.notice.visible and pc.nameplate.visible and not pc.action.has_theme_font_override("font"),"No board styling beyond the desk")
 print("STATION DESKS: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
