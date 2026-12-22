# SPDX-License-Identifier: GPL-3.0-or-later
extends "drift.gd"

func find_row(pc,id:String) -> int:
 return pc.items.find_custom(func(row):return row.id==id)

func pointer(at:Vector2) -> void:
 for down in [true,false]:
  var click:=InputEventMouseButton.new()
  click.button_index=MOUSE_BUTTON_LEFT;click.position=at;click.pressed=down
  root.push_input(click,true)

func touch(at:Vector2) -> void:
 for down in [true,false]:
  var event:=InputEventScreenTouch.new();event.position=at;event.pressed=down
  root.push_input(event,true)

func check_station_reads():
 var peer=preload("res://scripts/workshop_client.gd").new()
 peer.active=true;peer.profile_id="test"
 var replies:=[]
 peer.dispatch_reply.connect(func(id,method,data,issue):replies.append([id,method,data,issue]))
 for method in ["manifest","corridor"]:
  var args={"expected_player_id":"test"}
  if method=="corridor":args.action="read"
  var key=peer.send_dispatch(method,args)
  peer.outgoing.clear()
  peer._packet({"id":key,"error":{"code":"backend_unavailable"}})
  check(replies.is_empty() and peer.pending.has(key),"Station reads survive a lost connection")
  var entry:Dictionary=peer.pending[key]
  peer._retry_read(key,entry,entry.retry_read.due-1)
  check(peer.outgoing.is_empty(),"Respect delay before retry")
  peer._retry_read(key,entry,entry.retry_read.due)
  var packet=JSON.parse_string(peer.outgoing.get_string_from_utf8())
  check(packet.id==key and packet.params==args,"Retry the same read and account")
  peer._packet({"id":key,"result":{"player_id":"test"}})
  check(replies==[[key,method,{"player_id":"test"},""]],"Only deliver final station reply")
  replies.clear()
 for method in ["corridor","spend","exchange","freight","berth","service","flight"]:
  var key=peer.send_dispatch(method,{"action":"deliver"})
  peer._packet({"id":key,"error":{"code":"backend_unavailable"}})
  check(not peer.pending.has(key) and replies.size()==1,"Do not automatically retry "+method)
  replies.clear()
 var key=peer.send_dispatch("manifest",{})
 peer._packet({"id":key,"error":{"code":"service_busy"}})
 peer.profile_id="other"
 peer.outgoing.clear()
 var entry:Dictionary=peer.pending[key]
 peer._retry_read(key,entry,entry.retry_read.due)
 check(peer.outgoing.is_empty() and replies[0][3]=="identity_changed","Do not reuse a read for another pilot")
 peer.free()

