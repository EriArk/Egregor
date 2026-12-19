# SPDX-License-Identifier: GPL-3.0-or-later
extends "service_deck.gd"

func look(name_value:String) -> void:
 var base:Node3D=home.studio.service.cargo
 await shot(name_value,true,base.to_global(Vector3(.55,1.26,2.96)),base.to_global(Vector3(0,.96,.25)))

func walk_up(x:=.64,z:=.94,reader_latched:=false) -> void:
 var rack:Node3D=home.studio.service.cargo
 var at:Vector3=rack.to_global(Vector3(x,0,z))
 home.walker.position=Vector3(at.x,home.Art.LOWER_Y+.09,at.z)
 for frame in 10:await physics_frame
 check(home._station()==("cargo-slot" if x>.30 or reader_latched else "cargo") and home.walker.is_on_floor(),"Shelf boundary at "+str(Vector2(x,z)))

func use_slot() -> void:
 press(JOY_BUTTON_X)
 for frame in 45:await physics_frame

func frames(count:int) -> void:
 for i in count:await physics_frame

func interact(down:bool,keyboard:=false) -> void:
 var e:InputEvent
 if keyboard:
  e=InputEventKey.new()
  e.physical_keycode=home.prompts.bindings.slots[0][6] if home.prompts.bindings else home.prompts.USE_KEY
 else:
  e=InputEventJoypadButton.new()
  e.button_index=JOY_BUTTON_X
 e.pressed=down
 Input.parse_input_event(e)
 Input.flush_buffered_events()

func pointer(down:bool,touch:bool) -> void:
 var e:InputEvent
 if touch:e=InputEventScreenTouch.new()
 else:
  e=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT
 e.position=home.prompts.bubble.get_global_rect().get_center()
 e.pressed=down
 root.push_input(e,true)

func test_pointer() -> void:
 # Keep the actual interaction bubble on screen independent of camera collision.
 var previous:Camera3D=home.walker.camera
 var view:=Camera3D.new()
 home.add_child(view);home.walker.camera=view;view.make_current()
 var rack=home.studio.service.cargo
 view.global_position=rack.to_global(Vector3(1.45,1.43,4.02))
 view.look_at(rack.to_global(Vector3(-.45,.9,.45)))
 var slots=home.flight.avionics.world.devices
 for touch in [false,true]:
  await walk_up()
  Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  check(home.prompts.station=="cargo-slot" and home.prompts.bubble.is_visible_in_tree(),"Visible reader cue")
  pointer(true,touch);await frames(8);pointer(false,touch);await frames(36)
  check(home.computer.visible and home.computer.page==1 and slots.online(),"Pointer tap opens cargo")
  if home.computer.visible:home.computer.close()
  Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  await frames(8)
  pointer(true,touch);await frames(35)
  check(home.pointer_hold and home.module_hold=="cargo-slot" and home.reader_progress.size.x>0,"Pointer hold progress")
  if not out.is_empty() and not touch:
   await RenderingServer.frame_post_draw
   check(root.get_texture().get_image().save_png(out+"/reader-progress.png")==OK,"Reader progress image")
  await frames(45);pointer(false,touch);await frames(30)
  check(not slots.online() and not home.computer.visible,"Pointer removal consumes release")
  if not slots.online():
   pointer(true,touch);await frames(5);pointer(false,touch);await frames(45)
   check(slots.online() and not home.computer.visible,"Tap to reinstall")
 home.walker.camera=previous;previous.make_current();view.free()

