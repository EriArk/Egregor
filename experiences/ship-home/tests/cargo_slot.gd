# SPDX-License-Identifier: GPL-3.0-or-later
extends "service_deck.gd"

func look(name_value:String) -> void:
 var base:Node3D=home.studio.service.cargo
 await shot(name_value,true,base.to_global(Vector3(.55,1.26,2.96)),base.to_global(Vector3(0,.96,.25)))

func walk_up() -> void:
 var rack:Node3D=home.studio.service.cargo
 var at:Vector3=rack.to_global(Vector3(.64,0,.94))
 home.walker.position=Vector3(at.x,home.Art.LOWER_Y+.09,at.z)
 for frame in 10:await physics_frame
 check(home._station()=="cargo-slot" and home.walker.is_on_floor(),"Reach the cartridge from the aisle")

func use_slot() -> void:
 press(JOY_BUTTON_X)
 for frame in 45:await physics_frame

func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 var store=home.store
 store.directory="user://modules-"+str(Time.get_ticks_usec())
 home._load_profile("captain");home._pause(false);home.training.dismiss_intro()
 var pc=home.computer
 var a=home.flight.avionics
 var w=a.world
 var slot=w.devices
 var deck=home.studio.service
 check(not slot.online() and store.personal_modules.get(slot.MATRIX)==1,"One starter module carried by the player")
 check(not deck.reader.board.visible and not slot.online(),"Empty socket")
 var job:Dictionary=w.jobs["15"]
 var lot:String=w.Board.freight_id(job)
 check(not w.reserve_freight("15",0,lot) and not w.load_freight("15",0) and job.phase=="open","No compression, no freight booking")
 pc.open_deck_station("freight-15")
 check(pc.action.disabled and pc.action.text=="Cargo offline","An offline job explains the prerequisite")
 pc.close()
 check(slot.exchange(home,slot.CARGO,"copper")!="" and not slot.online(),"Reject raw materials")
 pc.open(1)
 check(pc.items.size()==1 and pc.items[0].id=="offline-hold","Computer cannot expose offline contents")
 pc.close()
 var feed=pc.captain_freight
 feed.submit({"freight_op":"reserve"},0)
 check(feed.status==slot.HINT and not feed.writing,"No dispatch write without compression")
 feed.status=""
 var radio=home.instruments.radio
 radio.report={"offer":{}};radio.reserve()
 check(radio.notice==slot.HINT and radio.pending=="","No radio booking without cargo")
 radio.clear()
 home.galley.life.meals={"greens":1}
 check(store.locker.move(home,"meal","greens",1)==slot.HINT and home.galley.life.meals.greens==1,"No offline transfers")
 check(store.drift.collect(home,{})==slot.HINT,"No salvage into an offline hold")
 check(store.save(home.rows),"Persist uninstalled kit")
 home._load_profile("captain");home._pause(false);w=a.world;slot=w.devices
 check(not slot.online() and store.personal_modules.get(slot.MATRIX)==1,"No auto-install or second grant")
 await walk_up()
 await look("cargo-offline")
 home._pause(true);home.menu.open_bag()
 var bag=home.menu.pockets
 bag.filter("Gear")
 var n:int=bag.shown.find_custom(func(row):return row.id==slot.MATRIX)
 check(n>=0,"Gear shows the carried board")
 if n>=0:
  bag.choose(n)
  if not out.is_empty():
   for frame in 10:await process_frame
   await RenderingServer.frame_post_draw
   check(root.get_texture().get_image().save_png(out+"/module.png")==OK,"Board card")
 bag.filter("Meals")
 var stow:int=bag.choices.find("stow")
 check(stow>=0 and bag.actions[stow].disabled and bag.note.text.contains("compression module"),"Stow explains the offline hold")
 if stow>=0:bag.use(stow)
 check(store.locker.held.is_empty(),"Controller shortcut cannot bypass offline state")
 home._pause(false)
 await walk_up()
 home.rows.append({})
 check(slot.exchange(home,slot.CARGO,slot.MATRIX)!="" and not slot.online() and store.personal_modules.get(slot.MATRIX)==1,"Failed save returns module")
 home.rows.pop_back()
 await use_slot()
 check(slot.online() and not store.personal_modules.has(slot.MATRIX) and deck.reader.board.visible,"Insert on foot, exactly once")
 check(store.locker.move(home,"meal","greens",1)=="" and store.locker.move(home,"meal","greens",-1)=="","Cargo works on installation")
 await look("cargo-online")
 check(slot.exchange(home,slot.CARGO,slot.MATRIX)!="","Reject second insertion")
 home._load_profile("captain");home._pause(false);w=a.world;slot=w.devices
 check(slot.online() and not store.personal_modules.has(slot.MATRIX),"Restored installed device")
 check(w.reserve_freight("15",0,lot),"Freight unlocked")
 check(slot.exchange(home,slot.CARGO,"")!="" and slot.online(),"Do not strand booked cargo")
 check(w.release_freight("15",lot),"Release booking")
 for sku in ["sunbell","tideflower","starbloom","bauxite","magnetite"]:
  check(store.record_harvest(home.rows,sku,100)=="","Collect "+sku)
 check(store.locker.move(home,"meal","greens",1)=="","Store the meal before shutdown")
 check(deck.packed_count==6,"Shelf tracks samples and the stowed meal")
 check(home.approach_station("cargo") and home._station()=="cargo","Unobstructed lower deck chest")
 press(JOY_BUTTON_X)
 check(pc.visible and pc.page==1 and pc.items.size()==6,"Lower shelf opens the hold")
 var contents:Array=pc.items.duplicate(true)
 pc.close()
 check(home.approach_station("computer") and home._station()=="computer","Upper terminal")
 press(JOY_BUTTON_X)
 pc.choose_tab(1)
 check(pc.visible and pc.page==1 and pc.items==contents,"Both entrances expose identical contents and actions")
 pc.close()
 if not out.is_empty():
  check(w.load_freight("15",job.source) and store.save(home.rows),"Physical shipment")
  await walk_up()
  await look("cargo-loaded")
  var base:Node3D=deck.cargo
  await shot("cargo-deck",true,base.to_global(Vector3(1.45,1.43,4.02)),base.to_global(Vector3(-.64,.83,.61)))
  check(w.unload_freight("15",15) and store.save(home.rows),"Unload")
 await walk_up()
 await use_slot()
 check(not slot.online() and store.personal_modules.get(slot.MATRIX)==1 and not deck.reader.board.visible,"Removal returns one module to the pilot")
 check(deck.packed_count==0 and not deck.fields.visible,"Compression fields off")
 check(store.locker.move(home,"meal","greens",-1)==slot.HINT and store.locker.count("meal","greens")==1,"Sealed locker stays intact")
 home._load_profile("captain");home._pause(false);slot=a.world.devices
 check(not slot.online() and store.personal_modules.get(slot.MATRIX)==1,"The empty socket and returned module survive a reload")
 await walk_up()
 await use_slot()
 check(deck.packed_count==6 and deck.fields.visible and store.locker.move(home,"meal","greens",-1)=="","Reinstall and recover previous contents")
 var flight:Dictionary=a.snapshot()
 flight.erase("device_slots")
 a.load_systems(flight)
 check(slot.online(),"Pre-slot hull remains equipped")
 check(not slot.valid({slot.CARGO:"copper"}) and not slot.valid({}),"Unknown module and missing socket rejected")
 if failures.is_empty():print("PASS: compression module, controller, custody, sale protection, save rollback, restore and legacy hull")
 quit(int(not failures.is_empty()))