func run() -> void:
 check_station_reads()
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://dock-qa-"+str(Time.get_ticks_usec());h._load_profile("pilot");h._pause(false)
 w=h.walker;r=h.echoes;f=h.flight;a=f.avionics;e=h.eva
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":h._appearance(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 await frames(6)
 var pc=h.computer
 var dock=h.dock
 f.reset(0);w.sit()
 f.interact();f.tick(2.,Vector2.ZERO,0,0,Vector2.ZERO,false);a.select(0)
 f.interact();f.interact()
 check(f.mode==f.Mode.LANDING,"Approach from free flight")
 for i in 110:
  if f.mode==f.Mode.BERTH:break
  h._physics_process(.1)
 await frames(46)
 check(dock.visible and w.seated and not h.instruments.visible,"Landed in pilot seat")
 if not dock.visible:quit(1);return
 tap(JOY_BUTTON_DPAD_RIGHT);tap(JOY_BUTTON_DPAD_LEFT);await frames(2)
 await shot("arrived")
 tap(JOY_BUTTON_B);await frames(5)
 check(pc.portal.visible and not dock.visible and pc.page==pc.SERVICES,"Dock opens local services")
 check(pc.portal.keys.has("yard") and pc.portal.keys.has("riders"),"Working yard and passenger hub")
 await shot("services")
 tap(JOY_BUTTON_B);await frames(6)
 check(pc.page==pc.BOARD and find_row(pc,"orbit-job")>=0,"Controller reaches mission board")
 await shot("board")
 tap(JOY_BUTTON_RIGHT_SHOULDER);await frames(2)
 check(pc.desk.selected==1 and pc.items.all(func(row):return row.office==1),"Office filter")
 var offer:Dictionary=pc.items[0].plan
 var previous:int=a.target
 tap(JOY_BUTTON_B);await frames(3)
 check(a.world.orbital.job.get("id")==offer.id and a.target==previous and h.store.tracked_job==offer.id,"Accept without changing course")
 tap(JOY_BUTTON_A);await frames(2)
 check(pc.portal.visible,"Board returns to local terminal")
 a.hull=65;a.fuel=14
 var budget:int=a.world.pay_local(0,100)
 var charge:int=pc.wallet.service_price()
 var repair:int=pc.portal.keys.find("repair")
 pointer(pc.portal.get_global_transform()*pc.portal.boxes[repair].get_center());await frames(3)
 check(pc.page==pc.MAINTENANCE and pc.items.size()==4 and a.hull==65 and a.fuel==14,"Review services without paying")
 h.store.writable=false
 tap(JOY_BUTTON_B)
 check(a.hull==65 and a.fuel==14 and a.world.captain_credits==budget,"No repair on failed write")
 h.store.writable=true
 pointer(pc.action.get_global_transform()*(pc.action.size*.5))
 check(a.hull==100 and a.fuel==a.TANK,"Pointer service at equipped dock")
 check(charge>0 and a.world.captain_credits==budget-charge,"Station collects the displayed fee once")
 pc.service_hull()
 check(a.world.captain_credits==budget-charge,"No repeated fee on a serviced ship")
 tap(JOY_BUTTON_A);await frames(2)
 check(pc.portal.visible,"Return from service to terminal")
 tap(JOY_BUTTON_A);await frames(2)
 check(not pc.visible and dock.visible and w.seated,"Leave terminal in seat")
 tap(JOY_BUTTON_A);await frames(3)
 # Helm display visibility is restored by _process, not a physics tick.
 await process_frame;await process_frame
 check(not dock.visible and h.instruments.visible and w.seated,"Back to instruments without launching")
 tap(JOY_BUTTON_BACK);await frames(2)
 check(dock.visible,"Select reopens local link")
 key(JOY_BUTTON_A,true);await frames(60);key(JOY_BUTTON_A,false);await frames(2)
 await preload("helm_wait.gd").settle(w)
 check(not w.seated and not dock.visible,"Hold to stand at berth")
 pc.open(0,0)
 check(find_row(pc,"orbit-job")<0 and find_row(pc,"passenger-board")<0 and find_row(pc,"warehouse")<0,"No offers on ship")
 tap(JOY_BUTTON_LEFT_SHOULDER);check(pc.page==pc.REPORTS,"Reports on board")
 pc.select(find_row(pc,"logbook"));tap(JOY_BUTTON_B);await frames(3)
 check(pc.page==pc.LOGBOOK and find_row(pc,"orbit-job")<0 and not a.world.orbital.job.is_empty(),"Log leaves current work in Journal")
 await shot("logbook")
 tap(JOY_BUTTON_A);check(pc.page==pc.REPORTS,"Log back to reports")
 pc.close();check(h.approach_station("radio-scanner"),"Reach the independent receiver");h._interact()
 check(pc.page==pc.SIGNALS and find_row(pc,"quiet")>=0,"No invented calls")
 a.world.rescue_story="answered";pc.refresh()
 check(find_row(pc,"lark")>=0,"Live SOS in Signals")
 pc.close()
 for site in a.world.PORTS:
  f.reset(a.CATALOG[site].site);pc.open_terminal()
  check(pc.portal.visible and pc.portal.berth==site and pc.portal.keys.has("stock"),"Generator connects "+a.CATALOG[site].name)
  check(pc.portal.keys.has("repair")==a.world.Service.station(site),"Infrastructure determines service")
  check("tailor" in pc.portal.keys,"Garments available at every port")
  check("bazaar" not in pc.portal.keys,"The plaza is reached on foot")
  var links:Array=pc.portal.keys.duplicate()
  for desk in links:
   if desk in ["repair","back","bazaar"]:continue
   pc.open_service(desk)
   check(pc.visible and pc.page!=pc.SERVICES and not pc.items.is_empty(),"Live destination "+desk+" at "+a.CATALOG[site].name)
   pc.leave_page()
   check(pc.page==pc.SERVICES,"Back from "+desk)
  pc.close()
 f.reset(0);pc.open_terminal()
 var client=h.avatar_client
 client.set_process(false);client.profile_id=h.profile;client.active=true
 client.tailor_available=true;client.tailor_checkout=true;client.supported=true
 client.inventory={};client.busy=false
 pc.open_service("tailor")
 var sample_store={"player_id":"local","payments_available":true,"items":[
  {"id":"tea","kind":"food"},{"id":"coat","sku":"traveller.top","kind":"garment","title":"Coat","price":40},
  {"id":"boots","sku":"traveller.boots","kind":"garment","title":"Boots","owned":true,"price":35}]}
 client._packet({"id":client.tailor_request,"result":sample_store})
 var stock_id:=str(client.serial)
 check(pc.items[0].id=="catalogue" and pc.action.disabled,"Do not sell before receiving the wallet")
 for reason in ["service_busy","backend_unavailable"]:
  client._packet({"id":stock_id,"error":{"code":reason}})
  check(client.busy and client.pending.has(stock_id),"Hold checkout until read recovery")
  var entry:Dictionary=client.pending[stock_id]
  client.outgoing.clear()
  client._retry_read(stock_id,entry,entry.retry_read.due)
  var retry=JSON.parse_string(client.outgoing.get_string_from_utf8())
  check(retry.method=="workshop.get" and retry.id==stock_id,"Retry only the failed inventory read")
 client._packet({"id":stock_id,"error":{"code":"backend_unavailable"}})
 check(not pc.action.disabled and pc.items[0].id=="catalogue","A failed wallet read leaves a working refresh")
 pc.activate()
 check(client.tailor_request!="" and client.busy,"Refresh both the stock and the wallet")
 client._packet({"id":str(client.serial),"result":{"sparks":100,"player_id":"local"}})
 client._packet({"id":str(client.serial),"result":{"items":[]}})
 client._packet({"id":client.tailor_request,"result":sample_store})
 client.supported=false
 check(pc.items.size()==2 and pc.action.visible and not pc.action.disabled,"Clothes only, available in standalone")
 check(pc.entries.columns==2 and pc.previews.visible and pc.previews.get_child_count()==1 and pc.previews.get_child(0).column==1,"Tailor matches coat SKU to its image")
 var set_art=pc.item_art({"id":"outfit","offer":{"sku":"mage.set"}})
 check(set_art!=null and set_art.row==1 and set_art.column==0,"Full look has a full outfit image")
 if set_art:set_art.free()
 pc.select(1);check(pc.action.disabled,"Owned items cannot be bought again")
 pc.select(0);pc.activate()
 var shop=pc.boutique
 check(client.tailor_request=="" and shop.cart.total()==40,"Adding does not pay")
 shop.begin()
 check(shop.cart.phase=="review" and client.tailor_request=="","Review in game")
 shop.approve();shop._process(.2)
 var request:String=client.tailor_request
 check(client.pending[request].method=="bazaar.checkout" and pc.action.disabled,"One review for the selected price")
 pc.activate();check(request==client.tailor_request,"Block duplicate checkout")
 check(not client.pending[request].has("retry_read"),"Never replay payments")
 client._packet({"id":request,"error":{"code":"review_cancelled"}})
 shop._process(.2)
 check(client.inventory.sparks==100 and not pc.action.disabled,"Cancel without payment")
 shop.begin();shop.approve();shop._process(.2);client._packet({"id":client.tailor_request,"error":{"code":"checkout_pending"}})
 shop._process(.2)
 client._packet({"id":client.tailor_request,"result":sample_store})
 check(pc.items[0].id=="receipt","Recover ambiguous checkout before new order")
 pc.activate();client._packet({"id":client.tailor_request,"result":{"player_id":"local"}})
 sample_store.items[1].owned=true
 client._packet({"id":client.tailor_request,"result":sample_store})
 check(pc.items[0].id=="coat" and pc.action.disabled,"Host receipt refreshes ownership")
 pc.close();client.disconnect_host()
 if pc.bazaar_installed():
  f.reset(R.CONTACTS[R.BAZAAR_CONTACT].site)
  check(is_instance_valid(f.skyport),"Shared waterfront staged with the Bazaar pack")
  if f.skyport:
   h._outside(true)
   await frames(2)
   check(f.market.on_foot and f.market.port==f.skyport,"Dock feeds the island promenade")
   w.global_position=f.harbor.to_global(f.harbor.DESKS.quay_shuttle)
   check(h._station()=="island_depot","Quay services at the old transfer point")
   h._outside(false)
 f.reset(1);pc.open_terminal()
 check(pc.portal.visible and not pc.portal.keys.has("repair") and not pc.portal.keys.has("yard"),"Island depot has no yard or service")
 await frames(4);await shot("island")
 touch(pc.portal.get_global_transform()*pc.portal.boxes[0].get_center())
 check(pc.page==pc.BOARD,"Touch opens island board exactly once")
 pc.close()
 f.reset(6);w.sit();pc.open_terminal()
 check(pc.portal.keys.has("science") and not pc.portal.keys.has("gear"),"Research post")
 pc.open_service("science")
 check(pc.page==pc.RESEARCH and find_row(pc,"sounding-18")>=0,"Research requests from the correct issuer")
 check(find_row(pc,"field-pilot")>=0,"Can join a laboratory team from the helm")
 await frames(4);await shot("research")
 pc.close();h._leave_pilot()
 await preload("helm_wait.gd").settle(w)
 f.reset(0);w.sit();h._show_dock()
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_B);await frames(3)
 check(not w.seated and h.riding,"Disembark by boarding lift")
 if errors.is_empty():print("PASS: ",a.world.PORTS.size()," ports, touch, dock, local services, offices, plot, journal, SOS, save rollback, island, lab and lift")
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
