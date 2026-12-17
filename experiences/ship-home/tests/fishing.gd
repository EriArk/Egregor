# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Catch=preload("res://scripts/shore_catch.gd")
var home
var errors:Array[String]=[]
var out:=OS.get_environment("SHIP_FISH_SHOTS")

func check(ok:bool,why:String) -> void:
 if not ok:errors.append(why);push_error(why)
func press(button:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=button;e.pressed=down;root.push_input(e,true)
func trigger(axis:int,value:float) -> void:
 var e:=InputEventJoypadMotion.new();e.axis=axis;e.axis_value=value;root.push_input(e,true)
func mouse(button:int,down:bool):
 var e:=InputEventMouseButton.new()
 e.button_index=button;e.pressed=down;root.push_input(e,true)
func frames(n:int) -> void:
 for i in n:await physics_frame
func shot(label:String) -> void:
 if out.is_empty():return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(out+"/"+label+".png")==OK,"capture "+label)
func _initialize() -> void:run.call_deferred()

func walk_and_land(site:int) -> bool:
 var f=home.flight;var w=home.walker;var game=home.fishing
 w.yaw=0
 var pier:Vector3=f.to_global(f.fishing_spots[site])
 w.position=Vector3(0,f.GROUND_Y+0.05,8*(1 if pier.z>0 else -1))
 var move:="walk_back" if pier.z>0 else "walk_forward"
 await frames(2) # The travel transition waits for neutral input.
 Input.action_press(move);Input.action_press("walk_run")
 for i in 2200:
  if absf(w.position.z-pier.z)<0.65:break
  await physics_frame
 Input.action_release(move);Input.action_release("walk_run");await frames(16)
 check(home._station()=="fish" and w.is_on_floor(),"Walk from landing pad to "+str(site)+" pier. At "+str(w.position)+" target "+str(pier))
 if home._station()!="fish":return false
 press(JOY_BUTTON_X);check(game.phase==game.Phase.READY and game.equipment.definition==game.Rod,"Equip the SDK rod")
 Input.action_press("walk_right",.9);game.tick(.25)
 check(game.aim>.4,"LS aims the rod")
 Input.action_release("walk_right");game.tick(1.)
 if site==3:
  var motion:=InputEventMouseMotion.new()
  motion.relative=Vector2(-105,0);root.push_input(motion,true);game.tick(.2)
  check(game.aim<-.1,"Move mouse to aim the rod")
  mouse(MOUSE_BUTTON_LEFT,true);game.tick(.72);mouse(MOUSE_BUTTON_LEFT,false)
 else:
  trigger(JOY_AXIS_TRIGGER_RIGHT,1);game.tick(0.72 if site!=1 else 0.14);trigger(JOY_AXIS_TRIGGER_RIGHT,0)
 check(game.phase==game.Phase.CAST,"Release trigger to cast")
 for i in 350:
  if game.phase==game.Phase.BITE:break
  game.tick(1.0/60)
 check(game.phase==game.Phase.BITE,"Float dips for a bite")
 if site==3:
  mouse(MOUSE_BUTTON_RIGHT,true);mouse(MOUSE_BUTTON_RIGHT,false)
 else:
  trigger(JOY_AXIS_TRIGGER_LEFT,1);trigger(JOY_AXIS_TRIGGER_LEFT,0)
 check(game.phase==game.Phase.FIGHT,"Hook the fish with trigger or mouse")
 if site==1:await shot("pier")
 elif site==9:await shot("delta-pier")
 for i in 4500:
  if game.phase!=game.Phase.FIGHT:break
  # Point the rod against the pull and let drag run during a strong surge.
  var left:bool=game.fight.direction>0
  var stick:="walk_" if site==1 else "look_"
  Input.action_press(stick+("left" if left else "right"))
  Input.action_release(stick+("right" if left else "left"))
  Input.action_press("fish_reel",0.0 if game.fight.tension>0.75 else 0.86)
  game.tick(1.0/60)
 Input.action_release("walk_left");Input.action_release("walk_right")
 Input.action_release("fish_reel");Input.action_release("look_left");Input.action_release("look_right")
 check(game.phase==game.Phase.LANDED,"Land a catch with analog drag: "+str(site)+" "+game.outcome)
 if game.phase!=game.Phase.LANDED:return false
 return true

func prepare_angler() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://fish-test-"+str(Time.get_ticks_usec())
 home._load_profile("angler");var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":home.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 if out!="":await frames(52)
 home._pause(false)

