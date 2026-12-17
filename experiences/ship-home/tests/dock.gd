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

func run() -> void:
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
 tap(JOY_BUTTON_B);await frames(3)
 check(a.world.orbital.job.get("id")==offer.id and a.target==offer.target,"Accept and plot")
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
 check(not dock.visible and h.instruments.visible and w.seated,"Back to instruments without launching")
 tap(JOY_BUTTON_BACK);await frames(2)
 check(dock.visible,"Select reopens local link")
 key(JOY_BUTTON_A,true);await frames(60);key(JOY_BUTTON_A,false);await frames(2)
 check(not w.seated and not dock.visible,"Hold to stand at berth")
 pc.open(0,0)
 check(find_row(pc,"orbit-job")<0 and find_row(pc,"passenger-board")<0 and find_row(pc,"warehouse")<0,"No offers on ship")
 pc.select(find_row(pc,"logbook"));tap(JOY_BUTTON_B);await frames(3)
 check(pc.page==pc.LOGBOOK and find_row(pc,"orbit-job")>=0,"Active work in journal")
 await shot("logbook")
 tap(JOY_BUTTON_A);pc.select(find_row(pc,"signals"));tap(JOY_BUTTON_B)
 check(pc.page==pc.SIGNALS and find_row(pc,"quiet")>=0,"No invented calls")
 a.world.rescue_story="answered";pc.refresh()
 check(find_row(pc,"lark")>=0,"Live SOS in Signals")
 pc.close()
 for site in a.world.PORTS:
  f.reset(a.CATALOG[site].site);pc.open_terminal()
  check(pc.portal.visible and pc.portal.berth==site and pc.portal.keys.has("stock"),"Generator connects "+a.CATALOG[site].name)
  check(pc.portal.keys.has("repair")==a.world.Service.station(site),"Infrastructure determines service")
  check("tailor" in pc.portal.keys,"Garments available at every port")
  check(("bazaar" in pc.portal.keys)==(site==R.BAZAAR_CONTACT and pc.bazaar_installed()),"Plaza only on Bazaar Island")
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
 client.tailor_available=true;client.tailor_checkout=true;client.inventory={"sparks":100,"player_id":"local"}
 pc.open_service("tailor")
 var sample_store={"player_id":"local","payments_available":true,"items":[
  {"id":"tea","kind":"food"},{"id":"coat","sku":"traveller.top","kind":"garment","title":"Coat","price":40},
  {"id":"boots","sku":"traveller.boots","kind":"garment","title":"Boots","owned":true,"price":35}]}
 client._packet({"id":client.tailor_request,"result":sample_store})
 check(pc.items.size()==2 and pc.action.visible and not pc.action.disabled,"Clothes only, available in standalone")
 check(pc.entries.columns==2 and pc.previews.visible and pc.previews.get_child_count()==1 and pc.previews.get_child(0).column==1,"Tailor matches coat SKU to its image")
 var set_art=pc.item_art({"id":"outfit","offer":{"sku":"mage.set"}})
 check(set_art!=null and set_art.row==1 and set_art.column==0,"Full look has a full outfit image")
 if set_art:set_art.free()
 pc.select(1);check(pc.action.disabled,"Owned items cannot be bought again")
 pc.select(0);pc.activate()
 var request:String=client.tailor_request
 check(client.pending[request].method=="bazaar.checkout" and pc.action.disabled,"One review for the selected price")
 pc.activate();check(request==client.tailor_request,"Block duplicate checkout")
 client._packet({"id":request,"error":{"code":"review_cancelled"}})
 check(client.inventory.sparks==100 and not pc.action.disabled,"Cancel without payment")
 pc.activate();client._packet({"id":client.tailor_request,"error":{"code":"checkout_pending"}})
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
   for stop in [[Vector3(0,.1,-4),"skyport"],[Vector3(-4,.1,6),"skywheel"],[Vector3(5,.1,-12),"market_stall"]]:
    w.global_position=f.skyport.to_global(stop[0])
    check(h._station()==stop[1],"Harbor action "+stop[1])
   var floor_query:=PhysicsRayQueryParameters3D.new()
   floor_query.collision_mask=f.WALK_LAYER
   var last:=-1.
   for step in 87:
    var pos:=Vector3(0,0,-36.+.5*step)
    floor_query.from=f.skyport.to_global(pos+Vector3.UP*1.5)
    floor_query.to=f.skyport.to_global(pos-Vector3.UP*2)
    var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(floor_query)
    if hit.is_empty():check(false,"Missing ramp floor at "+str(pos));break
    var height:float=f.skyport.to_local(hit.position).y
    check(absf(height-last)<.22,"Walkable pier at "+str(pos))
    last=height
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
 f.reset(0);w.sit();h._show_dock()
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_B);await frames(3)
 check(not w.seated and h.riding,"Disembark by boarding lift")
 if errors.is_empty():print("PASS: ",a.world.PORTS.size()," ports, touch, dock, local services, offices, plot, journal, SOS, save rollback, island, lab and lift")
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
