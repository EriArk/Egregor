# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
## Run from a staged standalone game with the pinned Crates plaza.
func button(code:int):
 for press in [true,false]:
  var e:=InputEventJoypadButton.new()
  e.button_index=code;e.pressed=press
  root.push_input(e,true)

func test_wallet(market):
 var feed=h.computer.captain_freight
 var client=h.avatar_client
 client.set_process(false);client.active=true;client.profile_id=h.profile
 client.boarding_authorized=true;client.dispatch_enabled=true;client.dispatch_player="pilot"
 client.inventory={"sparks":12};client.pending.clear()
 feed.account_id="pilot";feed.profile=h.profile;feed.ready_manifest=true;feed.spending=true
 feed.exchange_quote={"cost":100,"sparks":10,"limit":10,"cursor":0,"policy":"carrier-v1"}
 # This fixture already represents a freshly received manifest. Hold the
 # next background poll until after the exchange, including screenshot frames.
 feed.read_required=false;feed.last_course=feed.course();feed.next_poll=Time.get_ticks_msec()+60000
 feed.site=h.flight.Regions.BAZAAR_CONTACT;feed.berth={"port":feed.site,"departed":null};feed.balance=260
 h.message=""
 feed.record_income({"flight":200,"mining":40})
 check(h.message.is_empty(),"Existing income at sign-in is silent")
 feed.record_income({"flight":200,"mining":40,"hunting":20})
 check("+20 cr" in h.message,"Show newly earned credits")
 h.message=""
 feed.record_income({"flight":200,"mining":40,"hunting":20})
 check(h.message.is_empty(),"Manifest refresh is silent")
 var booth=market.desk.exchange
 h.flight.avionics.world.pay_local(feed.site,30)
 var row:Dictionary=market.destinations.filter(func(d):return d.has("exchange"))[0]
 var video=root.get_node("GameDisplay")
 for family in ["Switch","Xbox","PlayStation"]:
  video.values["Controller layout"]=family
  var south:bool=family!="Switch"
  market.desk.open(row)
  check(not booth.trade.disabled and booth.rate.text=="100 cr   →   10 Sparks",family+" quote")
  check("290 credits" in booth.wallet.text and "260 cr eligible" in booth.note.text and "190 cr" in booth.note.text,"Exchange shows total, eligible amount and total after conversion")
  await frames(2)
  if family=="Xbox":await shot("boardwalk-exchange")
  booth.more.grab_focus()
  button(JOY_BUTTON_A if south else JOY_BUTTON_B)
  check(booth.lots==2,family+" increase amount")
  button(JOY_BUTTON_B if south else JOY_BUTTON_A)
  check(not market.modal and client.pending.is_empty(),family+" back without exchange")
 # A new server may include starter funds. Keep total purchasing power
 # separate from the earned amount, including a zero-lot quote.
 feed.balance=1260
 feed.exchange_quote.merge({"eligible":260,"limit":2},true)
 market.desk.open(row)
 var report:Dictionary=h.computer.local_credit_report(h.flight.avionics.world,-1)
 check("1290 credits" in booth.wallet.text and "260 cr eligible" in booth.note.text and "1190 cr" in booth.note.text,"Exchange separates starter funds from earnings")
 check(report.measure=="1290 cr" and "260 cr eligible" in report.body and "purchases only" in report.body,"Captain sees spendable and exchangeable amounts")
 feed.balance=1000;feed.exchange_quote.merge({"eligible":0,"limit":0},true)
 booth.refresh()
 check(booth.trade.disabled and booth.note.text.begins_with("0 cr eligible") and "purchases only" in booth.note.text,"Starter credits alone cannot be exchanged")
 feed.balance=260;feed.exchange_quote.erase("eligible");feed.exchange_quote.limit=10
 booth.refresh()
 booth.trade.grab_focus();button(JOY_BUTTON_A)
 var sent:String=feed.ticket
 check(sent!="" and client.pending.get(sent,{}).get("method")=="workshop.exchange","One dispatch order")
 booth.confirm()
 check(client.pending.size()==1,"Duplicate submission blocked")
 client._packet({"id":sent,"result":{"player_id":"pilot","balance":160,"received":10,"sparks":22,"cursor":100}})
 check(feed.balance==160 and "22 Sparks" in booth.wallet.text and booth.trade.disabled,"Both balances update on receipt")
 booth.close();client.disconnect_host()