func run() -> void:
 await prepare_angler()
 var f=home.flight;var w=home.walker;var game=home.fishing
 check(home.studio.fish.is_empty(),"Empty aquarium before first catch")
 for site in [1,3]:
  f.reset(site);home._outside(true);w.yaw=0
  home.training._process(.1);home.training.begin("fishing");home.training._process(.1)
  if not await walk_and_land(site):break
  check(game.specimen.species==("ribbon" if site==3 else "glassfin"),"Species varies by water and cast")
  if site==3:await shot("catch")
  home.training._process(.1)
  check(home.training.step==4 and home.training.lesson=="fishing","Wait for actual keep")
  press(JOY_BUTTON_B);check(home.store.fish.size()==(2 if site==3 else 1),"Keep once")
  check(home.training.lesson=="" and "fishing" in home.training.done,"Catch saved for this lesson")
  press(JOY_BUTTON_A)
  check(not w.stationary and not game.pole.visible,"Stow rod and restore walking")
 home._load_profile("angler")
 check(home.store.fish.size()==2,"Reload livewell")
 if home.store.fish.size()==2:
  w.position=home.studio.aquarium.to_global(Vector3(0,0.04,1.20))
  var toward:Vector3=home.studio.aquarium.global_position-w.position
  w.yaw=atan2(-toward.x,-toward.z);w.pitch=-0.08
  await frames(4);check(home._station()=="tank","Aquarium station reaches front glass")
  press(JOY_BUTTON_X)
  for tick in 50:
   if game.phase==game.Phase.AQUARIUM:break
   await physics_frame # Wait for the hand to make contact with the panel.
  check(game.phase==game.Phase.AQUARIUM,"West opens the tank, east moves a specimen")
  var first:String=home.store.fish[0].id
  press(JOY_BUTTON_B);press(JOY_BUTTON_RIGHT_SHOULDER);press(JOY_BUTTON_B)
  check(home.studio.fish.size()==2 and home.store.fish[0].id==first,"Same two specimens swim in the aquarium")
  var displayed=home.studio.fish[0]
  home.update_fish()
  check(home.studio.fish[0]==displayed,"Inventory refresh preserves the displayed swimmer")
  await frames(12)
  var touch:=InputEventScreenTouch.new();touch.pressed=true
  touch.position=game.view.unproject_position(displayed.global_position)
  root.push_input(touch,true);touch.pressed=false;root.push_input(touch,true)
  await frames(1)
  check(game.aquarium.selected_id==first and game.aquarium.marker.visible,"Tap a swimming fish to select it without moving it")
  await shot("aquarium")
  var focus=game.aquarium
  var original_view:Transform3D=game.view.global_transform
  var original_fov:float=game.view.fov
  press(JOY_BUTTON_BACK)
  await frames(48)
  check(focus.watching and not focus.visible and not focus.marker.visible and game.view.fov<45,"Observe follows a fish without overlays")
  press(JOY_BUTTON_A)
  check(not focus.watching and focus.visible and focus.selected_id==first and game.view.global_transform.is_equal_approx(original_view) and is_equal_approx(game.view.fov,original_fov),"Back restores the tank, selected fish and camera")
  var pointer:=InputEventMouseButton.new()
  pointer.button_index=MOUSE_BUTTON_LEFT;pointer.position=focus.slots[1].get_global_rect().get_center()
  pointer.pressed=true;root.push_input(pointer,true);pointer.pressed=false;root.push_input(pointer,true)
  check(focus.selected_id==home.store.fish[1].id and home.studio.fish.size()==2,"Choosing a portrait never transfers the fish")
  press(JOY_BUTTON_A)
  home._load_profile("other");check(home.studio.fish.is_empty(),"Other profile has its own tank")
  home._load_profile("angler")
  check(home.studio.fish.size()==2 and home.store.fish[0].id==first,"Tank persists across profile change")
  check(home.move_fish(first,"bag")=="" and home.studio.fish.size()==1,"Remove one aquarium specimen")
  var client=home.avatar_client
  client.profile_id="angler";client.fish_supported=true
  var player:="11111111-1111-4111-8111-111111111111"
  check(not home.can_export(),"Older service cannot lock a local catch")
  client.read_fish()
  client._packet({"id":str(client.serial),"result":{"player_id":player,"tank":[],"items":[],"next":null}})
  await frames(2)
  check(home.store.fish[0].place=="sending" and home.move_fish(first,"tank")!="","Pending handoff locks local specimen")
  var request:int=client.serial
  client._packet({"id":str(request),"error":{"code":"backend_unavailable"}})
  check(not home.fish_retry.is_stopped(),"Unconfirmed catch waits before automatic retry")
  home.fish_retry.stop();home.fish_retry.timeout.emit()
  check(client.pending[str(client.serial)].fish==first,"Retry same stable ID")
  client._packet({"id":str(client.serial),"result":{"item_id":first}})
  check(home.store.fish.size()==1,"Only confirmed handoff removes local specimen")
  var imported={"id":first,"species":"glassfin","site":1}
  client._packet({"id":str(client.serial),"result":{"items":[imported.duplicate()],"tank":[],"next":null}})
  check(home.fish_stock().size()==2 and home.fish_stock()[1].place=="inventory","Inventory fish available to display")
  check(home.survey.candidate().id==first,"Synced specimens still qualify for field research")
  game.open_tank()
  var bag_stock={"items":[imported.duplicate()],"tank":[],"next":null}
  client._packet({"id":str(client.serial),"result":bag_stock.duplicate(true)})
  press(JOY_BUTTON_DPAD_RIGHT)
  var screen=game.aquarium
  check(screen.selected_id==first and screen.buttons.use.text.contains("Add to aquarium"),"Selected inventory catch offers one move")
  press(JOY_BUTTON_B)
  var moving:int=client.serial
  press(JOY_BUTTON_B)
  check(client.serial==moving and client.fish_busy,"Double tap cannot queue an opposite move")
  # Server accepted the move but the reply was lost. Re-read the inventory.
  client.pending[str(moving)].deadline=0;client._process(0)
  check(client.pending[str(client.serial)].method=="workshop.fishstock","Timeout reconciles the placement")
  client._packet({"id":str(moving),"result":{}})
  var tank_stock={"items":[],"tank":[imported.duplicate()],"next":null}
  client._packet({"id":str(client.serial),"result":tank_stock.duplicate(true)})
  check(home.studio.fish.size()==2 and screen.selected_id==first and screen.buttons.use.text.contains("Return to inventory"),"Confirmed position changes the same fish's action")
  await shot("profile-aquarium")
  press(JOY_BUTTON_B)
  client._packet({"id":str(client.serial),"result":{}})
  var other=Catch.specimen(1,14)
  var extra={"id":other.id,"species":other.species,"site":other.site}
  client._packet({"id":str(client.serial),"result":{"items":[extra.duplicate()],"tank":[],"next":extra.id}})
  check(client.pending[str(client.serial)].method=="workshop.fishstock","Find the returned fish on the next page")
  client._packet({"id":str(client.serial),"result":bag_stock.duplicate(true)})
  check(screen.selected_id==first and screen.buttons.use.text.contains("Add to aquarium") and home.studio.fish.size()==1,"Return keeps focus on the same specimen")
  client.read_fish()
  client._packet({"id":str(client.serial),"error":{"code":"backend_unavailable"}})
  check(screen.message.text.contains("verify") and screen.buttons.use.disabled and screen.buttons.retry.visible,"Unverified profile fish cannot be moved")
  press(JOY_BUTTON_X)
  client._packet({"id":str(client.serial),"result":bag_stock.duplicate(true)})
  check(screen.selected_id==first and not screen.buttons.use.disabled,"Retry restores the selected fish")
  client.read_fish()
  client._packet({"id":str(client.serial),"error":{"code":"sign_in_required"}})
  check(screen.message.text.contains("Sign in") and client.fish_bag.is_empty() and client.fish_tank.is_empty(),"Signed-out inventory drops cached account fish")
  game.close()
  client.read_fish()
  client._packet({"id":str(client.serial),"result":{"items":[],"tank":[],"next":null}})
  check(home.studio.fish.size()==1,"Listed fish leaves tank on inventory refresh")
  var local:Dictionary=home.store.fish[0]
  check(home.move_fish(local.id,"bag")=="","Local fish remains mobile")
  first=local.id
  home.store.writable=false
  check(home.move_fish(first,"tank")!="" and home.store.fish[0].place=="bag","Failed save rolls back")
  home.store.writable=true
  game.open_tank()
  press(JOY_BUTTON_Y);press(JOY_BUTTON_A)
  check(home.store.fish.size()==1 and game.phase==game.Phase.AQUARIUM,"Cancel a release")
  press(JOY_BUTTON_Y);press(JOY_BUTTON_B)
  check(home.store.fish.is_empty(),"Confirmed release removes just the selected specimen")
  press(JOY_BUTTON_A)
  client.read_fish()
  client._packet({"id":str(client.serial),"result":{"player_id":player,"tank":[],"items":[],"next":null}})
  var fresh=Catch.specimen(1,4)
  check(home.keep_fish(fresh)=="" and client.pending[str(client.serial)].get("fish")==fresh.id,"Keep starts a deposit without opening the aquarium")
  var preserved:int=client.serial
  client._packet({"id":str(preserved),"error":{"code":"daily_landing_limit"}})
  check(home.store.fish.size()==1 and home.store.fish[0].place=="bag" and not home.fish_retry.is_stopped(),"Daily cap keeps the fish available offline")
  home._load_profile("angler");client.profile_id="angler"
  client._packet({"id":str(client.serial),"result":{"player_id":"other","tank":[],"items":[],"next":null}})
  await frames(2)
  check(not client.fish_busy and home.store.fish[0].id==fresh.id,"Other account cannot receive a pending catch")
 var model=Catch.new();model.rng.seed=14
 var fish=Catch.specimen(1,15)
 check(fish.species=="loach","Bottom fish on longer orchard cast")
 model.start(Catch.specimen(1,4),4)
 var result:=""
 for i in 1600:
  result=model.advance(1.0/60,0,0)
  if result!="":break
 check(result=="Fish slipped away","Slack loses small fish")
 var ray={"id":"ffff0000-0000-4000-8000-000000000000","species":"ribbon","site":3,"place":"bag"}
 model.rng.seed=4;model.start(ray,17);result=""
 for i in 1800:
  result=model.advance(1.0/60,1,0)
  if result!="":break
 check(result=="Line snapped","A strong fresh ray can break a continuously loaded line")
 print("SHIP FISHING: ","PASSED" if errors.is_empty() else errors);quit(0 if errors.is_empty() else 1)
