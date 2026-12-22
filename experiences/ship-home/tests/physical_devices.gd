# SPDX-License-Identifier: GPL-3.0-or-later
extends "service_deck.gd"
## Walk up to the fixtures in the real cabin. No game state is imported.
const L=preload("res://scripts/game_language.gd")
var pc
var a
var w
var shots:=OS.get_environment("DECK_DEVICE_SHOTS")
func frames(count:=5):
 for i in count:await physics_frame

func take(label:String):
 if shots=="" or DisplayServer.get_name()=="headless":return
 await frames(5)
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 check(image.save_png(shots.path_join(label+".png"))==OK,"Capture "+label)
 print("VIEW ",label)

func key(id:Key):
 for down in [true,false]:
  var e:=InputEventKey.new();e.keycode=id;e.physical_keycode=id;e.pressed=down
  root.push_input(e,true)

func click(p:Vector2,touch:=false):
 p=pc.engineering.get_global_transform()*p
 for down in [true,false]:
  if touch:
   var tap:=InputEventScreenTouch.new()
   tap.pressed=down;tap.index=0;tap.position=p
   root.push_input(tap,true)
  else:
   var e:=InputEventMouseButton.new()
   e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
   root.push_input(e,true)

func approach(id:String):
 pc.close()
 var deck=home.studio.service
 if id in pc.KITS:
  var at:Vector3=deck.targets[id]+deck.sockets.basis.z*.61
  w.position=Vector3(at.x,home.Art.LOWER_Y+.08,at.z)
  w.pitch=-.57 if id in ["radiator","inductor","regulator"] else -.15
  w.yaw=deck.sockets.global_rotation.y
 elif id=="sorter":
  w.position=home.sorter.to_global(Vector3(-1.27,.08,.15))
  w.yaw=home.sorter.global_rotation.y-PI/2;w.pitch=-.19
 else:check(home.approach_station(id),"Walk to "+id)
 w.velocity=Vector3.ZERO
 await frames(9)
 check(home._station()==id,"Reach "+id+" at deck height")
 home._interact()
 await frames(3)
 check(pc.visible and pc.access.device==id and pc.access.valid(home),"Physical owner: "+id)
 pc.choose_tab(2);pc.cycle_tab(1)
 if id=="cargo":
  press(JOY_BUTTON_RIGHT_SHOULDER)
  check(pc.page==1 and pc.sheet.visible and pc.tabs.all(func(tab):return not tab.visible),"No computer tabs in hold")
 elif id=="radio-scanner":
  check(pc.page==pc.SIGNALS and not pc.tabs[0].visible,"Receiver stays at the receiver")
 else:
  check(pc.engineering.visible and not pc.sheet.visible and not root.disable_3d and pc.items.is_empty(),"Local instrument over the scene for "+id)