func run():
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.avatar_client.endpoint_override="user://missing-boardwalk-endpoint.json"
 h.store.directory="user://test-"+str(Time.get_ticks_usec());h._load_profile("trial");h._pause(false)
 await frames(5)
 var f=h.flight
 f.reset(f.Regions.CONTACTS[f.Regions.BAZAAR_CONTACT].site)
 w=h.walker
 var market=f.market
 check(market!=null and not market.on_foot,"Market is present before landing")
 h.computer.open_terminal()
 check(not "bazaar" in h.computer.portal.keys,"No gateway in local services")
 h.computer.close();h._outside(true)
 await frames(5)
 check(market.on_foot and market.counter_names.size()==12,"Public island has 12 stalls")
 for client in [market.desk.services.client,market.desk.festival.wallet,market.desk.festival.cup]:
  check(client.endpoint_override==h.avatar_client.endpoint_override,"Use the captain's SDK connection")
 if out!="" and DisplayServer.get_name()!="headless":
  h.training.dismiss_intro();h.message_time=0
  var fixture:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
  if not fixture.is_empty():check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(fixture))),"Pilot on promenade")
  for z in [24,10]:
   w.global_position=market.to_global(Vector3(0,.04,z))
   w.velocity=Vector3.ZERO
   w.yaw=0.;w.pitch=-.19
   await frames(6)
   await shot("promenade-"+str(z))
 # Check actual physics on the walking route from the pad to the wheel.
 var points:=[Vector3(-22,0,43),Vector3(0,0,43),Vector3(0,0,14),Vector3(0,0,59),Vector3(0,0,73)]
 var last_height:=0.
 for i in range(1,points.size()):
  var n:=ceili(points[i-1].distance_to(points[i])/.35)
  for step in range(n+1):
   var at:Vector3=market.to_global(points[i-1].lerp(points[i],float(step)/n))
   var query:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.5,at-Vector3.UP,f.WALK_LAYER)
   var hit:=w.get_world_3d().direct_space_state.intersect_ray(query)
   if hit.is_empty():check(false,"Gap in promenade "+str(market.to_local(at)));break
   var height:float=hit.position.y-at.y
   if absf(height-last_height)>.22:check(false,"Step in promenade "+str(market.to_local(at)));break
   last_height=height
 var count:={}
 for row:Dictionary in market.destinations:
  var kind:String=row.get("service",row.get("festival",""))
  if row.has("exchange"):kind="exchange"
  if row.has("ride"):kind="ride"
  if row.has("seat"):kind="seat"
  if kind=="" or count.has(kind):continue
  w.global_position=market.to_global(row.position+Vector3.UP*.04)
  w.velocity=Vector3.ZERO
  await frames(3)
  check(h._station()=="boardwalk","Context "+kind+" · "+h._station())
  if h._station()!="boardwalk":continue
  h._interact()
  await frames(3)
  if kind in ["tea","tailor","curios"]:
   check(h.computer.boutique.is_visible_in_tree() and h.computer.shop_kind==kind,"Open public shop "+kind)
   h.computer.leave_page()
  elif kind in ["ride","seat"]:
   check(h.leisure==market.seat_anchor,"Sitting at "+kind)
   h._end_leisure()
  else:
   check(market.modal and (market.desk.services.visible or market.desk.festival.visible or market.desk.exchange.visible),"Open "+kind)
   if kind in ["rings","gallery"]:await shot("boardwalk-"+kind)
   if kind in ["rings","gallery","arena"]:
    check(market.desk.service_camera.global_position.distance_to(w.global_position)<8,"Camera follows island at "+kind)
   if kind in ["rings","gallery"]:
    var games=market.desk.festival
    games._practice()
    if kind=="rings":
     var ground=games.ground
     var point:Vector3=ground.board_point(Vector2(-.7,-.19))+Vector3.UP*(ground.PEG_HEIGHT+.016)
     var mouse:=InputEventMouseButton.new()
     mouse.position=market.desk.service_camera.unproject_position(ground.to_global(point))
     mouse.button_index=MOUSE_BUTTON_LEFT;mouse.pressed=true;root.push_input(mouse,true)
     check(ground.aim.distance_to(Vector2(-.7,-.19))<.02 and games.tries.size()==1,"Click ring on the moving island")
    else:
     var space:=InputEventKey.new()
     space.keycode=KEY_SPACE;space.physical_keycode=KEY_SPACE;space.pressed=true
     root.push_input(space,true)
     check(games.tries.size()==1,"Space plays exactly once at the gallery")
   market.desk.cancel()
  await frames(2)
  check(not market.modal and w.walking and w.camera.current and not h.clan_visit,"Back on foot "+kind)
  count[kind]=1
 for kind in ["stall","office","tea","tailor","curios","rings","gallery","arena","exchange","ride","seat"]:
  check(kind in count,"Missing "+kind)
 w.global_position=f.harbor.to_global(f.harbor.DESKS.quay_shuttle+Vector3.LEFT)
 w.velocity=Vector3.ZERO
 await frames(3)
 check(h._station()=="island_depot","Pier C has local services in place of a second entrance")
 await test_wallet(market)
 h._outside(false)
 await frames(3)
 check(market.desk==null and not market.on_foot,"Leave shops on boarding")
 print("Boardwalk: ",count.keys()," failures ",errors.size())
 quit(int(not errors.is_empty()))
