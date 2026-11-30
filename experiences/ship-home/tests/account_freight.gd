# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Two normal Ship Home clients, independent user directories and shell sessions.
var home
var pc
var feed

func _initialize() -> void:
 run.call_deferred()

func wait_until(check:Callable,seconds:int) -> bool:
 var deadline:=Time.get_ticks_msec()+seconds*1000
 while Time.get_ticks_msec()<deadline:
  if check.call():return true
  await process_frame
 return false

func capture(name_value:String) -> void:
 var directory:=OS.get_environment("FREIGHT_SHOTS")
 if directory.is_empty():return
 for frame in 3:await RenderingServer.frame_post_draw
 var error:=root.get_texture().get_image().save_webp(directory.path_join(name_value+".webp"),true,0.9)
 if error!=OK:reject("Could not save freight screenshot")

func confirm() -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=JOY_BUTTON_B;event.pressed=down;root.push_input(event,true)

func reject(message:String) -> void:
 push_error(message+" · "+feed.status+" · "+home.flight.avionics.reply)
 quit(1)

func manifest(stage:int) -> bool:
 return feed.ready_manifest and not feed.writing and feed.ticket=="" and int(feed.active.get("stage",0))==stage

func run() -> void:
 home=load("res://main.tscn").instantiate()
 root.add_child(home);pc=home.computer;feed=pc.captain_freight
 if not await wait_until(func():return feed.account_enabled() and feed.ready_manifest,30):
  reject("Account freight never connected");return
 home._pause(false);pc.open_warehouse(true)
 if pc.page!=pc.SHARED_FREIGHT:reject("Warehouse opened the wrong board");return
 if OS.get_environment("FREIGHT_LEG")=="load":
  if not await wait_until(func():return manifest(0),10):reject("No manifest");return
  var i:int=feed.offers.find_custom(func(lot):return lot.source=="port-0")
  if i<0:reject("No outgoing order");return
  var id:String=feed.offers[i].id
  pc.select(pc.items.find_custom(func(row):return row.id==id))
  await capture("01-account-order");confirm()
  if not await wait_until(func():return manifest(1),10):reject("Reserve failed");return
  pc.open_deck_station("freight-pallet");confirm()
  if not await wait_until(func():return manifest(2),10) or not home.studio.mission_deck.cases.visible:
   reject("Load failed");return
  await capture("02-account-pallet")
  print("PASS: desktop secured ",id," for ",feed.active.dest)
 else:
  if not await wait_until(func():return manifest(2),12) or not home.studio.mission_deck.cases.visible:
   reject("Pallet missing on arrival");return
  var fee:int=int(feed.active.fee);var before:int=feed.balance
  var dest:int=pc.shared_dispatch.site_for(feed.active.dest)
  var flight=home.flight
  pc.hide();flight.interact()
  if not await wait_until(func():return flight.mode==flight.Mode.FLYING,8) or not flight.autopilot.engage(flight,dest):
   reject("Departure failed");return
  if not await wait_until(func():return flight.autopilot.destination<0,420):reject("Passage timed out");return
  flight.assisted=true;flight.interact()
  if flight.mode==flight.Mode.FLYING:flight.interact()
  if not await wait_until(func():return pc.freight_port()==dest and feed.berth.port==dest and feed.berth.departed==null,40):
   reject("Landing was not confirmed");return
  pc.open_warehouse(true)
  if not await wait_until(func():return manifest(2),12):reject("Destination manifest missing");return
  confirm()
  if not await wait_until(func():return manifest(0),12) or feed.balance!=before+fee or home.studio.mission_deck.cases.visible:
   reject("Delivery failed");return
  print("PASS: second device flew to port-",dest,", docked and received ",fee," carrier credits.")
 home.queue_free();await process_frame;quit()
