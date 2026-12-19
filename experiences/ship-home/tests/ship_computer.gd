# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var failures:Array[String]=[]
var home
var out:=OS.get_environment("SHIP_COMPUTER_SHOTS")
func check(value:bool,why:String) -> void:
 if not value:failures.append(why);push_error(why)
func press(button:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=button;e.pressed=down;root.push_input(e,true)
func shot(label:String) -> void:
 if out=="":return
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(out+"/"+label+".png")==OK,label)
func _initialize() -> void:run.call_deferred()
func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 var client=home.avatar_client
 client.unavailable.disconnect(home._identity_lost);client.disconnect_host()
 home.store.directory="user://computer-test-"+str(Time.get_ticks_usec());home._load_profile("captain");home._pause(false);home.message_time=0
 preload("cargo_fixture.gd").fit(home)
 var w=home.walker;var pc=home.computer;var fab=home.fabricator;var a=home.flight.avionics
 if out!="":
  var camera:=Camera3D.new();home.add_child(camera);home.Exterior.configure_camera(camera,true)
  camera.fov=68;camera.position=Vector3(-1.74,1.63,4.42);camera.look_at(Vector3(-2.88,1.01,1.46));camera.make_current();w.hide()
  for i in 45:await process_frame
  await shot("stations");camera.free();w.show();w.camera.make_current()
 w.position=home.studio.refinery.to_global(Vector3(0.08,0.1,0.89));press(JOY_BUTTON_X)
 check(fab.processor and fab.tabs[0].text=="Ore" and fab.tabs[1].text=="Plants","Refinery has its own screen")
 await shot("refinery");press(JOY_BUTTON_A)
 w.position=home.studio.terminal.to_global(Vector3(0.0,0.1,1.05))
 check(home._station()=="computer","Computer has its own interaction")
 press(JOY_BUTTON_X)
 check(pc.visible and pc.title.text=="Flight status" and pc.description.text.contains("Hull"),"Read flight instruments offline")
 await shot("ship")
 home.store.record_harvest(home.rows,"bauxite",home.garden.today())
 press(JOY_BUTTON_RIGHT_SHOULDER);check(pc.title.text=="Bauxite" and pc.figures.text.contains("1"),"Offline cargo matches local hold")
 await shot("cargo")
 press(JOY_BUTTON_B);check(fab.visible and fab.refining() and fab.ore_index==0,"Open the selected ore at the refinery")
 press(JOY_BUTTON_A);check(pc.visible and pc.page==1 and pc.title.text=="Bauxite","Back returns to the same cargo item")
 press(JOY_BUTTON_LEFT_SHOULDER);press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_B)
 check(pc.page==2 and pc.action.visible and pc.action.disabled and "cr" in pc.action.text,"Offline fitting quote respects available credits")
 press(JOY_BUTTON_A);press(JOY_BUTTON_RIGHT_SHOULDER);press(JOY_BUTTON_RIGHT_SHOULDER)
 check(pc.page==3 and pc.items.size()==pc.OFFERS.size() and pc.action.disabled,"Offline market only contains blueprints")
 var player:="73987842-2263-4ccc-a980-41f4b6ecfaaa"
 var data={"supplies":{"cruise-kit":{"title":"Cruise economiser","price":250}},"sparks":500,"installed":[],"stock":[],"player_id":player,"revision":"0","prints":{}}
 client.supported=true;client.supplies_supported=true;client.profile_id="captain";client.inventory=data
 for i in pc.OFFERS.size():
  data.supplies[pc.OFFERS[i]]={"title":pc.TITLES[i],"price":30 if i==0 else 100}
 pc.refresh();press(JOY_BUTTON_B)
 var shop=pc.boutique
 check(shop.cart.units()==1 and not client.busy,"Add before charging")
 press(JOY_BUTTON_Y)
 check(shop.cart.phase=="review" and not client.busy,"Review quote before charging")
 press(JOY_BUTTON_A);check(pc.visible and shop.cart.phase=="browse" and shop.cart.units()==1,"Cancel quote without leaving PC")
 press(JOY_BUTTON_Y);press(JOY_BUTTON_DPAD_RIGHT);press(JOY_BUTTON_B);shop._process(.2)
 check(client.last_action=="buy" and client.busy,"Buy selected blueprint")
 var receive=func(value):client._packet({"id":str(client.serial),"result":value})
 receive.call({"player_id":player,"item_id":player});shop._process(.2);data.sparks=470;data.stock=[{"kind":"blueprint","sku":"empty","units":1}]
 receive.call(data);receive.call({"items":[],"next":null})
 check(not pc.action.disabled and pc.action.text=="Open in Fabricator","An owned plan opens without charging again")
 press(JOY_BUTTON_B);check(fab.visible and fab.case_recipe() and not pc.visible,"Market opens exactly the owned plan")
 data.case_hours=1;data.stock.append({"kind":"material","sku":"Plastic","units":1})
 receive.call(data);receive.call({"items":[],"next":null})
 press(JOY_BUTTON_B);check(not client.busy and fab.note.text.contains("1 Plastic"),"Review the case recipe")
 press(JOY_BUTTON_A);check(fab.visible and fab.print_quote.is_empty(),"Cancel the material spend inside the linked station")
 press(JOY_BUTTON_B);press(JOY_BUTTON_B);check(client.last_action=="print_case" and client.busy,"Confirm one production operation")
 receive.call({"job_id":player})
 data.stock.pop_back();data.prints={"material.Empty":{"id":player,"quantity":1,"remaining_seconds":3600}}
 receive.call(data);receive.call({"items":[],"next":null})
 press(JOY_BUTTON_RIGHT_SHOULDER);press(JOY_BUTTON_RIGHT_SHOULDER)
 check(fab.queue.selected=="material.Empty" and not fab.print_button.visible,"Running jobs cannot be collected")
 data.prints["material.Empty"].remaining_seconds=0
 press(JOY_BUTTON_RIGHT_SHOULDER);press(JOY_BUTTON_B)
 check(client.last_action=="collect" and client.busy,"Collect the completed item")
 receive.call({"item_id":player});data.prints={}
 receive.call(data);receive.call({"items":[],"next":null})
 check(fab.queue.keys.is_empty(),"Collected job leaves the queue")
 press(JOY_BUTTON_A);check(pc.visible and pc.page==3 and pc.index==0 and not w.walking,"Back restores the selected blueprint")

 data.stock=[{"kind":"upgrade","sku":"economiser","units":1}]
 client.refresh_workshop();receive.call(data);receive.call({"items":[],"next":null})
 await shot("store")
 press(JOY_BUTTON_LEFT_SHOULDER);press(JOY_BUTTON_LEFT_SHOULDER);press(JOY_BUTTON_B);check(pc.action.text=="Fit module","Purchased kit can be fitted")
 press(JOY_BUTTON_B);check(not client.busy and pc.action.text=="Confirm installation","Review the upgrade kit before using it");press(JOY_BUTTON_B);check(client.last_action=="install","Fit calls authenticated workshop")
 receive.call({"item_id":player});data.installed=["economiser"];data.stock=[];receive.call(data);receive.call({"items":[],"next":null})
 check(a.installed==["economiser"] and pc.figures.text=="Installed","Fitted module updates live ship")
 await shot("upgrades")
 press(JOY_BUTTON_A)
 home._load_profile("other");check(a.installed.is_empty(),"Module isolated by profile")
 home._load_profile("captain");check(a.installed==["economiser"],"Fitted module survives restart offline")
 a.fuel=80;a.cruise=true;home.flight.throttle=1;a.advance(1)
 check(absf(a.fuel-(80-0.09*0.8))<0.001,"Economiser affects flight fuel use")
 a.cruise=false;home.flight.mode=home.flight.Mode.FLYING;a.installed=["capacitor"];a.engine=27;a.boost_drive()
 check(a.engine==0 and a.boost>0,"Capacitor drives boost using 27 energy")
 home.flight.reset(0);client.disconnect_host()
 w.position=home.STATION_TARGETS["workbench"];press(JOY_BUTTON_X)
 check(not fab.processor and fab.station_title.text=="Fabricator","Printer opens independently")
 check(fab.available_plans.size()==7,"Six clothing plans and the cartridge shell")
 for i in fab.available_plans:
  var card:Control=fab.list[i]
  check(card.visible and card.position.y+card.size.y<=590,"Every blueprint fits the sheet")
  if i>0:check(card.position.y>=fab.list[i-1].position.y+fab.list[i-1].size.y,"Separate controller targets")
 press(JOY_BUTTON_DPAD_UP)
 check(fab.case_recipe() and fab.heading.text=="Empty cartridge","Utility blueprint in fabricator")
 data={"revision":"4","player_id":player,"case_hours":1,"stock":[],"prints":{}}
 client.supported=true;client.inventory=data
 client.stock={"blueprint/empty":1,"material/Plastic":1}
 fab.refresh();press(JOY_BUTTON_B);check(not client.busy and fab.print_button.text=="Confirm","Review plastic cost");press(JOY_BUTTON_B)
 check(client.last_action=="print_case","Print a shell through its blueprint")
 receive.call({"job_id":player});data.prints={"material.Empty":{"id":player,"quantity":1,"remaining_seconds":0}}
 receive.call(data);receive.call({"items":[],"next":null})
 press(JOY_BUTTON_RIGHT_SHOULDER);press(JOY_BUTTON_RIGHT_SHOULDER)
 check(fab.queue.visible and fab.queue.keys.is_empty(),"Ready shell is absent from In progress")
 press(JOY_BUTTON_RIGHT_SHOULDER)
 check(fab.queue.selected=="material.Empty" and fab.queue.heading.text=="Empty cartridge","A ready shell is listed by product")
 await shot("ready")
 press(JOY_BUTTON_B);check(client.last_action=="collect","Collect a printed shell directly from Ready")
 receive.call({"item_id":player});data.prints={};receive.call(data);receive.call({"items":[],"next":null})
 press(JOY_BUTTON_RIGHT_SHOULDER)
 press(JOY_BUTTON_RIGHT_SHOULDER)
 check(fab.tabs[1].text=="Cartridges" and not fab.print_button.visible,"Cartridge inventory has no processing controls")
 press(JOY_BUTTON_A);check(w.walking and not root.disable_3d,"Return to deck")
 # A complete style uses existing part deadlines and a single recoverable command.
 data={"revision":"5","player_id":player,"stock":[],"prints":{},"recipes":{"traveller":{}},
  "sets":{"traveller":{"costs":{"Cotton":12,"Aluminium":2,"Plastic":3,"Steel":1},"hours":6}},
  "print_hours":{"traveller":{"top":6,"bottom":2,"boots":4,"hat":2}},
  "queue":{"ready":{},"running":{},"through":{}}}
 data.stock.append({"kind":"blueprint","sku":"traveller","units":1})
 for material in data.sets.traveller.costs:
  data.stock.append({"kind":"material","sku":material,"units":data.sets.traveller.costs[material] if material!="Steel" else 0})
 client.timed_prints=true
 w.position=home.STATION_TARGETS["workbench"];press(JOY_BUTTON_X)
 receive.call(data);receive.call({"items":[],"next":null})
 press(JOY_BUTTON_DPAD_LEFT)
 check(fab.print_button.disabled and fab.note.text.contains("1 Steel"),"Full-set quote shows the specific missing cartridge")
 data.stock.back().units=1;client.stock["material/Steel"]=1;fab.refresh()
 press(JOY_BUTTON_B)
 check(fab.print_button.text=="Confirm" and fab.note.text.contains("12 Cotton"),"Confirm combined set price")
 await shot("full-set")
 press(JOY_BUTTON_B)
 var original:Dictionary=client.pending[str(client.serial)].order.args.duplicate(true)
 check(original.part=="set" and original.hours==6 and original.player_id==player,"Send one whole-set order")
 # Simulate loss of the acknowledgement and restoration of the same player.
 data=data.duplicate(true)
 client.disconnect_host();client.supported=true;client.timed_prints=true
 client.retry_on_open=true;client.refresh_workshop();receive.call(data)
 check(client.pending[str(client.serial)].order.args==original,"Recover exactly the original paid operation")
 receive.call({"player_id":player,"job_id":player});receive.call(data);receive.call({"items":[],"next":null})
 check(client.pending_order(player).is_empty(),"Confirmed receipt is cleared")
 var ready_job={"id":player,"remaining_seconds":0,"quantity":1}
 var running_job={"id":"b","remaining_seconds":60,"quantity":1}
 data.queue={"ready":{"traveller.top":ready_job,"pigment.saffron":ready_job},
  "running":{"traveller.top":running_job},"through":{"fabricator":player,"refinery":"different"}}
 data.prints={"traveller.top":ready_job};client.inventory=data
 press(JOY_BUTTON_RIGHT_SHOULDER);press(JOY_BUTTON_RIGHT_SHOULDER)
 check(fab.queue.keys==["traveller.top"] and not fab.collect_all_button.visible,"Remaining same-type job stays in progress")
 press(JOY_BUTTON_RIGHT_SHOULDER)
 check(fab.queue.keys==["traveller.top"] and fab.collect_all_button.visible,"Ready jobs belong to this station")
 press(JOY_BUTTON_X)
 check(client.last_action=="collect_all" and client.pending[str(client.serial)].order.args.through==player,"Collect all from the gamepad")
 var garments:Array=[]
 for slot in ["top","bottom","boots","hat"]:garments.append({"id":"owned-"+slot,"sku":"traveller."+slot,"colors":{}})
 data.queue.ready={};data.queue.through={};data.revision="6"
 receive.call({"player_id":player,"item_id":player});receive.call(data);receive.call({"items":garments,"next":null})
 press(JOY_BUTTON_A);w.position=ShipInterior.BOOTH+Vector3(-0.65,0.08,-0.65);press(JOY_BUTTON_X)
 receive.call(data);receive.call({"items":garments,"next":null})
 check(home.fitting.active and home.fitting.owned_slots(1).size()==4,"All four collected pieces reach the home wardrobe")
 home.fitting.finish()
 client.profile_id="captain"
 data.dye_block=[];data.colors={"aurora":{"name":"Aurora violet","finish":"iridescent","hex":"#7966c2"}}
 data.queue.ready={"pigment.aurora":ready_job};data.queue.through={"refinery":player};data.extraction_hours=1
 w.position=home.studio.refinery.to_global(Vector3(0.08,0.1,0.89));press(JOY_BUTTON_X)
 receive.call(data);receive.call({"items":garments,"next":null});press(JOY_BUTTON_LEFT_SHOULDER)
 check(fab.queue.selected=="pigment.aurora" and not fab.shortcut_button.visible,"An uncollected pigment is not available for preview")
 press(JOY_BUTTON_X);receive.call({"player_id":player,"item_id":player})
 data.queue.ready={};data.queue.through={};data.stock.append({"kind":"pigment","sku":"aurora","units":1})
 receive.call(data);receive.call({"items":garments,"next":null})
 check(fab.queue.keys.is_empty() and fab.shortcut_button.visible and fab.shortcut_button.text=="Try Aurora violet","Bulk collection retains its selected swatch after the queue empties")
 press(JOY_BUTTON_A);w.position=home.studio.terminal.to_global(Vector3(0.0,0.1,1.05));press(JOY_BUTTON_X)
 home.store.locker.held={"material/Steel":1,"pigment/aurora":1}
 receive.call(data);receive.call({"items":garments,"next":null});pc.select_page(1)
 pc.select(pc.items.find_custom(func(row):return row.id=="Steel"))
 check(pc.action.visible and pc.action.text=="Steel recipes","Cargo links metal cartridges to matching recipes")
 press(JOY_BUTTON_B);receive.call(data);receive.call({"items":garments,"next":null})
 check(fab.material_filter=="Steel" and fab.available_parts==[fab.SET_PART],"Cargo uses the set’s live combined costs")
 press(JOY_BUTTON_A);check(pc.visible and pc.items[pc.index].id=="Steel","Return to the same cargo cartridge")
 pc.select(pc.items.find_custom(func(row):return row.id=="aurora"))
 check(pc.action.visible and pc.action.text=="Try on clothing","Cargo links a pigment to the fitting booth")
 press(JOY_BUTTON_B);receive.call(data);receive.call({"items":garments,"next":null})
 check(home.dye.visible and home.dye.colors[home.dye.color_index]=="aurora" and not pc.visible,"Cargo opens the matching preview")
 var preview_path:=OS.get_environment("SHIP_CARTRIDGE_PREVIEW")
 if not preview_path.is_empty() and DisplayServer.get_name()!="headless":
  for frame in 75:await physics_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(preview_path)==OK,"Capture the selected cartridge preview")
 home.queue_free()
 await process_frame
 await process_frame
 print("SHIP COMPUTER: ","PASSED" if failures.is_empty() else failures);quit(0 if failures.is_empty() else 1)