func run()->void:
 var lang:=OS.get_environment("DECK_LANG")
 if lang in L.LANGS:L.choose(L.LANGS.find(lang))
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://devices-"+str(Time.get_ticks_usec())
 home._load_profile("local-captain");home._pause(false);home.training.dismiss_intro()
 preload("cargo_fixture.gd").fit(home)
 w=home.walker;a=home.flight.avionics;pc=home.computer
 var p=a.plant
 var board=pc.engineering
 var face=board.local
 var slots=a.world.devices
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"SDK pilot ready")
 await frames(9)
 home.flight.reset(0)
 var pip:Array=a.pips.duplicate()
 var state:Array=a.enabled.duplicate()
 p.health[p.PORT]=36.
 await approach(p.PORT)
 await take("port")
 press(JOY_BUTTON_DPAD_RIGHT);press(JOY_BUTTON_DPAD_DOWN)
 board.change(1);board.set_level(4)
 check(a.pips==pip and a.enabled==state,"Directional controls never change the distribution here")
 check(board.can_patch() and face.snapshot(board).stats[0][1]=="52%","Real port fault and available thrust")
 home.crew.captain=not home.crew.captain
 board.service();await frames(2)
 check(not home.eva.active and not pc.visible,"Lost role closes the previous instrument")
 home.crew.captain=not home.crew.captain
 await approach(p.STARBOARD)
 check(not board.can_patch() and face.snapshot(board).stats[0][1]=="100%","Other motor has its own reading")
 await take("starboard")
 a.enabled[0]=false
 check(face.snapshot(board).stats[0][1]=="0%","Breaker state visible at motor")
 await take("tripped")
 a.enabled[0]=true
 key(KEY_ESCAPE)
 check(not pc.visible and w.walking,"Keyboard returns to deck")
 p.health[p.PORT]=100.;p.health[p.SHIELD]=62.;a.shield=22.
 await approach(p.SHIELD)
 check(face.snapshot(board).stats[0][1].ends_with("/ 71"),"Separate shield charge and health")
 var before:float=a.shield
 await frames(8)
 check(a.shield>before,"Power remains live at berth when the pilot steps away")
 await take("shield")
 a.enabled[1]=false;await frames(2)
 before=a.shield
 await frames(5)
 check(face.snapshot(board).alert and a.shield==before,"Breaker stops actual shield recharge")
 a.enabled[1]=true;p.health[p.SHIELD]=100.
 await approach(p.SHIFT)
 await take("shift")
 var module:String=slots.fitted[p.SHIFT]
 slots.fitted[p.SHIFT]="";await frames(2)
 check(not pc.visible,"Changing hardware closes the previous unit")
 slots.fitted[p.SHIFT]=module
 a.fuel=56.;a.world.captain_credits=19
 await approach("fuel-loop")
 await take("fuel")
 if not face.frame.buttons.is_empty():click(face.frame.buttons[0].get_center())
 else:board.service()
 check(not face.offer.is_empty() and a.fuel==56.,"Mouse previews and does not pay")
 await take("quote")
 a.fuel=84.
 board.service()
 check(a.fuel==84. and a.world.captain_credits==19,"A changed quote cannot be submitted")
 board.cancel()
 if not pc.visible:await approach("fuel-loop")
 board.service()
 if not face.frame.buttons.is_empty():click(face.frame.buttons[0].get_center(),true)
 else:board.service()
 check(a.fuel==100. and a.world.captain_credits==15,"One confirmed fill uses current cost")
 press(JOY_BUTTON_B)
 check(a.world.captain_credits==15,"No repeat debit")
 pc.close()
 a.installed.assign(pc.KITS);home._sync_service_deck()
 for id in pc.KITS:
  await approach(id)
  check(not face.snapshot(board).empty and face.actions(board).is_empty(),"Passive fitting "+id)
  if id=="radiator":await take("radiator")
  if id=="scanner":await take("optics")
  if id=="regulator":
   a.installed.erase(id);await frames(2);check(not pc.visible,"Changed fitting closes display")
 pc.close()
 home.store.drift.stock={"copper":6,"ice":4,"spares":1}
 p.fighter=54.;p.cell=68.
 await approach("fighter-bay")
 check(face.actions(board).size()==2,"Separate launch and spare actions")
 await take("kite")
 home.store.writable=false;face.activate(board,1)
 check(p.fighter==54. and home.store.drift.stock.spares==1,"No work without a writable save")
 home.store.writable=true
 home.rows.append({});face.activate(board,1);home.rows.pop_back()
 check(p.fighter==54. and home.store.drift.stock.spares==1,"Repair rollback returns the spare")
 face.activate(board,1)
 check(p.fighter==79. and home.store.drift.stock.spares==0,"One repair uses one spare")
 face.activate(board,0)
 check(not home.fighter.active,"Finishing a repair cannot double-tap into launch")
 await approach("buggy-bay")
 check(face.actions(board).is_empty(),"No deployment in a station")
 await take("buggy")
 pc.close()
 check(slots.exchange(home,"computer","")=="","Take out bridge computer board")
 await preflight(slots)
 await approach("cargo")
 check(not pc.items.is_empty(),"Local hold still usable")
 pc.select(pc.items.find_custom(func(row):return row.get("salvage")=="copper"))
 check(not pc.parts_button.visible and not pc.action.visible,"No yard order from the cargo shelf")
 press(JOY_BUTTON_BACK)
 check(home.store.drift.stock.copper==6 and pc.confirmation.is_empty(),"No hidden yard hotkey")
 await take("hold")
 a.fuel=50.
 pc.select(pc.items.find_custom(func(row):return row.get("salvage")=="ice"))
 pc.activate()
 check(pc.splitter.visible and pc.splitter.from_hold,"At cargo, inspect yield before using ice")
 key(KEY_ESCAPE)
 check(pc.visible and not pc.splitter.visible and pc.items[pc.index].get("salvage")=="ice","Back to selected ice")
 check(a.fuel==50. and home.store.drift.stock.ice==4,"Preview is free")
 await approach(p.PORT)
 check(board.visible,"Independent local drive controls")
 pc.close()
 check(slots.exchange(home,"computer",slots.FACTORY.computer)=="","Restore computer")
 check(home.approach_station("computer"),"Go to upper computer")
 home._interact();pc.choose_tab(1)
 check(pc.page==1 and pc.tabs[0].visible,"Upper computer still has tabs")
 pc.choose_tab(0);await take("systems")
 var cpu:String=slots.fitted.computer
 slots.fitted.computer="";await frames(2)
 check(not pc.visible,"Main computer also rejects a disconnected controller")
 slots.fitted.computer=cpu
 pc.close()
 home.store.model="bison";home.apply_hull()
 home.store.drift.stock={"copper":6,"titanium":2,"quartz":4,"relay":1}
 await approach("sorter")
 check(face.snapshot(board).stats[0][1]=="×2","Automatic yield")
 await take("sorter")
 home.store.model="saucer";await frames(2)
 check(not pc.visible,"Cannot use a previous hull")
 print("PHYSICAL DEVICES: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))


func preflight(slots):
 pc.close()
 a.plot()
 var route:int=a.route
 check(route>=0,"Plot an actual course before removing boards")
 for id in slots.POWER:
  check(slots.exchange(home,id,"")=="","Preflight withdraw "+id)
 home._open_quick();home._visit("pilot")
 await preload("helm_wait.gd").settle(w)
 check(w.seated,"Reach the helm without installed boards")
 home._dock_action("launch")
 check(home.dock.visible and home.dock.keys.size()==7 and home.dock.inspection!=null,"All absent controllers listed")
 if not home.dock.visible:return
 await take("missing")
 key(KEY_ESCAPE)
 check(w.seated and not home.dock.visible and home.flight.mode==home.flight.Mode.BERTH,"Cancel stays at berth")
 home._pilot_interact()
 check(slots.exchange(home,"port-drive",slots.FACTORY["port-drive"])=="","Correct hardware after opening")
 home.dock.choose("socket/port-drive")
 check(w.seated and not home.dock.visible,"Stale row cannot send the player elsewhere")
 home._pilot_interact()
 press(JOY_BUTTON_DPAD_DOWN)
 var chosen:String=home.dock.keys[home.dock.cursor].trim_prefix("socket/")
 press(JOY_BUTTON_B)
 await frames(5)
 check(not w.seated and home._station()==chosen and not pc.visible and not slots.online(chosen),"Shortcut reaches the actual socket without fitting")
 home._touch_station()
 check(slots.online(chosen) and a.route==route,"Fit in person and keep route")
 for id in slots.missing_power():
  check(slots.exchange(home,id,slots.FACTORY[id])=="","Restore "+id)
 check(home.flight.launch_blocker()=="","Ready after servicing")
