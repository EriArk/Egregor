# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
## Drive the real promenade panels, with no account, writes or server access.
var market
var shop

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
 await visit("stall")
 shop.goods_confirmed=true
 for n in 6:
  var title:String="Pecha Berry" if n%2 else "Oran Berry"
  shop.server_items.append({"id":str(n),"revision":"2","price":(n+1)*10,"seller_id":"merchant","presentation":{"title":title,"game":"Pokémon Emerald","icon":"star","facts":[{"label":"Quantity","value":str(n+1)}]}})
 shop.render()
 await frame("bazaar-stock")
 var grid=shop.content.get_child(1)
 check(grid.columns>=2,"Multiple wares per row")
 grid.get_child(1).grab_focus()
 check(shop.focused_row==1 and grid.get_child(1).inspected,"Inspect from focus")
 market.desk.cancel()
 await visit("office")
 shop.select_place(2)
 await frame("bazaar-rent")
 check(shop.detail.find_children("*","Label",true,false).any(func(l):return l.text.contains("260 Sparks total")),"Full weekly fee")
 market.desk.cancel()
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
