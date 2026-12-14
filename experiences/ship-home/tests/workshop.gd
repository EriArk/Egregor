# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Garment=preload("res://scripts/fitting_garment.gd")
var failures:Array=[]
func check(ok:bool,reason:String) -> void:
 if not ok:failures.append(reason);push_error(reason)
func press(id:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=id;e.pressed=down;root.push_input(e,true)
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 var client=home.avatar_client
 client.unavailable.disconnect(home._identity_lost);client.disconnect_host()
 home.store.directory="user://workshop-test-"+str(Time.get_ticks_usec())
 home._load_profile("captain");client.profile_id="captain"
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():
  home.fitting.live_descriptor=JSON.parse_string(FileAccess.get_file_as_string(descriptor))
  home.fitting.live_descriptor.profile=client.profile_id
  check(home.walker.install_avatar(home.fitting.live_descriptor),"SDK character loads")
 home._pause(false);home.message_time=0
 var colors={"sea-glass":{"name":"Sea glass","finish":"satin","hex":"#479b91"},"rose-gold":{"name":"Rose gold","finish":"metallic","hex":"#c78d75"},"aurora":{"name":"Aurora violet","finish":"iridescent","hex":"#7966c2"}}
 colors["oxide"]={"name":"Oxidised copper","finish":"metallic","hex":"#50867c"}
 colors["saffron"]={"name":"Saffron","finish":"matte","hex":"#dfae43"}
 colors["moonstone"]={"name":"Moonstone","finish":"pearlescent","hex":"#accbda"}
 client.supported=true;client.timed_prints=true
 var fab=home.fabricator
 var recipes:Dictionary={}
 for style in fab.REQUIREMENTS:
  recipes[style]={}
  for i in 4:recipes[style][Garment.SLOTS[i].to_lower()]=fab.REQUIREMENTS[style][i]
 var data={"player_id":"2757c070-6563-4e19-a30c-f75fdbda0705","dye_block":[],"revision":"7","colors":colors,"recipes":recipes,"palette":["sea-glass"],"stock":[{"kind":"blueprint","sku":"traveller","units":1},{"kind":"material","sku":"Cotton","units":6},{"kind":"material","sku":"Aluminium","units":1},{"kind":"pigment","sku":"rose-gold","units":1}]}
 var item={"id":"9bdb9bc5-5ad0-435b-97ee-c178f849adfc","sku":"traveller.top","colors":{"trim":"sea-glass"}}
 data["print_hours"]={"traveller":{"top":6,"bottom":2,"boots":4,"hat":2}}
 data["prints"]={}
 var receive=func(payload):
  client._packet({"id":str(client.serial),"result":payload.duplicate(true)})
 home.walker.position=home.STATION_TARGETS["workbench"];press(JOY_BUTTON_X)
 receive.call(data);receive.call({"items":[item],"next":null})
 home.training._process(.1);home.training.begin("print");home.training._process(.1)
 check(fab.amounts[0].text=="6 / 6" and not fab.print_button.disabled,"Actual stock enables print")
 press(JOY_BUTTON_B)
 check(["interact",fab.print_button.text] in fab.action_hints(),"Selected printable part offers the print command")
 check(fab.print_button.text=="Confirm" and not client.busy,"Quote before spending materials")
 press(JOY_BUTTON_B)
 check(home.training.lesson=="print","Submitting a job is not confirmation")
 check(client.last_action=="print" and client.busy,"Controller prints once")
 for lot in data.stock:
  if lot.kind=="material":lot.units=0
 data.prints={"traveller.top":{"id":item.id,"remaining_seconds":21600,"quantity":1}}
 receive.call({"job_id":item.id});receive.call(data);receive.call({"items":[],"next":null})
 check("print" in home.training.done,"Confirmed print")
 check(fab.part_label.text.contains("06:00:00"),"Server duration appears for running print")
 var print_capture:=OS.get_environment("SHIP_PRINT_CAPTURE")
 if not print_capture.is_empty() and DisplayServer.get_name()!="headless":
  await process_frame;await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(print_capture)==OK,"Write running print capture")
 press(JOY_BUTTON_A);press(JOY_BUTTON_X)
 data.prints["traveller.top"].remaining_seconds=0
 receive.call(data);receive.call({"items":[],"next":null})
 home.training.begin("collect");home.training._process(.1)
 check(fab.print_button.text=="Collect part","Completed print survives reopening")
 press(JOY_BUTTON_B)
 check(client.busy,"Collect starts on the focused part")
 check(client.last_action=="collect","Controller collects the finished part")
 data.prints={}
 receive.call({"item_id":item.id});receive.call(data);receive.call({"items":[item],"next":null})
 check("collect" in home.training.done,"Confirmed collection")
 press(JOY_BUTTON_A);home.walker.position=ShipInterior.BOOTH+Vector3(-0.65,0.08,-0.65)
 var other={"id":"9888f450-a372-48c8-ac42-ac1134f8e57f","sku":item.sku,"colors":{"trim":"aurora"}}
 var recipe={"appearance":{"top":item.sku,"equipment":{"top":{"id":item.id,"colors":item.colors}}}}
 client.saved_looks=[{"id":"current","name":"Everyday","worn":true,"recipe":recipe}]
 press(JOY_BUTTON_X);press(JOY_BUTTON_X)
 receive.call(data);receive.call({"items":[other],"next":other.id})
 check(client.busy and home.dye.garment().is_empty(),"Seek equipped copy beyond first page")
 receive.call({"items":[item],"next":null})
 check(home.dye.garment().id==item.id and home.dye.buttons[0].text.contains("In this outfit"),"Colour studio opens on the worn instance")
 check(home.dye.visible,"Y opens the colour studio")
 for i in 65:await physics_frame
 var piece:MeshInstance3D=home.fitting.garment.get_node("Top")
 var owned:Dictionary=item.colors.duplicate()
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_DOWN)
 press(JOY_BUTTON_DPAD_RIGHT);press(JOY_BUTTON_DPAD_RIGHT)
 var metal:=false
 for i in piece.mesh.get_surface_count():
  var m=piece.get_surface_override_material(i)
  if m is StandardMaterial3D and m.metallic>0.8:metal=true
 check(metal and item.colors==owned,"Metallic preview uses independent surfaces")
 press(JOY_BUTTON_DPAD_DOWN)
 check(home.dye.color_index==6 and home.dye.cursor==2,"Down reaches the second palette row")
 press(JOY_BUTTON_DPAD_UP)
 check(home.dye.color_index==2,"Up returns to the same swatch column")
 press(JOY_BUTTON_B)
 check(["interact","Insert cartridge"] in home.dye.action_hints(),"Swatch offers insertion")
 press(JOY_BUTTON_A)
 check(item.colors==owned and client.last_action=="collect","Back discards preview without spending")
 home.dye.open();receive.call(data);receive.call({"items":[item],"next":null})
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_DOWN)
 press(JOY_BUTTON_DPAD_RIGHT);press(JOY_BUTTON_DPAD_RIGHT);press(JOY_BUTTON_B);press(JOY_BUTTON_B)
 var load_order:Dictionary=client.pending_order(data.player_id)
 check(client.last_action=="load_dye" and load_order.args.color=="rose-gold","Explicit insertion journals the cartridge")
 data.palette.append("rose-gold");data.dye_block=["rose-gold"];data.stock.back().units=0
 client.disconnect_host();client.supported=true;client.timed_prints=true
 home.dye.close();home.dye.open();receive.call(data)
 check(client.pending_order(data.player_id)==load_order and client.pending[str(client.serial)].order==load_order,"Lost insertion reply retries the original operation")
 receive.call({"player_id":data.player_id,"item_id":item.id});receive.call(data);receive.call({"items":[item],"next":null})
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_DOWN)
 press(JOY_BUTTON_DPAD_RIGHT);press(JOY_BUTTON_DPAD_RIGHT);press(JOY_BUTTON_B)
 check(home.studio.dye_inserts["rose-gold"].visible and ["interact","Apply · 1 loaded cartridge"] in home.dye.action_hints(),"Loaded block enables paint")
 var loaded_capture:=OS.get_environment("SHIP_DYE_LOADED_CAPTURE")
 if not loaded_capture.is_empty() and DisplayServer.get_name()!="headless":
  for i in 70:await physics_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(loaded_capture)==OK,"Write loaded cartridge preview")
 client.garments=[other,item];client.workshop_changed.emit()
 press(JOY_BUTTON_B)
 check(client.last_action=="apply_dye","Explicit apply spends a loaded charge")
 var paint_order:Dictionary=client.pending_order(data.player_id)
 check(paint_order.args.item==item.id,"Cartridge targets the selected instance")
 item.colors[paint_order.args.channel]="rose-gold";data.dye_block=[]
 receive.call({"player_id":data.player_id,"item_id":item.id});receive.call(data);receive.call({"items":[item],"next":null})
 check(client.pending_order(data.player_id).is_empty() and not home.studio.dye_inserts["rose-gold"].visible and home.dye.buttons[3].disabled,"Spent cartridge clears socket and duplicate application")
 press(JOY_BUTTON_DPAD_UP);press(JOY_BUTTON_DPAD_RIGHT)
 var pearl:=false
 for i in piece.mesh.get_surface_count():
  if piece.get_surface_override_material(i) is ShaderMaterial:pearl=true
 check(pearl,"Iridescent preview uses angle-dependent shader")
 var capture:=OS.get_environment("SHIP_WORKSHOP_CAPTURE")
 if not capture.is_empty() and DisplayServer.get_name()!="headless":
  await process_frame;await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(capture)==OK,"Write colour studio capture")
 client.garments=[other];client.workshop_changed.emit()
 check(home.dye.garment().is_empty() and home.dye.buttons[3].disabled,"Missing garment blocks substitution")
 home.dye.choose(3)
 check(client.pending_order(data.player_id).is_empty(),"Unavailable copy cannot spend a cartridge")
 home.dye.step(0,1)
 check(home.dye.garment().id==other.id,"Player can explicitly select the remaining copy")
 press(JOY_BUTTON_A);check(not home.dye.visible and home.fitting.active,"B returns to fitting booth")
 var booth=home.fitting
 check(booth.requested==0,"Back restores the outfit card that opened colours")
 # The shell resolves saved recipes asynchronously. Browsing never sends a wear request.
 client.set_process(false);client.active=true
 client.looks_supported=true;client.profile_id=home.profile;client.recipe_supported=true
 client.saved_looks=[{"id":"current","name":"Everyday","worn":true,"recipe":{}},{"id":"outfit.slot.1","name":"Evening flight","worn":false,"recipe":{"schema":1,"appearance":{"top":"tank","bottom":"base-shorts"}}}]
 client.looks_changed.emit()
 press(JOY_BUTTON_DPAD_DOWN)
 check(booth.requested==booth.LOOKS.size() and not client.wearing,"D-pad selects the saved look for preview")
 for i in 65:await physics_frame
 check(booth.closure==1.0,"Curtain covers the pending saved outfit")
 check(home.cards.action.disabled,"A saved look waits for its resolved preview")
 if not descriptor.is_empty():
  receive.call({"avatar":booth.live_descriptor})
  for i in 40:await physics_frame
  check(not home.cards.action.disabled and booth.preview_installed,"Resolved SDK character enables wear")
  var angle:float=home.walker.visual.rotation.y
  Input.action_press("look_right",0.8);booth.update(0.25);Input.action_release("look_right")
  check(absf(home.walker.visual.rotation.y-angle)>0.1,"Right stick rotates the preview")
  var shot:=OS.get_environment("SHIP_LOOKS_CAPTURE")
  if not shot.is_empty() and DisplayServer.get_name()!="headless":
   await process_frame;await RenderingServer.frame_post_draw
   check(root.get_texture().get_image().save_png(shot)==OK,"Write look cards capture")
  press(JOY_BUTTON_Y)
  check(home.parts.visible and client.pending[str(client.serial)].method=="ship.parts","X opens pieces of this saved outfit")
  var shirt_options=[{"id":"tank","name":"Sports tank","recipe":{"schema":1}},{"id":"everyday-tee","name":"Everyday T-shirt","recipe":{"schema":1}},{"id":"aloha-shorts","name":"Aloha","recipe":{"schema":1}}]
  receive.call({"items":shirt_options});await create_timer(0.16).timeout
  check(home.parts.options.size()==2,"Beach sets are separate from shirts");receive.call({"avatar":booth.live_descriptor})
  press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_RIGHT);await create_timer(0.16).timeout
  receive.call({"avatar":booth.live_descriptor})
  for i in 40:await physics_frame
  check(home.parts.displayed==home.parts.wanted and not home.parts.apply.disabled,"Browse a piece before committing")
  press(JOY_BUTTON_DPAD_LEFT)
  await create_timer(0.16).timeout
  var discarded_request:int=client.serial
  press(JOY_BUTTON_A)
  check(not home.parts.visible and not client.wearing,"Back discards a piece preview")
  for i in 65:await physics_frame
  client._packet({"id":str(discarded_request),"result":{"avatar":booth.live_descriptor}})
  check(client.serial>discarded_request,"Late discarded piece resumes the saved outfit preview")
  receive.call({"avatar":booth.live_descriptor})
  for i in 40:await physics_frame
  press(JOY_BUTTON_B)
  check(client.wearing and client.pending[str(client.serial)].method=="ship.wear","Explicit A equips the chosen saved look")
  receive.call({});receive.call({"items":[{"id":"outfit.slot.1","name":"Evening flight","worn":true,"recipe":{}}],"next":-1})
  check(booth.requested==0,"Newly worn look returns to equipped card")
 booth.select(0)
 press(JOY_BUTTON_DPAD_UP)
 for i in 65:await physics_frame
 press(JOY_BUTTON_B)
 check(home.dye.visible and home.dye.garment().sku=="traveller.top","Collection opens its own parts")
 press(JOY_BUTTON_A);check(booth.requested==1,"Colour studio preserves collection selection")
 var saved_recipe=recipe.duplicate(true)
 saved_recipe.appearance.equipment.top.id=other.id
 client.garments=[item,other]
 client.saved_looks=[{"id":"current","name":"Everyday","worn":true,"recipe":recipe},{"id":"outfit.slot.1","name":"Market","worn":false,"recipe":saved_recipe}]
 booth.select(booth.LOOKS.size());home.dye.open()
 check(home.dye.garment().id==other.id,"Saved outfit selects its own copy instead of the worn copy")
 home.dye.close()
 check(booth.selected_id=="outfit.slot.1","Closing returns to the same saved outfit")
 for style in Garment.STYLES:
  for slot in Garment.SLOTS:
   check(not Garment.channels(style,slot).is_empty(),"Selectable surfaces in "+style+" "+slot)
 home.queue_free()
 await process_frame
 await process_frame
 print("WORKSHOP ","PASS" if failures.is_empty() else failures);quit(0 if failures.is_empty() else 1)
