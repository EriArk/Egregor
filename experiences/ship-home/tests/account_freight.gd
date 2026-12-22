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
 if directory.is_empty() or DisplayServer.get_name()=="headless":return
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
 home._pause(false)
 preload("cargo_fixture.gd").fit(home)
 if OS.get_environment("FREIGHT_LEG") in ["mark","resume-mark"]:
  await waypoint_leg(OS.get_environment("FREIGHT_LEG")=="mark")
  return
 if OS.get_environment("FREIGHT_LEG") in ["radio","escort","refuel","tanker","transship","evacuate"]:
  await radio_order()
  return
 if OS.get_environment("FREIGHT_LEG")=="observe":
  home.walker.position=Vector3(0,0.08,-2.4);home.walker.yaw=0;home.walker.pitch=-0.10
  for down in [true,false]:
   var event:=InputEventKey.new()
   event.physical_keycode=KEY_F;event.pressed=down;root.push_input(event,true)
  await preload("helm_wait.gd").settle(home.walker)
  if not home.walker.seated:reject("Observer could not board helm");return
  home.instruments.open("Scope")
  if not await wait_until(func():return not home.instruments.nearest_pilot.is_empty(),100):
   reject("No captain visible on cockpit scope");return
  print("PASS: second captain's moored scope reports ",home.instruments.nearest_pilot)
  var traffic=home.flight.traffic
  var helm=home.instruments
  helm.open("Contacts")
  var index:int=helm.rows().find_custom(func(row):return str(row[2]).begins_with("pilot/"))
  if index<0:reject("Captain missing from Contacts");return
  helm.cursor=index;helm.activate()
  if helm.page!="Transponder" or not traffic.models.has(helm.traffic_id):
   reject("Captain has no corresponding external hull");return
  var hull:Node3D=traffic.models[helm.traffic_id]
  if hull.get_child_count()==0 or not hull.is_visible_in_tree():
   reject("Captain hull missing");return
  if DisplayServer.get_name()!="headless":
   await create_timer(0.8).timeout
   await capture("05-pilot-transponder")
  helm.activate()
  if helm.page!="Scope":reject("Transponder did not select scope");return
  if DisplayServer.get_name()!="headless":await create_timer(0.8).timeout
  await capture("03-scope-contact")
  home.instruments.open("")
  if DisplayServer.get_name()!="headless":
   await create_timer(0.35).timeout
   await capture("04-observer-helm")
  home.queue_free();await process_frame;quit();return
 pc.open_warehouse(true)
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
  if not await wait_until(func():return manifest(2),10) or not home.studio.service.consignment.visible:
   reject("Load failed");return
  await capture("02-account-pallet")
  var flight=home.flight
  var dest:int=pc.shared_dispatch.site_for(feed.active.dest)
  pc.hide();flight.interact()
  if not await wait_until(func():return flight.mode==flight.Mode.FLYING,8) or not flight.autopilot.engage(flight,dest):
   reject("Departure failed");return
  if not await wait_until(func():return flight.avionics.cruise and flight.location.distance_to(flight.landing_point(0))>300 and feed.transit.control=="mine" and feed.berth.target==dest,120):
   reject("Cruise sample missing");return
  var previous:int=feed.transit.sequence
  if not await wait_until(func():return feed.transit.sequence>=previous+2,15):reject("Cruise unpublished");return
  print("PASS: desktop suspended ",id," at ",roundi(flight.location.distance_to(flight.landing_point(0)))," m from origin")

 else:
  if not await wait_until(func():return manifest(2),12) or not home.studio.service.consignment.visible:
   reject("Pallet missing on arrival");return
  var fee:int=int(feed.active.fee);var before:int=feed.balance
  var dest:int=pc.shared_dispatch.site_for(feed.active.dest)
  var flight=home.flight
  pc.hide()
  if not await wait_until(func():return feed.transit.control=="mine" and flight.mode==flight.Mode.FLYING,20):
   reject("Second device could not take helm");return
  if flight.autopilot.destination!=dest or flight.location.distance_to(flight.landing_point(0))<300:
   reject("Flight resumed at the wrong position or lost its course");return
  print("PASS: second device resumed cruise ",roundi(flight.location.distance_to(flight.landing_point(0)))," m from origin")
  if not await wait_until(func():return flight.autopilot.destination<0,420):reject("Passage timed out");return
  flight.assisted=true;flight.interact()
  if flight.mode==flight.Mode.FLYING:flight.interact()
  if not await wait_until(func():return pc.freight_port()==dest and feed.berth.port==dest and feed.berth.departed==null,40):
   reject("Landing was not confirmed");return
  pc.open_warehouse(true)
  if not await wait_until(func():return manifest(2),12):reject("Destination manifest missing");return
  confirm()
  if not await wait_until(func():return manifest(0),12) or feed.balance!=before+fee or home.studio.service.consignment.visible:
   reject("Delivery failed");return
  print("PASS: second device flew to port-",dest,", docked and received ",fee," carrier credits.")
 home.queue_free();await process_frame;quit()

