# SPDX-License-Identifier: GPL-3.0-or-later
extends "service_deck.gd"

func frames(n:int):
 for i in n:await physics_frame

func hold(id:String):
 check(home.approach_station(id),"Walk to "+id)
 await frames(10)
 check(home._station()==id,"Reach "+id)
 var down:=InputEventJoypadButton.new()
 down.button_index=JOY_BUTTON_X;down.pressed=true
 Input.parse_input_event(down)
 await frames(73)
 var up:=down.duplicate() as InputEventJoypadButton
 up.pressed=false
 Input.parse_input_event(up)
 await frames(6)

func run():
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 var store=home.store
 store.directory="user://sockets-"+str(Time.get_ticks_usec())
 home._load_profile("captain");home._pause(false);home.training.dismiss_intro()
 var a=home.flight.avionics
 var slots=a.world.devices
 var studio=home.studio
 var rack=studio.service.reader
 await frames(10)
 # A repair, a breaker and a controller are independent.
 var drive:="port-drive"
 var plant=studio.machines
 a.plant.health[drive]=43.;a.module_switch(0)
 check(slots.exchange(home,drive,"")=="","Withdraw a damaged drive's board")
 check(slots.exchange(home,"shift-core","")=="","Withdraw second board")
 check(slots.launch_blocker().contains("Port drive") and slots.launch_blocker().contains("Shift"),"Full preflight list")
 plant.animate(.22,a,home.exterior)
 check(plant.readouts[drive].text=="NO MOD","Hardware before breaker")
 check(slots.exchange(home,"shift-core",slots.FACTORY["shift-core"])=="","Reinstall shift")
 check(slots.exchange(home,drive,slots.FACTORY[drive])=="","Reinstall drive")
 plant.animate(.22,a,home.exterior)
 check(plant.readouts[drive].text=="OFF" and slots.instruction(a,drive).contains("Thrusters"),"Identify the breaker")
 a.module_switch(0);plant.animate(.22,a,home.exterior)
 check(plant.readouts[drive].text=="43%" and slots.instruction(a,drive).contains("75%"),"Show patch after reconnection")
 a.plant.health[drive]=100.
 check(slots.exchange(home,"switchboard","")=="" and slots.fault(a,drive)=="NO BUS","Show missing supply")
 check(slots.exchange(home,"switchboard",slots.FACTORY.switchboard)=="" and slots.instruction(a,drive)=="","Healthy drive")
 # Sample the actual walking deck along the front of the shared workshop.
 for x in [-1.22,0.,1.22]:
  var axis:Vector3=studio.printer.global_basis.x.normalized()
  var center:Vector3=studio.printer.global_position.lerp(studio.refinery.global_position,.5)
  var edge:Vector3=center+axis*x+studio.printer.global_basis.z.normalized()*.51
  var ray:=PhysicsRayQueryParameters3D.create(edge+Vector3.UP*.12,edge-Vector3.UP*.08,1)
  var hit:Dictionary=home.get_world_3d().direct_space_state.intersect_ray(ray)
  check(not hit.is_empty() and absf(hit.position.y-center.y)<.002,"Level workshop floor at "+str(x))
 check(slots.valid({"cargo":""}) and not slots.valid({"cargo":"","fake":""}),"Read cargo-only saves but reject unknown slots")
 check(not slots.valid({"cargo":"","workbench":"dye_board"}) and not slots.valid_bag({"fake":1}),"Reject incompatible hardware")
 check(not studio.readers.has("galley") and not studio.readers.has("tank"),"Kitchen and aquarium stay independent")
 check(slots.fitted==slots.equipment({"cargo":""}) and store.personal_modules=={slots.MATRIX:1},"Factory equipment on a fresh ship")
 for id in slots.FACTORY:
  if id in ["cargo","sorter"]:continue
  var view=studio.readers[id]
  check(view.slot.global_basis.get_scale().is_equal_approx(rack.slot.global_basis.get_scale()),"Uniform socket size "+id)
  check(view.board.visible and view.board!=rack.board and slots.online(id),"Fitted "+id)
  if id in slots.POWER:
   home.flight.mode=home.flight.Mode.FLYING
   check(slots.exchange(home,id,"")!="" and slots.online(id),"No mid-flight removal "+id)
   home.flight.mode=home.flight.Mode.BERTH
  var sku:String=slots.FACTORY[id]
  check(slots.exchange(home,id,"")=="" and not view.board.visible and store.personal_modules.get(sku)==1,"Unplug "+id)
  if id in slots.POWER:
   check(home.flight.launch_blocker()!="","Launch interlock "+id)
   check(not home.flight.autopilot.available(home.flight,a.sector,true,Vector3.ZERO) and a.reply==slots.hint(id),"Autopilot interlock "+id)
   home.flight.interact()
   check(home.flight.mode==home.flight.Mode.BERTH,"Stay docked "+id)
   if id in a.plant.PARTS:
    a.plant.bypass=id
    check(a.plant.factor(id)==0,"Cannot bypass missing board "+id)
    a.plant.bypass=""
  if id=="fuel-loop":
   check(home.computer.wallet.blocked("fuel",0)==slots.hint(id) and home.computer.wallet.blocked("service",0)==slots.hint(id),"Refuel requires fuel hardware")
  if id=="shield-core":check(a.shield_capacity()==0 and a.shield==0,"No phantom shield")
  if id=="fighter-bay":check(home.fighter.blocker()==slots.hint(id),"Fighter needs a controller")
  if id=="buggy-bay":check(home.rover.dispatch()==slots.hint(id),"Buggy needs a controller")
  if id=="radio-scanner":
   home.computer.open_receiver()
   check(not home.computer.visible,"Receiver offline")
  if id in ["workbench","refinery"]:
   home.fabricator.open(id=="refinery")
   check(not home.fabricator.visible,"No remote printing "+id)
  if id=="computer":
   home.approach_station(id);home._interact()
   check(not home.computer.visible and not slots.online(id),"No remote computer access or auto-insert")
  check(slots.exchange(home,id,sku)=="" and view.board.visible and not store.personal_modules.has(sku),"Reinstall "+id)
 check(home.flight.launch_blocker()=="","Restore launch")
 home.rows.append({})
 check(slots.exchange(home,"shield-core","")!="" and slots.online("shield-core"),"Rollback failed write")
 home.rows.pop_back()
 check(home.approach_station("workbench"),"Approach workshop")
 await frames(10)
 Input.action_press("interact");home._use_nearby()
 await frames(18)
 home.approach_station("refinery");await frames(2);Input.action_release("interact")
 check(slots.online("workbench") and slots.online("refinery") and not home.fabricator.visible,"Changing station cancels the press")
 # A held removal may not survive changing the pilot, the seat, or the fitted board.
 for cause in ["role","hull","module","pause"]:
  check(home.approach_station("workbench"),"Reach fabricator for interruption")
  await frames(6)
  var button:=InputEventJoypadButton.new()
  button.button_index=JOY_BUTTON_X;button.pressed=true
  Input.parse_input_event(button);Input.flush_buffered_events()
  await frames(18)
  check(home.module_hold=="workbench" and home.reader_progress.visible,"Deliberate progress "+cause)
  var old:String=store.model
  match cause:
   "role":home.crew.captain=not home.crew.captain
   "hull":store.model="bison"
   "module":slots.fitted.workbench=""
   "pause":home._pause(true)
  await frames(2)
  check(home.module_hold=="" and not home.reader_progress.visible,"Cancel "+cause)
  match cause:
   "role":home.crew.captain=not home.crew.captain
   "hull":store.model=old
   "module":slots.fitted.workbench=slots.FACTORY.workbench
   "pause":home._pause(false)
  var release:=button.duplicate() as InputEventJoypadButton
  release.pressed=false;Input.parse_input_event(release);Input.flush_buffered_events()
  await frames(4)
  check(slots.online("workbench") and not home.fabricator.visible,"No extra tap after "+cause)
 await hold("wardrobe")
 check(not slots.online("wardrobe") and not home.fitting.active,"Hold removes dye board without opening wardrobe")
 home.dye.open()
 check(not home.dye.visible,"Offline dye shortcut")
 press(JOY_BUTTON_X);await frames(45)
 check(home.fitting.active,"Can always change clothing")
 if home.fitting.active:home.fitting.finish()
 await frames(8)
 if slots.online("wardrobe"):slots.exchange(home,"wardrobe","")
 home._load_profile("captain");home._pause(false);home.training.dismiss_intro()
 slots=a.world.devices
 check(not slots.online("wardrobe") and store.personal_modules.get("dye_board")==1,"Dye board stays loose after reload")
 home._pause(true);home.menu.open_bag()
 var gear=home.menu.pockets
 gear.filter("Gear")
 var card:int=gear.shown.find_custom(func(row):return row.id=="dye_board")
 check(card>=0 and gear.disconnected("dye")=="wardrobe" and gear.disconnected("wardrobe")=="","Dye card, no outfit block")
 if card>=0 and not out.is_empty():
  gear.choose(card)
  for i in 8:await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(out+"/device-gear.png")==OK,"Gear photo")
 home._pause(false)
 await hold("wardrobe")
 check(slots.online("wardrobe") and not store.personal_modules.has("dye_board"),"Hold fits the dye board")
 await hold("workbench")
 check(not slots.online("workbench") and slots.online("refinery"),"Print and refinery power isolated")
 await frames(34)
 if not out.is_empty():
  var base:Node3D=studio.printer
  await shot("device-print",true,base.to_global(Vector3(-.04,1.60,2.85)),base.to_global(Vector3(-.77,.78,0)))
  await shot("device-foot",true,base.to_global(Vector3(1.05,.265,1.39)),base.to_global(Vector3(.24,.22,.52)))
  base=studio.booth
  await shot("device-booth",true,base.to_global(Vector3(1.42,1.14,2.23)),base.to_global(Vector3(.41,.68,0)))
  var desk:Vector3=studio.DESK_POS
  await shot("device-desk",true,desk+Vector3(.43,1.44,1.94),desk+Vector3(0,.83,0))
 var key:=InputEventKey.new()
 key.physical_keycode=(home.prompts.bindings.slots[0][6] if home.prompts.bindings else home.prompts.USE_KEY);key.pressed=true
 Input.parse_input_event(key);Input.flush_buffered_events()
 await frames(3)
 key=key.duplicate();key.pressed=false
 Input.parse_input_event(key);Input.flush_buffered_events()
 await frames(50)
 check(slots.online("workbench") and not home.fabricator.visible,"Tap seats the matching board")
 if not out.is_empty():
  home.approach_station("shield-core");await frames(14)
  var base:Node3D=studio.machines.panels["shield-core"]
  await shot("device-shield",true,base.to_global(Vector3(.22,1.11,2.53)),base.to_global(Vector3(.35,.73,.47)))
 print("DEVICE SLOTS: ","PASSED" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