func test_reader(contents:Array) -> void:
 var slots=home.flight.avionics.world.devices
 var pc=home.computer
 for depth in [.94,1.08]:
  for x in [.30,.31,.64]:
   await walk_up(x,depth)
   await use_slot()
   check(slots.online() and pc.visible and pc.page==1 and pc.items==contents,"Tap opens the same contents at "+str(Vector2(x,depth)))
   if pc.visible:pc.close()
 await walk_up(.31)
 interact(true,true);await frames(12)
 await walk_up(.30,.94,true)
 check(home.module_hold=="cargo-slot" and home.reader_progress.visible,"Tiny seam crossing keeps the same reader")
 interact(false,true);await frames(40)
 check(slots.online() and pc.visible and pc.page==1,"Early release opens cargo, no removal")
 if pc.visible:pc.close()
 for interrupt in ["walk","pause","quick","hull","role","focus","owner","dispatch","write","save"]:
  await walk_up()
  interact(true);await frames(18)
  check(home.module_hold=="cargo-slot" and home.reader_progress.visible,"Start holding before "+interrupt)
  var model=home.store.model
  var captain=home.crew.captain
  match interrupt:
   "walk":await walk_up(0)
   "pause":home._pause(true);home._pause(false)
   "quick":home._open_quick();home._close_quick()
   "hull":home.store.model=home.store.Fleet.INDUSTRIAL
   "role":home.crew.captain=not captain
   "focus":home._notification(NOTIFICATION_APPLICATION_FOCUS_OUT);home._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
   "owner":home.store.owner="other"
   "dispatch":home.instruments.radio.pending="freight"
   "write":pc.captain_freight.writing=true
   "save":home.store.writable=false
  await frames(50)
  interact(false)
  home.store.model=model;home.crew.captain=captain;home.store.owner=home.profile
  home.instruments.radio.pending="";pc.captain_freight.writing=false;home.store.writable=true
  await frames(20)
  check(slots.online() and not pc.visible and home.module_hold=="" and not home.reader_progress.visible,"Cancel without toggling on "+interrupt)
 home._open_quick();home._visit("cargo")
 check(pc.visible and pc.page==1 and slots.online(),"Quick visit never removes a board")
 if pc.visible:pc.close()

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
 store.personal_modules.erase(slot.MATRIX)
 await use_slot()
 check(not slot.online() and home.message.contains("Compression module") and home.message.contains("Gear"),"Explain how to find a missing board")
 store.personal_modules[slot.MATRIX]=1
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
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():
  check(home.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"Install SDK rig")
 await test_reader(contents)
 await test_pointer()
 var expedition:Dictionary=w.expedition
 w.expedition={"carrier":"private","phase":"out","slot":0,"role":"pilot","samples":0,"need":3,"archive":[0,0,0]}
 check(slot.exchange(home,slot.CARGO,"")=="Unload the field case first" and slot.online(),"Protect the expedition case")
 w.expedition=expedition
 await walk_up()
 interact(true);await frames(50)
 check(w.reserve_freight("15",0,lot),"A reservation arrives during the hold")
 await frames(20);interact(false);await frames(10)
 check(slot.online() and not pc.visible,"Recheck freight before removal")
 check(w.release_freight("15",lot),"Clean up reservation")
 check(w.load_freight("15",job.source),"Sealed freight loaded")
 if not out.is_empty():
  check(store.save(home.rows),"Physical shipment")
  await walk_up()
  await look("cargo-loaded")
  var base:Node3D=deck.cargo
  await shot("cargo-deck",true,base.to_global(Vector3(1.45,1.43,4.02)),base.to_global(Vector3(-.64,.83,.61)))
 await walk_up()
 interact(true);await frames(70);interact(false);await frames(10)
 check(slot.online() and not pc.visible,"Keep the module in place with a sealed load")
 check(w.unload_freight("15",15) and store.save(home.rows),"Unload")
 await walk_up()
 interact(true);await frames(25)
 check(home.message.contains("stay aboard") and home.reader_progress.size.x>0 and slot.online(),"Explain storage before releasing the board")
 await frames(70)
 interact(false);await frames(30)
 check(not pc.visible and home.module_hold=="" and not home.reader_progress.visible,"One action and no release tap")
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
 if failures.is_empty():print("PASS: cargo taps, holds, interruptions, keyboard, gamepad, pointer, touch, custody, save rollback and legacy hull")
 quit(int(not failures.is_empty()))