func waypoint_leg(start:bool) -> void:
 var f=home.flight
 var ap=f.autopilot
 var goal:=Vector3(8400,160,-2400)
 if not feed.transit.waypoints:reject("Server did not announce waypoint support");return
 if start:
  f.interact()
  if not await wait_until(func():return f.mode==f.Mode.FLYING and feed.transit.control=="mine",20):
   reject("Departure did not acquire helm");return
  if not ap.set_mark(f,0,goal,false,true):reject("Cannot plot point");return
  if not await wait_until(func():return f.avionics.cruise,80):reject("Never reached cruise");return
 else:
  if not await wait_until(func():return feed.transit.control=="mine" and f.mode==f.Mode.FLYING,20):
   reject("New session did not acquire helm");return
  if not ap.guiding or ap.mark!=goal or ap.phase!="Cruising":
   reject("Private point did not survive handoff");return
  f.interact()
  if ap.active() or ap.mark!=goal:reject("Manual handoff lost point");return
 var seq:int=feed.transit.sequence
 if not await wait_until(func():return feed.transit.sequence>=seq+2,16):
  reject("Waypoint frame never reached dispatch · %s, Δh %.2f m, sequence %d"%[ap.phase,f.location.y-ap.cruise_height,feed.transit.sequence]);return
 print("PASS: waypoint published" if start else "PASS: waypoint resumed and manual helm published")
 home.queue_free();await process_frame;quit()

