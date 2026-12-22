# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"

func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var client=ship.avatar_client
 client.unavailable.disconnect(ship._identity_lost);client.disconnect_host()
 ship.store.directory="user://showroom-"+str(Time.get_ticks_usec())
 ship._load_profile("trial");await frames(7);ship._pause(false);ship.training.dismiss_intro()
 ship.flight.reset(0)
 var fixture:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not fixture.is_empty():check(ship.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(fixture))),"Pilot rig")
 var pilot=ship.walker.visual
 var pc=ship.computer
 pc.open(0,0)
 await frame("ship-overview")
 check(pc.bridge.visible and pc.items[pc.index].id=="flight-status","Overview")
 check(pc.TABS==["Systems","Cargo","Market","Clan","Business","Reports"],"Primary tabs in deck order")
 var original_size:Vector2=pc.size
 for viewport in [Vector2(960,540),Vector2(1280,720),Vector2(1920,1080),Vector2(1440,900)]:
  pc.size=viewport;pc.fit();pc.show_hints()
  var strip:Control=ship.prompts.strip
  var bounds:=Rect2(pc.sheet.position+Vector2(35,657)*pc.sheet.scale,Vector2(1208,41)*pc.sheet.scale)
  check(bounds.grow(1).encloses(Rect2(strip.position,strip.size*strip.scale)),"Controls inside the bezel at "+str(viewport))
 pc.size=original_size;pc.fit();pc.show_hints()
 for row in pc.items:
  check(row.has("circuit") or row.id in ["engineering","flight-status","fit-kits","deck-equipment"],"Systems contains ship controls only")
 click_item(pc.bridge.quick[3])
 check(pc.page==pc.DECK and pc.items[pc.index].id=="guest-seats","Inspect the cabin")
 pc.leave_page()
 check(pc.page==0 and pc.index==3,"Back to the deck shortcut")
 click_item(pc.bridge.quick[0]);check(pc.index==0,"Return to hull")
 var state=ship.flight.avionics.enabled.duplicate()
 for circuit in 6:
  click_item(pc.bridge.quick[circuit+4])
  check(pc.engineering.visible and pc.engineering.selected==circuit+3 and not pc.engineering.armed,"Open the matching breaker safely")
  pc.leave_engineering()
 check(ship.flight.avionics.enabled==state,"Inspecting a circuit never toggles power")
 click_item(pc.bridge.quick[1]);check(pc.engineering.visible,"Go to live systems")
 pc.leave_engineering()
 pc.select(0)
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_B)
 check(pc.page==2 and pc.fittings.visible and pc.tabs.all(func(b):return not b.visible),"Fitting is nested")
 press(JOY_BUTTON_A);check(pc.page==0 and pc.index==2,"Return from fittings")
 for expected in [1,3,pc.CLAN,pc.BUSINESS,pc.REPORTS,0]:
  press(JOY_BUTTON_RIGHT_SHOULDER)
  check(pc.page==expected,"Shoulder navigation to "+str(expected))
 press(JOY_BUTTON_LEFT_SHOULDER)
 check(pc.page==pc.REPORTS,"Wrap from Systems to Reports")
 click_item(pc.tabs[2])
 check(pc.page==3 and pc.boutique.filters[5].visible,"All six tabs fit above the market")
 click_item(pc.boutique.filters[3])
 check(pc.page==pc.CLAN and pc.items[pc.index].id=="clan-course" and ship.clan_course==0,"Selecting the route does not launch")
 await frame("ship-clan")
 pc.close();pc.open_terminal()
 client.set_process(false);client.profile_id=ship.profile;client.active=true
 client.tailor_available=true;client.tailor_checkout=true
 client.inventory={"sparks":233,"player_id":"local","supplies":{}}
 client.supplies_supported=true
 pc.open_service("tailor")
 var store={"player_id":"local","payments_available":true,"items":[]}
 for i in range(1,6):
  for style in pc.boutique.Garment.STYLES:
   var key:String=pc.boutique.SLOTS[i]
   var sku:String=style+"."+key
   var title:String=style.capitalize()+" set" if i==1 else pc.boutique.Garment.NAMES[style][i-2]
   store.items.append({"id":"offer-"+sku,"sku":sku,"kind":"garment","title":title,"owned":style=="merchant","price":[0,140,45,35,25,35][i]})
 client._packet({"id":client.tailor_request,"result":store})
 var shop=pc.boutique
 check(shop.visible and shop.visible_rows.size()==30,"All thirty offers")
 click_item(shop.buttons[3])
 check(pc.items[pc.index].offer.sku=="captain.set","Review the selected set")
 if not fixture.is_empty():
  check(shop.mirror.visible and shop.mannequin!=pilot and shop.garment!=null,"Separate dressing model")
 await frame("clothing-sets")
 click_item(shop.alternate)
 check(shop.in_cart and shop.cart.units()==0,"Visible empty basket")
 click_item(shop.payment);click_item(shop.payment)
 check(shop.cart.total()==140 and not shop.in_cart,"Add to basket without committing")
 # Fill and scroll a basket across pages, then return to the first offer.
 for i in [6,7]:
  click_item(shop.adds[i])
 await frame("shop-grid")
 click_item(shop.arrows[1])
 for i in [1,2]:
  click_item(shop.adds[i])
 check(shop.paging[0].visible and shop.offset==1 and shop.cart.units()==5,"Four rows per basket page")
 click_item(shop.alternate)
 click_item(shop.paging[0])
 check(shop.in_cart and shop.offset==0 and shop.payment.disabled,"Scroll back and block an unaffordable order")
 await frame("shop-scroll")
 for i in 4:click_item(shop.minus[1])
 check(shop.cart.total()==140 and not shop.paging[0].visible and not shop.payment.disabled,"Row edits keep the set")
 click_item(shop.filters[2])
 check(shop.visible_rows.size()==6 and pc.items[pc.index].offer.sku=="traveller.top","Tops only")
 press(JOY_BUTTON_DPAD_RIGHT)
 check(pc.items[pc.index].offer.sku=="mage.top","Move through filtered offers")
 if not fixture.is_empty():
  var before:float=shop.angle
  press(JOY_BUTTON_RIGHT_SHOULDER)
  check(shop.angle!=before,"Turn model")
 await frame("clothing-tops")
 check(client.tailor_request=="" and ship.walker.visual==pilot,"Browse without checkout or changing clothes")
 click_item(shop.adds[1])
 press(JOY_BUTTON_X)
 check(shop.in_cart and shop.cart.total()==185,"One button to basket")
 await frame("clothing-basket")
 press(JOY_BUTTON_DPAD_DOWN)
 press(JOY_BUTTON_DPAD_LEFT)
 check(shop.cart.total()==140,"Edit the selected line")
 press(JOY_BUTTON_X)
 check(not shop.in_cart and pc.items[pc.index].offer.sku=="mage.top" and shop.group=="top","Return to the same piece")
 click_item(shop.adds[1]);click_item(shop.alternate)
 click_item(shop.payment)
 check(shop.cart.phase=="review" and not shop.confirm_focus,"Review basket with Back selected")
 await frame("clothing-confirm")
 click_item(shop.cancel)
 check(shop.in_cart and shop.cart.total()==185 and client.tailor_request=="","No charge on cancel")
 click_item(shop.discard)
 click_item(shop.buttons[2])
 check(pc.action.disabled,"Owned garment")
 pc.cycle_category(1);check(shop.group=="bottom","Controller categories")
 pc.leave_page()
 check(shop.view==null and pc.page==pc.SERVICES and pilot==ship.walker.visual,"Dispose turntable on return")
 pc.close();client.disconnect_host()
 print("SHIP SHOWROOM: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
