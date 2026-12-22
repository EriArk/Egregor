# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
## Drive the real promenade panels, with no account, writes or server access.
var market
var shop

func check_frame():
 var skin=shop.Counter
 check(shop.shelf.get_rect()==skin.SHELF and shop.inspector.get_rect()==skin.DETAILS,"Stable shop panes on "+shop.page)
 check(shop.title.get_parent().get_rect()==skin.HEADER,"Keep header in place on "+shop.page)
 check(shop.note.get_parent().get_rect()==skin.FOOTER,"Keep footer in place on "+shop.page)
 check(shop.balance.position.x+skin.HEADER.position.x==skin.WALLET.position.x,"Wallet stays in the same spot on "+shop.page)
 check(shop.heading.visible!=shop.tabs.visible,"Avoid a duplicate title on "+shop.page)
 check(shop.board.size==skin.CANVAS and shop.board.scale.x>0,"Fit the shop to the screen")

func visit(service:String):
 var i:int=market.destinations.find_custom(func(d):return d.get("service","")==service)
 check(i>=0,"Find "+service)
 var spot:Dictionary=market.destinations[i]
 ship.walker.global_position=market.to_global(spot.position+Vector3.UP*.04)
 ship.walker.velocity=Vector3.ZERO
 await frames(3)
 market.desk.open(spot)
 if service in ["tailor","tea","curios"]:return
 shop.client.has_checkout=true
 shop.client.has_counter=true
 shop.loading=false;shop.status=""
 shop.world_data={"player_id":"pilot","seller_price":100,"payments_available":true,"places":[]}
 for n in range(1,13):
  shop.world_data.places.append({"slot":n,"weekly_price":150+n*5,"revision":"3","tenant_id":null if n%3!=1 else "merchant"})
 shop.render()

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var client=ship.avatar_client
 client.unavailable.disconnect(ship._identity_lost);client.disconnect_host()
 ship.store.directory="user://shelves-"+str(Time.get_ticks_usec())
 ship._load_profile("visitor");ship._pause(false);ship.training.dismiss_intro()
 await frames(5)
 var f=ship.flight
 f.reset(f.Regions.CONTACTS[f.Regions.BAZAAR_CONTACT].site)
 market=f.market;ship._outside(true)
 await frames(5)
 ship.message_time=0
 var fixture:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not fixture.is_empty():check(ship.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(fixture))),"SDK visitor")
 shop=market.desk.services
 shop.client.set_process(false)
 # A private dummy bridge exercises the real player basket without payments.
 var fake_bridge:=OS.get_environment("EGREGORE_COUNTER")==""
 if fake_bridge:
  OS.set_environment("EGREGORE_CART","user://unavailable-cart")
  ship.market_sheet=load("res://market/boardwalk/decision.gd").new()
  ship.add_child(ship.market_sheet)
  ship.move_child(ship.menu_nav,-1)
 client.set_process(false);client.inventory={"sparks":233,"player_id":"pilot"}
 await visit("stall")
 shop.goods_confirmed=true
 for n in 6:
  var title:String="Pecha Berry" if n%2 else "Oran Berry"
  shop.server_items.append({"id":str(n),"revision":"2","price":(n+1)*10,"seller_id":"merchant","presentation":{"title":title,"game":"Pokémon Emerald","icon":"star","facts":[{"label":"Quantity","value":str(n+1)}]}})
 shop.render()
 await frame("bazaar-stock")
 check_frame()
 var grid=shop.content.get_child(1)
 check(grid.columns>=2,"Multiple wares per row")
 var first=grid.get_child(0)
 check(first.size-Vector2.ONE*shop.Counter.RING*2==shop.Counter.TILE,"Use the same card size as clothing")
 var old_name=shop.world_data.places[0].get("tenant_name")
 shop.world_data.places[0].tenant_name="A very long name for a seafaring merchant with a stall on the promenade"
 shop.render();await frames(3);check_frame()
 shop.world_data.places[0].tenant_name=old_name
 shop.render();await frames(3)
 grid=shop.content.get_child(1)
 grid.get_child(1).grab_focus()
 check(shop.focused_row==1 and grid.get_child(1).inspected,"Inspect from focus")
 check(shop.basket.visible,"Visible cart entry even when empty")
 shop.basket.pressed.emit()
 check(shop.in_cart,"Open empty basket")
 market.desk.cancel()
 check(not shop.in_cart and market.modal,"Back goes to the same stall")
 shop.buy_good(shop.server_items[0]);shop.buy_good(shop.server_items[1])
 shop.toggle_cart()
 check(shop.in_cart and shop.order.total()==30,"Two individual listings")
 await frame("player-basket")
 check_frame()
 var sheet=ship.market_sheet
 shop.order.stall=shop.selected;shop.order.phase="review"
 sheet.review_order(shop.order,shop.answer_cart)
 await frame("player-confirm")
 check(root.gui_get_focus_owner().text=="Back","Cancel by default")
 var pad:=InputEventJoypadButton.new();pad.button_index=JOY_BUTTON_DPAD_RIGHT;pad.pressed=true
 root.push_input(pad,true)
 check(sheet.submit.has_focus(),"Reach purchase by pad")
 pad.pressed=false;root.push_input(pad,true)
 sheet.face(false)
 check(shop.order.phase=="browse" and shop.order.total()==30,"Cancel retains both")
 shop.drop(shop.order.lines.values()[0],-1)
 check(shop.order.total()==20,"Remove one")
 shop.drop({},0)
 check(shop.order.units()==0,"Clear")
 shop.buy_good(shop.server_items[0])
 check(shop.order.units()==1,"Can shop again")
 market.desk.cancel();market.desk.cancel()
 check(shop.order.units()==0,"Leaving a stall clears its order")
 client.inventory.sparks=533
 await visit("office")
 shop.select_place(2)
 await frame("bazaar-rent")
 check_frame()
 check(shop.detail.find_children("*","Label",true,false).any(func(l):return l.text.contains("260 Sparks total")),"Full weekly fee")
 shop.page="sellers";shop.seller=2;shop.seller_offers=[{"id":"Chef_Female","price":100}];shop.render()
 await frame("stall-keeper")
 check_frame()
 check(shop.content.get_child(0).get_child_count()==12,"All keepers")
 sheet.present({"ticket":"rent","action":"rent","slot":2,"price":160,"seller_price":100,"keeper":"Chef","ready":true})
 await frame("stall-confirm")
 check(sheet.submit.text=="Rent for 260 Sparks","Keeper included in final price")
 sheet.dismiss()
 client.inventory.sparks=259
 await process_frame;await process_frame
 check(shop.detail.find_children("*","Button",true,false).any(func(b):return b.text=="Rent for 260 Sparks" and b.disabled),"One Spark short cannot rent")
 client.inventory.sparks=260
 await process_frame;await process_frame
 check(shop.detail.find_children("*","Button",true,false).any(func(b):return b.text=="Rent for 260 Sparks" and not b.disabled),"Exact balance can rent")
 market.desk.cancel()
 check(shop.page=="places","Back to map")
 client.inventory.sparks=533
 shop.world_data={"player_id":"pilot","seller_price":100,"payments_available":true,"places":[]}
 shop.status="";shop.client.has_counter=true;shop.client.has_checkout=true
 shop.page="mine";shop.server_items=[{"id":"test","revision":"1","price":42,"seller_id":"pilot","state":"listed","presentation":{"title":"Oran Berry","game":"Pokémon Emerald"}}]
 shop.goods_confirmed=true;shop.loading=false;shop.render()
 await frame("my-listings")
 check_frame()
 check(shop.detail.find_children("*","Button",true,false).any(func(b):return b.text=="Change price" and not b.disabled),"Seller actions")
 sheet.present({"ticket":"page","picker":true,"action":"list","slot":2,"next":true,"items":[{"title":"Pecha Berry","game":"Pokémon Emerald","state":"stored"},{"title":"Oran Berry","game":"Pokémon Emerald","state":"stored"}]})
 await frame("stall-chooser")
 check(sheet.submit.text=="Next page","Item picker has a next page")
 sheet.present({"ticket":"edit","ready":true,"action":"reprice","slot":2,"price":42,"subject":"Oran Berry","origin":"Pokémon Emerald"})
 sheet.digit("5");sheet.digit("8")
 check(sheet.amount=="58" and not sheet.submit.disabled,"First digit replaces the old price")
 await frame("stall-price")
 sheet.digit("Clear")
 check(sheet.submit.disabled,"No zero price")
 for i in 14:sheet.digit("9")
 check(sheet.amount.to_int()<=2147483647,"Price limit")
 sheet.present({"ticket":"retry","retry":true,"ready":true,"action":"list","slot":2,"price":42,"subject":"Oran Berry"})
 check(sheet.number==null and sheet.submit.text=="Check receipt","Never reprice a pending order")
 sheet.present({"ticket":"play","action":"festival","price":5,"subject":"Toy Gallery · 5 shots","origin":"Festival Park","ready":true})
 check(sheet.submit.text=="Play for 5 Sparks","Ticket purchase inside the game")
 sheet.dismiss();market.desk.cancel()
 if fake_bridge:OS.unset_environment("EGREGORE_CART")
 client.set_process(false);client.profile_id=ship.profile;client.active=true
 client.tailor_available=true;client.tailor_checkout=true
 client.inventory={"sparks":233,"player_id":"local"}
 var pc=ship.computer
 var offers:=[]
 for style in pc.boutique.Garment.STYLES:
  for part in ["set","hat","top","bottom","boots"]:
   var sku:String=style+"."+part
   offers.append({"id":sku,"kind":"garment","sku":sku,"title":style.capitalize()+" "+part,"price":140 if part=="set" else 35})
 offers.append({"id":"meal.steak","kind":"food","sku":"steak","title":"Seared steak","price":10,"effects":{"health":35}})
 offers.append({"id":"metal","kind":"material","sku":"Steel","title":"Steel","price":8})
 for kind in ["tailor","tea","curios"]:
  await visit(kind)
  client._packet({"id":client.tailor_request,"result":{"player_id":"local","payments_available":true,"items":offers}})
  check(pc.boutique.is_visible_in_tree() and pc.shop_kind==kind,"Walk-in "+kind)
  if kind=="tailor":
   click_item(pc.boutique.filters[1])
   click_item(pc.boutique.buttons[3])
   check(pc.items[pc.index].offer.sku=="captain.set","Same look on the island")
   if not fixture.is_empty():check(pc.boutique.mannequin!=ship.walker.visual and pc.boutique.mirror.visible,"Fitting uses a copy")
  else:
   check(pc.items.size()==1,"Counter filter")
   pc.activate();pc.activate()
   check(pc.boutique.cart.units()==2,"Two portions or cartridges")
  await frame("bazaar-"+kind)
  pc.leave_page()
 await frames(2)
 check(ship.walker.visual.visible,"Restore player after checkout")
 check(ship.walker.walking and not market.modal,"Leave store on foot")
 print("MARKET SHELVES: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