func radio_order() -> void:
 var f=home.flight
 var helm=home.instruments
 var id:="npc/"+OS.get_environment("TRAFFIC_SHIP")
 var board:=OS.get_environment("STATION_BOARD")=="1"
 if board:
  pc.open_warehouse(true)
  var index_of:=func():return pc.items.find_custom(func(row):return row.get("station_pickup",{}).get("ship")==OS.get_environment("TRAFFIC_SHIP"))
  if not await wait_until(func():return index_of.call()>=0,15):reject("Station pickup missing");return
  pc.select(index_of.call())
  var lot:String=pc.items[pc.index].id
  await capture("station-vessel-order")
  confirm()
  if not await wait_until(func():return feed.service.get("status")=="active" and feed.service.get("lot")==lot,15):
   reject("Station booking failed: "+helm.radio.notice);return
  pc.hide()
 home.walker.position=Vector3(0,0.08,-2.4);home.walker.yaw=0;home.walker.pitch=-0.10
 for down in [true,false]:
  var event:=InputEventKey.new()
  event.physical_keycode=KEY_F;event.pressed=down;root.push_input(event,true)
 await preload("helm_wait.gd").settle(home.walker)
 if not home.walker.seated:reject("Could not board helm");return
 f.interact()
 if not await wait_until(func():return feed.transit.sequence>0 and f.traffic.tracks.has(id),45):
  reject("Airborne contact unavailable");return
 # Put the test pilot alongside the selected native hull in the paused universe.
 f.location=f.traffic.tracks[id].from+Vector3(0,5,15)
 f.traffic.update_models();f.sync_view()
 if not board:
  helm.open("Contacts")
  helm.cursor=helm.rows().find_custom(func(row):return str(row[2])==id)
  if helm.cursor<0:reject("Missing radio contact");return
  helm.activate()
  helm.cursor=helm.rows().find_custom(func(row):return str(row[2])=="traffic_hail")
  if helm.cursor<0:reject("Hail missing");return
  f.avionics.enabled[3]=false;helm.activate()
  if helm.page!="Transponder":reject("Unpowered comms transmitted");return
  f.avionics.enabled[3]=true;helm.activate()
 var leg:=OS.get_environment("FREIGHT_LEG")
 if leg in ["escort","refuel","tanker","transship","evacuate"]:
  if not board:
   if not await wait_until(func():return helm.radio.report.get("service") is Dictionary,18):
    reject("No flight service: "+helm.radio.notice);return
   helm.cursor=helm.rows().find_custom(func(row):return str(row[2])=="service_offer")
   if helm.cursor<0:reject("Service offer hidden");return
   confirm()
   if helm.page!="Flight service":reject("Service panel did not open");return
   await create_timer(2.0).timeout
   await capture("service-"+leg+"-offer")
   confirm()
   if not await wait_until(func():return feed.service.get("status")=="active",15):
    reject("Service not accepted: "+helm.radio.notice);return
   await create_timer(0.5).timeout
   await capture("service-"+leg+"-active")
  if leg in helm.radio.ENCOUNTERS:
   if leg=="tanker":
    var source:int=f.traffic.port_id(str(feed.service.origin))
    f.location=f.Regions.CONTACTS[source].p+f.Regions.ORIGINS[f.avionics.sector]+f.avionics.Director.MOORING
   var seq:int=feed.transit.sequence
   if not await wait_until(func():return feed.transit.sequence>=seq+2,15):reject("Transfer helm not synced");return
   helm.open("Contacts")
   helm.cursor=helm.rows().find_custom(func(row):return str(row[2])=="service_log")
   if helm.cursor<0:reject("Missing active service");return
   confirm()
   helm.cursor=helm.rows().find_custom(func(row):return str(row[2])=="collect")
   if helm.cursor<0:reject("Pickup not available");return
   confirm()
   var phase:="meet" if leg=="tanker" else "deliver"
   if not await wait_until(func():return feed.service.get("phase")==phase,15):reject("Transfer failed: "+helm.radio.notice);return
   if leg=="evacuate":
    if not home.studio.mission_deck.rescue_seat.visible or not home.passengers.guests.has("evac-%d/0"%int(feed.service.id)):
     reject("Evacuated crewmate missing in cabin");return
   elif not home.studio.service.consignment.visible:reject("Transfer cargo missing from deck");return
   await create_timer(0.6).timeout
   await capture("service-"+leg+"-handoff")
   if leg=="evacuate" and not OS.get_environment("FREIGHT_SHOTS").is_empty() and DisplayServer.get_name()!="headless":
    home._leave_pilot()
    await preload("helm_wait.gd").settle(home.walker)
    var seat:Node3D=home.studio.mission_deck.rescue_seat
    var camera:=Camera3D.new();home.add_child(camera)
    camera.global_position=seat.to_global(Vector3(-0.10,1.27,1.12))
    camera.near=0.035;camera.fov=68
    camera.look_at(seat.to_global(Vector3(0,0.75,0)),Vector3.UP)
    home.Exterior.configure_camera(camera,true);home.prompts.hide();home.game_hud.hide()
    camera.make_current()
    await capture("service-rescue-cabin")
  print("PASS: cockpit accepted ",leg," for ",id)
  home.queue_free();await process_frame;quit();return
 if not await wait_until(func():return helm.page=="Radio" and helm.radio.report.get("offer") is Dictionary,15):
  reject("Funded offer missing: "+helm.radio.notice);return
 var offer:Dictionary=helm.radio.report.offer
 await create_timer(1.5).timeout
 await capture("07-radio-offer")
 helm.cursor=0;confirm()
 if not await wait_until(func():return helm.radio.accepted and manifest(1),20):
  reject("Radio order failed: "+helm.radio.notice);return
 if feed.active.id!=offer.id:reject("Manifest and offer disagree");return
 await capture("08-radio-reserved")
 helm.cursor=0;confirm()
 if helm.page!="" or f.avionics.target!=f.traffic.port_id(offer.source):reject("Wrong pickup plotted");return
 print("PASS: cockpit hailed ",id,", reserved ",offer.id," and plotted ",offer.source)
 home.queue_free();await process_frame;quit()
