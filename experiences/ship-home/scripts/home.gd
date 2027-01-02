# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Deeds = preload("pilot_deeds/deeds.gd")
const Traits = preload("res://scripts/pilot_traits/effects.gd")
const OrchardPier=preload("pier03/plan.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
const DeckText=preload("deck_labels.gd")
const Voyage=preload("voyage_checkpoint.gd")
const Studio=preload("res://scripts/studio.gd")
const SPLIT_VIEW_LAYER:=preload("res://scripts/split_chamber.gd").MONITOR_LAYER
const Art=preload("res://scripts/interior.gd")
const Exterior=preload("res://scripts/ship_exterior.gd")
const ExteriorScene=preload("res://exterior.tscn")
var cabin:=Node3D.new()
var service_meshes:=Node3D.new()
var salon_meshes:=Node3D.new()
var salon_lights:Array[Light3D]=[]
var exterior:=ExteriorScene.instantiate() as Exterior
var viewing_exterior:=false
var lift_shutter:=ColorRect.new()
const Fold=preload("res://scripts/fold_space.gd")
var fold_space:Fold
const Dig=preload("res://scripts/cluster_fields.gd")
const Ark=preload("res://scripts/ruin_ark.gd")
const Machine=preload("res://scripts/relic_machine.gd")
const Walker=preload("res://scripts/walker.gd")
const Store=preload("res://scripts/layout_store.gd")
const AvatarClient=preload("res://scripts/workshop_client.gd")
var art=Art.new()
var flight=preload("res://scripts/egregore_flight.gd").new()
var motes:=preload("res://scripts/flight_motes.gd").new()
var harbour=preload("res://scripts/lumi_harbour.gd").new()
var frontier=preload("res://scripts/frontier_visit.gd").new()
var suit_hud=preload("res://scripts/suit_hud.gd").new()
var studio=preload("c6/studio.gd").new()
var hull_fit:=preload("c6/local_deck.gd").new()
var passengers=preload("res://scripts/cabin_passengers.gd").new()
var specialist:=preload("res://scripts/transfers/window_seat.gd").new()
var dye=preload("res://scripts/dye_console.gd").new()
var parts=preload("res://scripts/look_parts.gd").new()
var cards=preload("res://scripts/look_cards.gd").new()
var dock:=preload("dock_panel.gd").new()
var arrival_menu:=-1
var return_to_dock:=false
var computer=preload("res://scripts/ship_computer.gd").new()
var galley_knife:Node3D
var galley=preload("c6/galley.gd").new()
var fabricator=preload("res://scripts/fabricator.gd").new()
var fitting=preload("res://scripts/fitting_station.gd").new()
var survey=preload("res://scripts/orchard_survey.gd").new()
var search:=preload("search_party/adapter.gd").new()
var search_scene:=preload("search_party/shore.gd").new()
var supper:=preload("supper/visit.gd").new()
var mine=preload("res://scripts/ore_outcrop.gd").new()
var echoes=preload("res://scripts/echo_encounter.gd").new()
var echo_hud=preload("res://scripts/echo_hud.gd").new()
var kit=preload("res://scripts/field_kit.gd").new()
var wildlife=preload("res://scripts/field_fauna.gd").new()
var hare=preload("res://scripts/orchard_hare.gd").new()
var garden=preload("res://scripts/botanical_garden.gd").new()
var fish_retry:=Timer.new()
var sample_retry:=Timer.new()
var rejected_harvests:Dictionary={}
var fishing=preload("res://scripts/shore_fishing.gd").new()
var lifeline:=preload("lifeline/board.gd").new()
const Catch=preload("res://scripts/shore_catch.gd")
var riding=false
const LanternVisit=preload("res://scripts/lantern/observatory.gd")
var lantern_visit:LanternVisit
var outside:=false
var ride_platform:AnimatableBody3D
var lift_passage:=preload("lift_passage.gd").new()
const Footing=preload("ship_help/footing.gd")
var footing:=Footing.new()
var lift_start=0.0
var lift_end=0.0
var ride_time=0.0
var walker:ShipWalker
var store=Store.new()
var facilities=preload("res://scripts/activity_facilities.gd").new()
const TrophyCase=preload("res://scripts/trophy_case.gd")
var trophies=TrophyCase.new()
var shelf_choices:Array=[]
const ShelfText=preload("game_language.gd")
var shelf_next:=0
var avatar_client:Node
var furnishings:Node3D
var rows:Array=[]
var undo_rows:Array=[]
var has_undo=false
var editing=false
var item_index=0
var angle=0.0
var ghost:Node3D
var placement=Vector3.ZERO
var placement_valid=false
var surface_offset:=0.0
var mount_normal:=Vector3.UP
var aimed_row:=-1
var art_key:=""
var art_import:Dictionary={}
var pictures=preload("res://scripts/picture_library.gd").new()
var picture_picker=preload("res://scripts/picture_picker.gd").new()
var picture_thread:=Thread.new()
var picture_ticket:=0
var picker_owner:=""
var picker_mouse:=Input.MOUSE_MODE_CAPTURED
var moving_index=-1
var paused=false
var restore_pointer_capture:=false
var foot:=preload("res://scripts/foot_controls.gd").new()
var suspended_for_focus := false
var save_problem := Label.new()
var discard_exit := Button.new()
var closing:=false
var trigger_thrust:=false
var modifier:=false
var stand_timer:=-1.0
var wait_neutral:=false
var boarding_keys:=false
var stabilizing:=false
const STAND_HOLD:=0.60
var dot:=Label.new()
var status:Label
var desktop_input
var finds:=preload("finds.gd").new()
var day:=preload("nearshore/day.gd").new()
var study:=preload("school_lab/lesson.gd").new()
var weapons:=preload("school_range/fighter.gd").new()
var training:=preload("res://scripts/pilot_training.gd").new()
var prompts=preload("res://scripts/ship_prompts.gd").new()
var instruments:=preload("res://scripts/helm_display.gd").new()
var region_session=preload("res://scripts/region_session.gd").new()
var sound:=preload("res://scripts/ship_sound.gd").new()
var preferences=preload("res://scripts/ship_preferences.gd").new()
var game_hud:CanvasLayer
var contact_ring:=preload("contact_ring.gd").new()
var beacons:=preload("mission_beacons.gd").new()
var job_tracker:=preload("job_tracker.gd").new()
var saved_mouse:=Input.MOUSE_MODE_CAPTURED
var saved_3d_disabled:=false
var saved_focus:Control
var transit_locked:=false
var quick=preload("res://scripts/cabin_menu.gd").new()
var station_key:=Button.new()
var last_landing_attempt:=-1
var recall_retry_at:=-1
const Ferry=preload("res://scripts/passenger_ferry.gd")
const FerryText=preload("ferry_journey.gd")
const Camp=preload("res://scripts/field_camp.gd")
var field_camp:=Camp.new()
var orchard:=preload("orchard_encounter.gd").new()
var harvest:=preload("pier03/harvest.gd").new()
var eva:=preload("res://scripts/eva.gd").new()
var bay:=preload("res://scripts/wayfarer_transfer.gd").new()
var fighter:=preload("res://scripts/support_fighter.gd").new()
var rover:=preload("res://scripts/surface_buggy.gd").new()
var field_case:Node3D
var lines:Array[Ferry]=[]
var transfer_guide:Node3D
var ferry:Ferry:
 get:return lines[Ferry.Line.route(flight.avionics.world.passage)]
var leisure:Node3D
var menu=preload("res://scripts/start_menu.gd").new()
var crew=preload("res://scripts/crew_stations.gd").new()
var comms=preload("res://scripts/field_comms.gd").new()
var message=""
var message_time=0.0
var profile=""
var companion:=preload("companion.gd").new()
var arrival_identity_resolved := false

var staged_start := false
var cabin_ready := false
var boarding_stage := "Assembling the cabin"

func _ready() -> void:
 if staged_start:process_mode=Node.PROCESS_MODE_DISABLED
 Engine.max_fps=60
 _inputs()
 var display=get_node_or_null("/root/GameDisplay")
 if display and display.bindings:
  desktop_input=display.bindings
  desktop_input.apply()
  prompts.bindings=desktop_input
 Input.joy_connection_changed.connect(func(_id:int, connected:bool):
  if not connected and is_instance_valid(walker):
   foot.reset()
   kit.cancel_use();kit.trigger_latched=false;walker.field_sprinting=false
   if walker.seated:_reset_helm_input())
 cabin.name="Cabin";add_child(cabin)
 for camera:Camera3D in get_tree().root.find_children("*","Camera3D",true,false):
  _ship_visual_added(camera)
 get_tree().node_added.connect(_ship_visual_added)
 await art.build(cabin,self,staged_start)
 cabin.add_child(studio);await studio.build_fixed(art,staged_start)
 preload("res://scripts/wayfarer_living.gd").new().build(art,studio)
 art.wayfarer.gallery.bind(studio.booth)
 # Hull blocks the outside sun. Only the window bounce enters the cabin.
 art.sun.light_cull_mask&=~(Exterior.CABIN_LAYER|SPLIT_VIEW_LAYER)
 cabin.add_child(service_meshes);cabin.add_child(salon_meshes)
 await art.batch_static(cabin,staged_start,service_meshes,salon_meshes)
 art.wayfarer.build(salon_meshes,cabin.get_node("HullRoof"),art)
 if staged_start and art.build_slice_due():await art.yield_build(get_tree())
 var utensils:=Node3D.new()
 cabin.add_child(utensils);utensils.transform=ShipInterior.galley_frame
 galley_knife=preload("galley_tools.gd").resting_knife(art,utensils)
 cabin.add_child(passengers);passengers.setup(self)
 studio.build_moving(self);art.moving_controls()
 preload("res://scripts/fittings.gd").new().install(art,studio.machines,service_meshes,salon_meshes)
 art.trim.bind(cabin)
 for lamp:Light3D in cabin.find_children("*","Light3D",true,false):
  if lamp!=art.field_lamp and not studio.service_lights.has(lamp):salon_lights.append(lamp)
 if staged_start and art.build_slice_due():await art.yield_build(get_tree())
 exterior.local_ship=true;add_child(exterior)
 boarding_stage="Preparing navigation"
 add_child(flight);flight.lab.studio=studio;await flight.build(art,staged_start)
 boarding_stage="Starting ship systems"
 furnishings=Node3D.new();cabin.add_child(furnishings)
 picture_picker.prompts=prompts;add_child(picture_picker);picture_picker.file_selected.connect(_image_selected)
 picture_picker.visibility_changed.connect(_picker_visibility)
 art.shafts=Art.FixtureAir.new();salon_meshes.add_child(art.shafts)
 art.shafts.build(service_meshes,art,flight)
 walker=Walker.new();walker.helm=art;walker.position=Vector3(0,0.1,-0.55);add_child(walker)
 if flight.harbor:flight.harbor.pilot=walker
 # A seasonal service may close without renumbering any permanent pier.
 lines.resize(Ferry.Line.ROUTES.size())
 for i in lines.size():
  if i!=Ferry.Line.LINK:_open_service(i)
 flight.sector_nodes[0].add_child(field_camp);field_camp.hide()
 flight.add_child(fighter);fighter.setup(self)
 flight.residency.fighter=fighter
 add_child(motes)
 flight.add_child(rover);rover.setup(self)
 bay.bind(self)
 field_camp.position=OrchardPier.camp(flight)
 field_case=Camp.field_case(art,studio.service.cargo,Vector3(-.47,.174,.30))
 field_case.scale=Vector3.ONE*.39;field_case.hide()
 walker.suit_notice.connect(notify)
 walker.helm_transfer.others=_pilot_aisle
 walker.helm_transfer.finished.connect(_helm_ready)
 walker.vitals.defeated.connect(_rescue_character)
 store.saving.connect(func():
  rover.remember();store.suit=walker.suit_state();store.meadows=wildlife.archive();store.territories=wildlife.range_archive()
  remember_voyage()
  store.region_state=flight.avionics.world.snapshot())
 store.saved.connect(func():
  var cutter=flight.avionics.world.siskin
  if cutter.dirty and store.region_state.get("siskin")==cutter.book:
   cutter.dirty=false;cutter.retry_at=0
  var shop=flight.avionics.world.workshop
  if shop.dirty and store.region_state.get("workshop")==shop.book:
   shop.dirty=false;shop.retry_at=0)
 flight.avionics.save_campaign=func():return store.save(rows)
 flight.avionics.contact_scanned.connect(func(key:String,region:int):
  if kit.known(key):flight.avionics.say("Already in the bestiary")
  else:
   kit.record(key,region)
   flight.avionics.say("Bestiary · "+key.capitalize() if kit.known(key) else store.error))
 add_child(fitting);fitting.configure(walker,studio)
 Exterior.configure_camera(walker.pilot_camera,true);Exterior.configure_camera(fitting.camera,true)
 add_child(mine);add_child(garden);add_child(hare);add_child(fishing)
 facilities.register("fishing","fish","aquarium",_owned_fish)
 facilities.register("bazaar","keepsake","specimen-shelf",preload("bazaar_stamp/proof.gd").specimens.bind(store))
 facilities.register("botany","plant","specimen-shelf",store.shelf_samples.bind("botany"))
 facilities.register("geology","mineral","specimen-shelf",store.shelf_samples.bind("geology"))
 flight.autopilot.finished.connect(func(report:String):
  if not walker.seated:notify(report))
 store.saved.connect(_sync_service_deck)
 add_child(sound);sound.setup(self)
 day.setup(self)
 flight.yard_interlock=_hull_launch_interlock
 _load_profile("");_ui()
 weapons.setup(self)
 walker.weapons=weapons
 study.setup(self)
 study.map_requested.connect(day.desk.open_map)
 cabin.add_child(companion);companion.setup(self)
 add_child(eva);eva.setup(self)
 finds.ship=self;game_hud.add_child(finds)
 avatar_client=AvatarClient.new();avatar_client.app_id="art.abysstail.octofox.ship-home"
 avatar_client.boarding_required=staged_start
 cabin.add_child(trophies);trophies.configure(self,avatar_client)
 facilities.register("game-trophies","trophy","trophy-case",trophies.owned)
 parts.client=avatar_client;parts.fitting=fitting
 parts.dye_online=dye_online;dye.dye_online=dye_online
 cards.pieces_requested.connect(parts.open)
 parts.colours_requested.connect(_open_colours)
 dye.wardrobe_requested.connect(parts.begin)
 avatar_client.recipe_resolved.connect(parts.resolved)
 crew.bridge.visitors.bind_client()
 avatar_client.recipe_failed.connect(parts.failed)
 avatar_client.parts_received.connect(parts.receive)
 avatar_client.looks_changed.connect(parts.sync)
 cards.fitting=fitting
 cards.appearance_requested.connect(_open_colours)
 fitting.selection_changed.connect(cards.refresh)
 avatar_client.looks_changed.connect(fitting.sync_looks)
 avatar_client.recipe_resolved.connect(fitting.resolved)
 avatar_client.recipe_failed.connect(fitting.resolve_failed)
 fitting.workshop=avatar_client
 avatar_client.workshop_changed.connect(fitting.inventory_changed)
 computer.workshop=avatar_client;computer.ship=self
 avatar_client.tailor_changed.connect(func():
  if computer.visible and computer.page==computer.TAILOR:computer.refresh())
 computer.captain_freight.configure(self,avatar_client)
 training.trip.setup(training)
 instruments.add_child(instruments.radio)
 instruments.radio.configure(computer.captain_freight)
 instruments.radio.changed.connect(instruments.refresh)
 galley.ship=self;galley.workshop=avatar_client
 avatar_client.apply_meal=_apply_meal
 avatar_client.cooperative_changed.connect(func(capacity):flight.avionics.world.cooperative=capacity)
 avatar_client.galley_served.connect(galley._confirmed)
 avatar_client.production_confirmed.connect(training.practice.production)
 avatar_client.workshop_changed.connect(galley.sync_inventory)
 avatar_client.workshop_changed.connect(store.locker.reconcile.bind(self))
 avatar_client.workshop_changed.connect(_sync_cargo)
 fabricator.workshop=avatar_client;dye.workshop=avatar_client;dye.fitting=fitting
 avatar_client.shelf_probe=store.shelf_probe
 avatar_client.specimens_received.connect(func(data:Dictionary):
  if not profile.is_empty() and avatar_client.profile_id==profile:
   store.update_specimens(rows,data);_sync_service_deck())
 avatar_client.sample_finished.connect(sample_sent)
 avatar_client.workshop_changed.connect(sync_samples,CONNECT_DEFERRED)
 sample_retry.one_shot=true
 add_child(sample_retry)
 sample_retry.timeout.connect(func():
  if sample_player()=="":avatar_client.refresh_workshop()
  else:sync_samples())
 fish_retry.one_shot=true
 add_child(fish_retry)
 fish_retry.timeout.connect(retry_catches)
 avatar_client.fish_stock_changed.connect(update_fish)
 avatar_client.fish_stock_changed.connect(sync_catches,CONNECT_DEFERRED)
 avatar_client.fish_transferred.connect(fish_sent)
 avatar_client.workshop_changed.connect(func():
  var stock:Dictionary=avatar_client.inventory
  if stock.get("installed") is Array and avatar_client.profile_id==profile and not profile.is_empty():
   var mounted:Array=Store.Fleet.mounted(store,flight.avionics,stock.installed)
   if flight.avionics.installed!=mounted:
    flight.avionics.installed=mounted
    _sync_service_deck()
    if not store.save(rows):notify(store.error)
  computer.refresh())
 avatar_client.workshop_changed.connect(fabricator.refresh)
 avatar_client.workshop_changed.connect(dye.refresh)
 avatar_client.workshop_changed.connect(func():studio.sync_dye_block(avatar_client.inventory))
 fitting.changed.connect(dye.paint_preview)
 avatar_client.boarding_verified.connect(func(owner:String):
  if _new_pilot(owner):_load_profile(owner))
 avatar_client.appearance_changed.connect(_appearance)
 avatar_client.unavailable.connect(_identity_lost)
 # The account connection stays live while Home owns the controller.
 avatar_client.process_mode=Node.PROCESS_MODE_ALWAYS
 if staged_start:
  await garden.prepare_patch(true)
  await prepare_shore(display)
  # The first cabin draw can block on a new driver's shaders. Do it behind
  # the arrival screen before starting the SDK socket's handshake deadline.
  if transit_locked and not visible and DisplayServer.get_name()!="headless":
   boarding_stage="Preparing the cabin view"
   show()
   # A software Vulkan device can defer compilation until its swapchain
   # fills. Retire the queued frames before opening the local connection.
   var software:=RenderingServer.get_video_adapter_type()==RenderingDevice.DEVICE_TYPE_CPU
   if software:avatar_client.boarding_timeout_ms=90000
   var frames:=4 if software else 1
   for frame in frames:await RenderingServer.frame_post_draw
   await get_tree().process_frame
 add_child(avatar_client);avatar_client.connect_host()
 add_child(region_session);region_session.setup(self)
 if OS.get_environment("EGREGORE_COUNTER")!="":
  market_sheet=load("res://market/boardwalk/decision.gd").new()
  add_child(market_sheet)
 menu_nav.ship=self;add_child(menu_nav)
 art.cylinder_sections.clear()
 cabin_ready=true
 process_mode=Node.PROCESS_MODE_INHERIT
 get_tree().auto_accept_quit=false
 if DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _field_reflections() -> void:
 var streams:Art.Streams=art.field_streams
 var amount:=0.
 if flight.mode!=flight.Mode.BERTH and streams.is_visible_in_tree() and (flight.avionics.transit<=0. or flight.passage.visible):
  if flight.expedition.away():streams.sample(-2,flight.expedition.point,flight.coast.clock)
  else:streams.sample(flight.avionics.sector,flight.location,flight.coast.clock)
  var clear:float=(1.-clampf(flight.local_air,0.,1.))*(1.-clampf(flight.cloud_cover,0.,1.))
  amount=streams.energy*flight.shafts.field_gain*clear
 var bearing:Vector3=flight.attitude.transposed()*streams.direction
 var tint:=streams.tint
 var passage=flight.passage
 if passage.visible:
  var weight:float=clampf(passage.reflection*3.,0.,1.)
  amount=lerpf(amount,passage.reflection*instruments.effect_gain,weight)
  tint=tint.lerp(passage.tint,weight)
  bearing=bearing.lerp(passage.bearing,weight)
 if not hull_fit.active:art.light_from_field(amount if salon_meshes.visible else 0.,tint,bearing,instruments.pilot_dim)
 exterior.light_from_field(amount,tint,bearing)

func _ship_visual_added(node:Node) -> void:
 if node is Camera3D and node.get_world_3d()==get_world_3d():
  # A second camera in the same world (including a spectator viewport) sees the hull.
  Exterior.configure_camera(node,false)
  node.cull_mask&=~SPLIT_VIEW_LAYER
 elif node is VisualInstance3D and cabin.is_ancestor_of(node):
  node.layers=Exterior.CABIN_LAYER
  if node is Light3D:node.light_cull_mask=Exterior.CABIN_LAYER
 elif is_instance_valid(walker) and node is GeometryInstance3D and walker.is_ancestor_of(node):
  node.layers=1 if viewing_exterior else Exterior.CABIN_LAYER

func _set_ship_view(at_dock:bool) -> void:
 Exterior.configure_camera(walker.camera,not at_dock)
 if viewing_exterior!=at_dock:
  viewing_exterior=at_dock
  var video=get_node_or_null("/root/GameDisplay")
  if video:video.view_changed(at_dock)
  for mesh:GeometryInstance3D in walker.find_children("*","GeometryInstance3D",true,false):
   mesh.layers=1 if at_dock else Exterior.CABIN_LAYER
 walker.arm.collision_mask=(flight.WALK_LAYER|Exterior.HULL_COLLISION|preload("field_refuges.gd").CANOPY_LAYER) if at_dock else 3

func _inputs() -> void:
 for action in ["pilot_pitch_up","pilot_pitch_down","pilot_yaw_left","pilot_yaw_right","pilot_brake","roll_left","roll_right","throttle_down","throttle_up","pilot_thrust","pilot_fire","walk_left","walk_right","walk_forward","walk_back","look_left","look_right","look_up","look_down","fly_up","fly_down","fly_left","fly_right","walk_run","decorate","confirm_place","cancel_ship","next_item","previous_item","rotate_left","rotate_right","pick_item","undo_place","interact","pause_ship","quick_ship","remove_piece"]:
  if not InputMap.has_action(action):InputMap.add_action(action,0.18)
 var keys={"kite_mark":KEY_T,"walk_key_left":KEY_A,"walk_key_right":KEY_D,"walk_key_forward":KEY_W,"walk_key_back":KEY_S,"field_interact":prompts.USE_KEY,"field_swap":KEY_Z,"field_jump":KEY_SPACE,"field_crouch":KEY_CTRL,"field_jet":KEY_J,"field_prev":KEY_Q,"field_next":KEY_E,"field_use":KEY_G,"field_rations":KEY_U,"personal_inventory":KEY_I,"suit_jump":KEY_SPACE,"suit_crouch":KEY_CTRL,"suit_jet":KEY_J,"suit_ward":KEY_V,"remove_piece":KEY_DELETE,"quick_ship":KEY_M,"pilot_pitch_up":KEY_S,"pilot_pitch_down":KEY_W,"pilot_yaw_left":KEY_A,"pilot_yaw_right":KEY_D,"roll_left":KEY_Q,"roll_right":KEY_E,"throttle_down":KEY_BRACKETLEFT,"throttle_up":KEY_BRACKETRIGHT,"fly_up":KEY_R,"fly_down":KEY_C,"fly_left":KEY_Z,"fly_right":KEY_X,"walk_left":KEY_A,"walk_right":KEY_D,"walk_forward":KEY_W,"walk_back":KEY_S,"walk_run":KEY_SHIFT,"decorate":KEY_TAB,"confirm_place":KEY_ENTER,"cancel_ship":KEY_ESCAPE,"next_item":KEY_BRACKETRIGHT,"previous_item":KEY_BRACKETLEFT,"rotate_left":KEY_Q,"rotate_right":KEY_E,"pick_item":KEY_Y,"undo_place":KEY_Z,"interact":prompts.USE_KEY,"pause_ship":KEY_P}
 for action in keys:
  if not InputMap.has_action(action):InputMap.add_action(action)
  var key=InputEventKey.new();key.physical_keycode=keys[action];InputMap.action_add_event(action,key)
 var pads={"kite_mark":JOY_BUTTON_Y,"field_interact":prompts.USE_BUTTON,"field_swap":JOY_BUTTON_Y,"field_jump":prompts.JUMP_BUTTON,"suit_jump":JOY_BUTTON_A,"undo_place":JOY_BUTTON_BACK,"remove_piece":JOY_BUTTON_RIGHT_STICK,"quick_ship":JOY_BUTTON_BACK,"pilot_brake":JOY_BUTTON_RIGHT_SHOULDER,"decorate":JOY_BUTTON_Y,"confirm_place":JOY_BUTTON_B,"cancel_ship":JOY_BUTTON_A,"next_item":JOY_BUTTON_RIGHT_SHOULDER,"previous_item":JOY_BUTTON_LEFT_SHOULDER,"rotate_left":JOY_BUTTON_DPAD_LEFT,"rotate_right":JOY_BUTTON_DPAD_RIGHT,"pick_item":JOY_BUTTON_X,"interact":JOY_BUTTON_B,"pause_ship":JOY_BUTTON_START,"walk_run":JOY_BUTTON_LEFT_STICK}
 for action in pads:
  var button=InputEventJoypadButton.new();button.device=-1;button.button_index=pads[action];InputMap.action_add_event(action,button)
 var axes={"field_aim":[JOY_AXIS_TRIGGER_LEFT,1],"field_use":[JOY_AXIS_TRIGGER_RIGHT,1],"pilot_left":[JOY_AXIS_LEFT_X,-1],"pilot_right":[JOY_AXIS_LEFT_X,1],"pilot_up":[JOY_AXIS_LEFT_Y,-1],"pilot_down":[JOY_AXIS_LEFT_Y,1],"pilot_thrust":[JOY_AXIS_TRIGGER_LEFT,1],"pilot_fire":[JOY_AXIS_TRIGGER_RIGHT,1],"walk_left":[JOY_AXIS_LEFT_X,-1],"walk_right":[JOY_AXIS_LEFT_X,1],"walk_forward":[JOY_AXIS_LEFT_Y,-1],"walk_back":[JOY_AXIS_LEFT_Y,1],"look_left":[JOY_AXIS_RIGHT_X,-1],"look_right":[JOY_AXIS_RIGHT_X,1],"look_up":[JOY_AXIS_RIGHT_Y,-1],"look_down":[JOY_AXIS_RIGHT_Y,1]}
 for action in axes:
  if not InputMap.has_action(action):InputMap.add_action(action,0.18)
  var axis=InputEventJoypadMotion.new();axis.device=-1;axis.axis=axes[action][0];axis.axis_value=axes[action][1];InputMap.action_add_event(action,axis)

 var mouse:=InputEventMouseButton.new();mouse.button_index=MOUSE_BUTTON_LEFT;InputMap.action_add_event("field_use",mouse)
 var aim_mouse:=InputEventMouseButton.new();aim_mouse.button_index=MOUSE_BUTTON_RIGHT;InputMap.action_add_event("field_aim",aim_mouse)
 for action in ["fish_reel","fish_hook"]:
  var reeling:bool=action=="fish_reel"
  if InputMap.has_action(action):continue
  InputMap.add_action(action,0.12)
  var axis:=InputEventJoypadMotion.new();axis.device=-1;axis.axis=JOY_AXIS_TRIGGER_RIGHT if reeling else JOY_AXIS_TRIGGER_LEFT
  axis.axis_value=1;InputMap.action_add_event(action,axis)
  var key:=InputEventKey.new();key.physical_keycode=KEY_SPACE if reeling else KEY_R;InputMap.action_add_event(action,key)

func remember_voyage() -> void:
 if flight.remote_helm or crew.bridge.guest:return
 store.systems=flight.avionics.snapshot()
 store.systems.navigation=Voyage.capture(flight,computer.saving_target)

func _new_pilot(id:String) -> bool:
 if profile!=id:return true
 var next:=Store.Pilot.identity(avatar_client,id)
 return (store.pilot.actor if store.pilot else "")!=next

func _hull_launch_interlock() -> String:
 var reason:String=day.launch_interlock()
 if reason=="" and hull_fit.active and not hull_fit.quarters.boarding.lifts.can_depart():
  return DeckText.t(lift_passage.WAIT)
 return reason

func _load_profile(id:String) -> void:
 hull_fit.review={}
 footing.request=[]
 footing.resume_flight=false
 var account:=Store.Pilot.identity(avatar_client,id)
 if staged_start and not id.is_empty() and account.is_empty():
  _identity_lost("The local pilot does not match the signed-in player.")
  return
 var changed:=_new_pilot(id)
 if changed:
  if not id.is_empty():arrival_identity_resolved=false
  # Expire the previous pilot's transient HUD before any fresh warnings
  # (including a failed save on departure) are raised.
  message="";message_time=0.
  if is_instance_valid(status):status.hide();status.text=""
 if speech.is_inside_tree():
  if changed:speech.reset()
  else:speech.interrupt()
 supper.clear()
 search_scene.clear()
 study.clear()
 weapons.clear()
 region_session.shore.campus.reset()
 day.detach()
 instruments.receiver.clear()
 specialist.clear(self)
 if lantern_visit:lantern_visit.finish(self,false)
 if companion.is_inside_tree() or hull_fit.active:companion.forget()
 _cancel_rack_use()
 if frontier.active:frontier.finish(false)
 if harbour.active:harbour.finish()
 crew.bridge.return_home()
 arrival_menu=-1;return_to_dock=false;dock.hide()
 if eva.active:eva.finish()
 if fighter.active:fighter.finish()
 if crew.wing.active:crew.wing.finish()
 if changed:
  if profile:comms.clear_session();crew.set_roster([])
  echoes.leave();region_session.reset_garden();kit.pulses=kit.CELL_CAPACITY;kit.recharge=0;kit.cooldown=0;foot.ability=0
 if changed and instruments.radio.is_inside_tree():instruments.radio.clear()
 studio.machines.update_in=0
 if rover.driving:
  if not store.save(rows):notify(store.error)
  rover.leave()
 if cabin_ready and changed and walker.suit_state()!=store.suit:
  if not store.save(rows):notify(store.error)
 if editing:_edit(false)
 pictures.discard_unused(store,undo_rows,rows)
 if paused:_pause(false)
 _close_quick();_end_leisure()
 if is_instance_valid(walker) and walker.helm_transfer.active:walker.helm_transfer.finish(walker,false)
 if lift_passage.active:lift_passage.abort(self)
 if is_instance_valid(walker) and walker.seated:
  # Profile changes return to the reserved central approach before replacing furniture.
  instruments.clear();walker.stand(Vector3(0,0.08,-2.56))
 if survey.is_inside_tree():survey.close()
 if mine.active:mine.close()
 if garden.active:garden.close()
 if fishing.walker!=null:fishing.close()
 if hull_fit.active or outside or riding or walker.position.y< -0.4:
  walker.position=Vector3(0,0.08,-0.55);walker.velocity=Vector3.ZERO
 walker.stationary=false;riding=false;ride_platform=null
 _outside(false)
 if parts.is_inside_tree():parts.close()
 if dye.is_inside_tree() and dye.visible:dye.close(false)
 computer.return_to_computer=false
 if computer.is_inside_tree():computer.close()
 if galley.is_inside_tree() and galley.visible:galley.close()
 if fabricator.is_inside_tree():fabricator.close()
 if not hull_fit.retire(self):
  _pause(true);notify(hull_fit.BLOCKED);return
 studio.lift.position.y=0;studio.set_exit_height(Art.LOWER_Y);exterior.set_propulsion(1.0,0.0)
 fitting.selected_pieces.clear()
 trophies.reset()
 fitting.load_set(id)
 profile=id;rows=store.load_home(id,account);wildlife.load_archive(store.meadows,store.territories);preferences.load_for(self);undo_rows=[];has_undo=false;moving_index=-1
 for site in flight.digs:
  site.leave();site.destination=-1;site.sync(store.field_scans)
 for ark in flight.arks:
  ark.plate.hide();ark.destination=-1;ark.sync(store.relics)
 for machine in flight.machines:
  machine.plate.hide()
  machine.sync(store.relics)
 Traits.sync(walker.vitals,Traits.loaded(self))
 walker.load_suit(store.suit);store.suit=walker.suit_state()
 if instruments.is_inside_tree():instruments.clear()
 flight.avionics.fresh(store.systems,store.region_state)
 if not id.is_empty() and store.writable:
  if store.pilot:day.bind_pilot()
  else:store.bind_launches(flight.avionics.world)
 if not id.is_empty() and store.model==Store.Fleet.INDUSTRIAL:
  if not hull_fit.enter(self):
   # Do not let the fallback cabin save over a Bison that could not mount.
   store.writable=false
   _load_profile("")
   _pause(true);notify(hull_fit.BLOCKED)
   return
  hull_fit.arrive(self)
 apply_hull()
 _sync_service_deck()
 flight.reset(store.berth)
 var split:=Footing.split_save(self)
 Voyage.restore(flight,store.systems,(store.shore_berth>=0 and not split) or not store.recall.is_empty())
 if split and flight.mode==flight.Mode.FLYING:store.shore_berth=-1
 if not id.is_empty():call_deferred("_restore_shared_pallet",id)
 restore_passage()
 if is_instance_valid(avatar_client):
  sample_retry.stop();rejected_harvests.clear()
  if profile!="" and avatar_client.profile_id==profile:avatar_client.refresh_workshop()
  fish_retry.stop();avatar_client.reset_fish()
  if profile!="":avatar_client.read_fish()
 if is_instance_valid(avatar_client):trophies.restore()
 update_fish()
 _draw_furniture()
 search.bind(self)
 if job_tracker.is_inside_tree():job_tracker.bind_profile()
 if companion.is_inside_tree():companion.reset()
 day.enter()
 if changed and training.is_inside_tree() and training.pilot==id:training._switch_pilot()
 if not store.error.is_empty():notify(store.error)

func _restore_shared_pallet(id:String) -> void:
 if profile==id and computer.shared_dispatch.port>0:
  computer.captain_freight.poll(id,computer.shared_dispatch.port,computer.freight_port())

var sorter:Node3D
var ore_rack=preload("bison.gd").new()

func apply_hull() -> void:
 flight.set_model(store.model)
 show_hull(store.model)

func show_hull(id:String) -> void:
 var heavy:bool=id==Store.Fleet.INDUSTRIAL
 if hull_fit.local_view(self):
  if crew.bridge.guest:return
  art.trim.industrial=heavy
  for craft in [fighter,crew.wing,rover]:art.trim.apply_to(craft)
  exterior.switch_model(heavy,art)
  if eva.home:eva.ship_ports()
  return
 var booth:Node3D=studio.mission_deck.saloons[1]
 if heavy and not sorter:
  sorter=Node3D.new();sorter.name="OreSorter";salon_meshes.add_child(sorter)
  sorter.global_transform=booth.global_transform
  ore_rack.hold(sorter,art)
  studio.mount_reader("sorter",sorter,Vector3(-.735,.17,.76)).rotation.y=-PI/2
 if sorter:
  sorter.visible=heavy
  for body in sorter.find_children("*","StaticBody3D",true,false):body.collision_layer=1 if heavy else 0
 booth.visible=not heavy
 for body in booth.find_children("*","StaticBody3D",true,false):
  body.collision_layer=0 if heavy else 1
 art.trim.switch(heavy,self)
 art.wayfarer.gallery.refresh(furnishings,heavy)
 specialist.refit(self)
 if editing and is_instance_valid(ghost):_pose_preview()
 exterior.switch_model(heavy,art)
 if eva.home:eva.ship_ports()

func _sync_cargo() -> void:
 if hull_fit.staging:return
 if hull_fit.active:
  hull_fit.quarters.sync()
  return
 if not is_instance_valid(studio.service.cargo) or profile.is_empty():return
 var w=flight.avionics.world
 var records=w.orbital
 var sealed:bool=records.collected()>0 and records.job.family in ["assay","recorder","mining"]
 studio.service.pack(store.locker.stacks(self),sealed,w.devices.online())

func _sync_service_deck() -> void:
 if hull_fit.staging:return
 var world=flight.avionics.world
 if hull_fit.active:hull_fit.quarters.sync()
 else:
  if sorter and sorter.visible:ore_rack.sync(store.drift.stock if world.devices.online() else {},Store.Fleet.MINERALS)
  studio.service.sync(flight.avionics.installed,world.devices.online())
  studio.sync_devices(world.devices)
  if is_instance_valid(fabricator.workshop) and is_instance_valid(fabricator.ship):studio.machines.workshop_status(fabricator)
  _sync_cargo()
  var shared=computer.captain_freight
  var aboard:bool=shared.profile==profile and (shared.active.get("stage",0)==2 or shared.service_cargo())
  var j:Dictionary=shared.service if shared.profile==profile else {}
  var rescue:Dictionary=j if j.get("kind")=="evacuate" and j.get("phase")=="deliver" else {}
  studio.mission_deck.rescue_seat.visible=not rescue.is_empty()
  var observers:Array=flight.deeds.watch.roster(self)
  studio.mission_deck.sync(world.passengers()+observers.size())
  studio.service.consignment.visible=world.devices.online() and (world.consignment_aboard() or aboard)
  passengers.sync(world,rescue,observers)
  field_case.visible=world.devices.online() and world.Trip.aboard(world.expedition) and world.expedition.carrier=="private"
 field_camp.sync(self);rover.sync()
 orchard.sync(self)
 if outside and flight.station_rooms.has(visit_berth()):flight.station_rooms[visit_berth()].sync_teams(world,true)
 shelf_choices=facilities.results("specimen-shelf")
 var selected:=shelf_choices.find_custom(func(row):return row.id==store.shelf_id)
 if not hull_fit.active:studio.show_specimen(shelf_choices[selected] if selected>=0 else {})
 shelf_next=selected+1
 if not hull_fit.active:
  for species in studio.species_plates:studio.species_plates[species].visible=store.observations.has(species)

func _shelf_action() -> String:
 if shelf_choices.is_empty():return ShelfText.t("Inspect the shelf","field-tools")
 if shelf_next>=shelf_choices.size():return ShelfText.t("Clear the shelf","field-tools")
 var item:Dictionary=shelf_choices[shelf_next]
 if item.result_type=="keepsake":return ShelfText.t("Display Rook’s ticket punch","bazaar-punch")
 return ShelfText.t("Display · %s","field-tools")%ShelfText.t(str(item.sku).capitalize(),"goods")

func transit_session() -> Node:
 return null

func set_transit_controls(locked:bool) -> void:
 transit_locked=locked
 if locked:speech.interrupt();_close_quick();_end_leisure()
 walker.walking=not locked and not paused and not day.opening.busy()
 if not locked:_capture_gameplay.call_deferred()

func transit_boarding_ready() -> bool:
 return avatar_client.active and avatar_client.boarding_authorized and not profile.is_empty() and profile==avatar_client.profile_id and (not staged_start or day.ready())

func transit_avatar_ready() -> bool:
 return arrival_identity_resolved

func _appearance(descriptor:Dictionary) -> void:
 var id=str(descriptor.get("profile",""))
 if id.is_empty():_identity_lost("No active profile");return
 if avatar_client.active and avatar_client.profile_id!=id:return
 # A failed import also leaves a descriptor. Only a successfully installed
 # body can turn a notification with the same digest into a no-op.
 if arrival_identity_resolved and not _new_pilot(id) and walker.avatar_owner==id and is_instance_valid(walker.skeleton) \
   and fitting.live_descriptor.get("sha256","")!="" and fitting.live_descriptor.get("sha256")==descriptor.get("sha256"):
  fitting.live_descriptor=descriptor
  return
 if eva.phase==eva.Phase.WORK:eva.finish()
 if rover.driving:rover.leave()
 if _new_pilot(id):
  if clan_visit:clan_visit.finish(false)
  parts.close()
  if editing:_edit(false)
  fitting.finish()
  _load_profile(id)
  if profile!=id:return
 _end_leisure()
 fitting.live_descriptor=descriptor
 if fitting.active and id==profile and not fitting.returning:
  fitting.clear_garment();fitting.preview_installed=false;fitting.current=-1
  arrival_identity_resolved=walker.install_avatar(descriptor);return
 if dye.visible:dye.close(false)
 fitting.finish()
 var ready_model:Node3D
 var loader=get_node_or_null("/root/GameDisplay/BoardingModel")
 if loader and avatar_client.boarding_authorized and id==avatar_client.profile_id:
  ready_model=loader.claim(descriptor)
 arrival_identity_resolved=walker.install_avatar(descriptor,"",ready_model)
 if arrival_identity_resolved:fitting.show_set(fitting.equipped_set)
 if not arrival_identity_resolved:notify("Your character could not be loaded.")

func _identity_lost(reason:String) -> void:
 specialist.clear(self)
 if clan_visit:clan_visit.finish(false)
 if frontier.active:frontier.finish(false)
 if harbour.active:harbour.finish()
 var loader=get_node_or_null("/root/GameDisplay/BoardingModel")
 if loader:loader.retire()
 if flight.market:flight.market.visit(false)
 if comms.visible:comms.close()
 comms.clear_session()
 if eva.active:eva.finish()
 if staged_start and not transit_locked and not profile.is_empty():
  _quit()
  return
 _end_leisure()
 arrival_identity_resolved=true
 parts.close()
 if dye.visible:dye.close(false)
 computer.return_to_computer=false;computer.close();fabricator.close()
 fitting.finish()
 fitting.live_descriptor={}
 study.clear()
 walker.anonymous()
 if not profile.is_empty():
  if editing:_edit(false)
  _load_profile("");_pause(true)
 notify("Guest home · "+reason)

func _ui() -> void:
 var layer=CanvasLayer.new();game_hud=layer;add_child(layer)
 lift_shutter.color=Color("101c22");lift_shutter.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.add_child(lift_shutter);lift_shutter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);lift_shutter.hide()
 var overlay=Control.new();overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(overlay)
 status=Label.new();status.hide();prompts.status_chip(status);overlay.add_child(status)
 dot.hide();dot.text="·";dot.add_theme_font_size_override("font_size",28);dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER);overlay.add_child(dot)
 save_problem.hide();save_problem.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 save_problem.add_theme_color_override("font_color",Deck.ROSE)
 Deck.button(discard_exit,"exit",Deck.ROSE);discard_exit.text="Leave without saving";discard_exit.pressed.connect(_finish_exit)
 layer.add_child(cards);layer.add_child(dye);layer.add_child(parts)
 layer.add_child(computer);computer.dismissed.connect(_close_fabricator)
 galley.glyph=prompts.glyph;layer.add_child(galley);galley.dismissed.connect(_close_fabricator)
 layer.add_child(fabricator);fabricator.dismissed.connect(_close_fabricator)
 layer.add_child(instruments);instruments.prompts=prompts;instruments.bind(flight,walker)
 layer.add_child(dock);dock.chosen.connect(_dock_action)
 computer.resized.connect(_fit_dock)
 instruments.page_changed.connect(_reset_helm_input)
 instruments.fighter_requested.connect(func():
  var why:String=fighter.deploy()
  if why!="":flight.avionics.say(bay.text(why)))
 instruments.operate.connect(_pilot_interact)
 instruments.business_requested.connect(func():
  if not crew.bridge.guest and flight.avionics.world.company.assigned()!="":
   computer.open(computer.COMPANY,0))
 instruments.setting_requested.connect(func(key:String):
  if preferences.change(self,key,1)!=OK:flight.avionics.say("Could not save "+key)
  else:flight.avionics.say(key+" · "+preferences.display(self,key)))
 suit_hud.walker=walker;layer.add_child(suit_hud)
 job_tracker.ship=self;layer.add_child(job_tracker)
 beacons.ship=self;layer.add_child(beacons)
 var vehicle_hud:=preload("vehicle_hud.gd").new()
 layer.add_child(vehicle_hud);vehicle_hud.setup(self)
 layer.add_child(prompts)
 echoes.setup(self);echo_hud.configure(self,layer)
 foot.ship=self;layer.add_child(foot)
 contact_ring.ship=self;layer.add_child(contact_ring)
 layer.add_child(station_key);station_key.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT);station_key.offset_left=14;station_key.offset_top=-50;station_key.offset_bottom=-12;station_key.focus_mode=Control.FOCUS_NONE
 preload("world_paper.gd").button(station_key,"",preload("world_paper.gd").HEAD,8)
 station_key.add_theme_font_size_override("font_size",17)
 if DeckText.L.current() in ["ja","zh_Hans"]:
  for label in [station_key,status,prompts.bubble,prompts.commands]:
   DeckText.L.apply_font(label)
 prompts.button_hint(station_key,"quick_ship")
 station_key.pressed.connect(_open_walk_menu)
 layer.add_child(quick);quick.chosen.connect(_visit);quick.dismissed.connect(_close_quick)
 survey.configure(self,layer);fishing.configure(self,layer);garden.configure(self,layer);mine.configure(self,layer);hare.configure(self);kit.configure(self,layer);fabricator.ship=self
 prompts.used.connect(func(id:String):
  if id.begins_with("frontier/"):
   if frontier.active and not paused:frontier.use(id)
   return
  if id.begins_with("lumi/"):
   if harbour.active and not paused:harbour.use(id)
   return
  if id.begins_with("eva/"):
   if not paused and id==eva.cue_id():eva.interact(id)
   return
  if id=="field/hunt":
   if weapons.managed():weapons.shortcut("fire");return
   if kit.available() and kit.slot==3 and walker.field_aiming:kit.fire_pulse()
   return
  if id=="field/reload":
   if weapons.managed():weapons.shortcut("reload");return
   if kit.available() and kit.slot==3 and _station()=="":kit.reload_pulse()
   return
  if id=="stand" and is_instance_valid(leisure):_end_leisure();return
  if not paused and not riding and not editing and not fitting.active and not fabricator.visible and not computer.visible and not walker.seated and id==_station():_use_nearby())

 var pause_layer:=CanvasLayer.new();pause_layer.layer=110;add_child(pause_layer)
 add_child(crew);crew.setup(self,layer)
 speech.ship=self;pause_layer.add_child(speech)
 menu.ship=self;pause_layer.add_child(menu)
 comms.ship=self;pause_layer.add_child(comms)
 training.ship=self;layer.add_child(training)
 training.visibility_changed.connect(_place_status)
 training.item_rect_changed.connect(_place_status)

func _on_deck(preview:=false) -> bool:
 if outside or (day.in_school() and not day.can_board()):return false
 return not (frontier.active or harbour.active) and cabin_ready and walker.walking and not ((paused and not preview) or outside or editing or riding or walker.stationary or walker.seated or fitting.active or computer.visible or fabricator.visible or survey.visible or mine.active or garden.active or fishing.phase!=fishing.Phase.AWAY)

func visit_berth() -> int:
 var w=flight.avionics.world
 if w.Line.travelling(w.passage):return -1
 if w.passage.get("phase","") in ["visiting","transfer"]:
  var stops:Array=w.Line.itinerary(w.passage)
  return flight.Regions.CONTACTS[stops[w.Line.progress(w.passage)]].site
 return store.shore_berth if store.shore_berth>=0 else flight.berth

func passage_site() -> int:
 var berth:=visit_berth()
 return flight.Regions.BERTH_CONTACT[berth] if berth>=0 and flight.mode==flight.Mode.BERTH else -1

# Landing point shared by passenger transports. The private ship keeps its own berth.
func arrive_by_transport(berth:int) -> bool:
 if berth<0 or berth>=flight.BERTHS.size() or flight.mode!=flight.Mode.BERTH or not store.recall.is_empty() or not flight.avionics.world.passage.is_empty():return false
 var previous:int=store.shore_berth
 store.shore_berth=berth
 if not store.save(rows):
  store.shore_berth=previous;return false
 restore_shore()
 return true

func restore_shore() -> void:
 if flight.mode!=flight.Mode.BERTH:return
 var berth:=visit_berth()
 if berth<0 or berth>=flight.BERTHS.size():return
 var contact:int=flight.Regions.BERTH_CONTACT[berth]
 if contact in ferry.Line.PORTS:step_onto_pier(ferry.Line.pier_for(contact))
 else:
  walker.global_position=flight.to_global(flight.BERTHS[berth]+Vector3(0,flight.GROUND_Y+0.08,6.4))
  _outside(true)
  if berth==flight.berth:studio.set_exit_height(flight.GROUND_Y)
  walker.velocity=Vector3.ZERO;walker.require_neutral=true;walker.reset_physics_interpolation()

func can_recall() -> bool:
 if computer.wallet.protected_ticket():return false
 return not crew.bridge.guest and not day.in_school() and outside and flight.mode==flight.Mode.BERTH and visit_berth()>=0 and visit_berth()!=flight.berth

func recall_duration() -> int:
 return clampi(14+ceili(flight.BERTHS[flight.berth].distance_to(flight.BERTHS[visit_berth()])/flight.Regions.CRUISE_SPEED),15,600)

func call_ship() -> String:
 if computer.wallet.protected_ticket():return computer.wallet.ticket_hint()
 if not can_recall():return "Call the ship from a landing site on foot."
 if not store.recall.is_empty():return "Your ship is already on its way."
 var old_shore:int=store.shore_berth
 store.systems=flight.avionics.snapshot()
 var now:int=flight.avionics.world.now
 store.shore_berth=visit_berth();store.recall={"start":now,"due":now+recall_duration()}
 if not store.save(rows):
  store.shore_berth=old_shore;store.recall={};return store.error
 recall_retry_at=-1
 return "Ship dispatched to the landing pad."

func tick_recall() -> void:
 if store.recall.is_empty() or computer.wallet.protected_ticket():return
 if day.in_school():
  # An interrupted pre-release recall cannot move the yard's hull.
  # Leave the traveller, fare and real passenger return untouched.
  if day.ready() and flight.avionics.world.now>=recall_retry_at:
   var recalled:Dictionary=store.recall
   store.recall={}
   if not store.save(rows):
    store.recall=recalled;recall_retry_at=flight.avionics.world.now+5;notify(store.error)
   else:notify(day.pilot.course.current().hint)
  return
 if not can_recall():return
 var w=flight.avionics.world
 var destination:=visit_berth()
 var t:=clampf((w.now+w.fraction-store.recall.start)/float(store.recall.due-store.recall.start),0,1)
 var position_at:Vector3=flight.BERTHS[flight.berth].lerp(flight.BERTHS[destination],smoothstep(0,1,t))+Vector3.UP*48*sin(PI*t)
 var heading:Basis=flight.dock_basis(flight.berth).slerp(flight.dock_basis(destination),t)
 exterior.transform=flight.transform*Transform3D(heading,position_at)
 exterior.set_propulsion(smoothstep(0.85,1,t),sin(PI*t))
 if t<1 or w.now<recall_retry_at:return
 # Rebase the on-foot physics frame once free-standing, leaving active field cameras intact.
 if walker.stationary or riding or fishing.phase!=fishing.Phase.AWAY or mine.active or garden.active:return
 var order:Dictionary=store.recall;var old_berth:int=store.berth;var before:Dictionary=w.snapshot()
 var refund:int=w.Trip.Recall.arrive(w,flight,flight.Regions.BERTH_CONTACT[destination])
 store.berth=destination;store.recall={}
 if not store.save(rows):
  store.berth=old_berth;store.recall=order;w.restore(before)
  recall_retry_at=w.now+5;notify(store.error);return
 var foot:=flight.to_local(walker.global_position)
 var facing:Vector3=flight.global_basis.inverse()*Vector3(sin(walker.yaw),0,cos(walker.yaw))
 flight.reset(destination);exterior.transform=Transform3D.IDENTITY;exterior.set_propulsion(1,0)
 studio.set_exit_height(flight.GROUND_Y)
 walker.global_position=flight.to_global(foot);facing=flight.global_basis*facing
 walker.yaw=atan2(facing.x,facing.z);walker.pivot.rotation=Vector3(walker.pitch,walker.yaw,0);walker.velocity=Vector3.ZERO
 _outside(true);walker.reset_physics_interpolation()
 if computer.visible:computer.refresh()
 notify("Your ship is at the landing pad."+(" Unused fare refunded: %d cr."%refund if refund else ""))

func ticket_arch() -> bool:
 return outside and passage_site()==1 and walker.global_position.distance_squared_to(flight.to_global(OrchardPier.frame(flight)*OrchardPier.TICKET))<1.44*1.44

func nearby_pier() -> int:
 if ticket_arch():return 1
 var site:=passage_site()
 if outside:
  for boat in lines:
   if not boat:continue
   if site in boat.Line.ROUTES[boat.line_id] and walker.global_position.distance_to(boat.gate_world(site))<1.85:return boat.line_id
   if boat.reed and boat.reed.on_ramp(boat,site,walker.global_position):return boat.line_id
 return -1

func at_ferry_gate() -> bool:return nearby_pier()==ferry.line_id

func ferry_menu(selected:="ticket",field_only:=false) -> void:
 walker.walking=false;walker.velocity=Vector3.ZERO;walker.attend(null)
 computer.field_only=field_only;computer.portable=true;computer.open(computer.PASSAGE,0)
 var i:int=computer.items.find_custom(func(row):return row.id==selected)
 if i>=0:computer.select(i)
 get_viewport().disable_3d=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func passage_action(op:String,number:int,site:int,dest:=-1) -> String:
 if crew.bridge.guest:return "Return to your ship before starting a separate trip."
 var w=flight.avionics.world
 if not outside or site!=passage_site():return "The boarding point has changed."
 var current:=ferry
 var old_shore:int=store.shore_berth
 if not store.recall.is_empty():return "Your ship is approaching this landing site."
 if op in ["board","cancel"]:
  var payment_note:String=computer.wallet.ticket_action(op,site,number)
  if payment_note!="":return payment_note
 var deed = Deeds.watch(self,"connection")
 var before:Dictionary=w.snapshot()
 var changed:=false
 match op:
  "buy":
   return computer.wallet.pay("ticket",site,dest)
  "cancel":changed=computer.wallet.cancel_ticket(site)
  "wait":
   if at_ferry_gate() and not w.passage.is_empty() and not w.Line.travelling(w.passage):
    var seconds:int=w.Line.wait_at(site,w.now,ferry.line_id,w.passage.get("plan",""))
    if seconds>0:w.advance(seconds,flight.avionics.sector);changed=true
  "board":
   if w.Trip.on_reed(w.expedition):return expedition_action("board",number)
   changed=at_ferry_gate() and (w.passage.get("phase","") in ["visiting","transfer"] or visit_berth()==flight.berth) and w.Line.board(w,site,number)
  "alight":
   if not w.Line.travelling(w.passage):return "Already ashore."
   var port:int=w.Line.voyage(w.passage).dest
   changed=w.Line.disembark(w)
   if changed and w.Trip.on_reed(w.expedition) and w.Trip.aboard(w.expedition):
    w.Trip.land(w,port,"reed")
    if w.passage.is_empty() and flight.Regions.CONTACTS[port].site!=flight.berth:store.shore_berth=flight.Regions.CONTACTS[port].site
 if not changed:return "Service changed. Check the timetable."
 var sealed:=false
 if op=="board":
  store.shore_berth=-1
  sealed=w.record.Courier.board(w.record.clock_post,w)
 if not deed.save():
  store.shore_berth=old_shore;w.restore(before);return store.error
 if op=="wait":flight.avionics.orbit_time=w.now+w.fraction
 if op=="board":
  board_ferry()
  notify(preload("meridian_watch/afterword.gd").t("taken") if sealed else FerryText.t("Welcome aboard %s · Select for your ticket.")%ferry.Line.NAMES[ferry.line_id])
 elif op=="alight":
  _end_leisure();computer.close();step_onto_pier(current.line_id)
  notify(FerryText.t("Change to %s at Pier %s")%[ferry.Line.NAMES[ferry.line_id],ferry.Line.PIERS[ferry.line_id]] if w.passage.get("phase")=="transfer" else flight.NAMES[visit_berth()])
 if op=="cancel" and w.pending_debit.get("refund",false):return computer.wallet.readout().detail
 return {"cancel":"Ticket refunded.","wait":"Your shuttle is alongside.","board":"","alight":""}[op]

func board_ferry() -> void:
 last_landing_attempt=-1;computer.close();ferry.last_second=-1;ferry.tick(false);_outside(true);ferry.carry_aboard()

func expedition_action(op:String,number:=-1,shown:Dictionary={}) -> String:
 var w=flight.avionics.world
 var site:=passage_site()
 if not store.recall.is_empty():return "Wait for your ship to land."
 if op in ["board","researcher"] and computer.wallet.protected_ticket():return computer.wallet.ticket_hint()
 if op=="field-duty":return w.Trip.Orders.commit(self,shown)
 if op=="dispatch":return rover.dispatch()
 if op=="fighter":return fighter.deploy()
 if op in ["buggy-bay","fighter-bay"] and not outside:
  computer.close()
  if approach_station(op):_interact()
  else:notify("Clear the aisle by the hangar first.")
  return ""
 if op in ["pilot","traverse","load"] and not w.devices.online():return w.devices.HINT
 var deed = Deeds.watch(self,"field")
 var before:Dictionary=w.snapshot()
 var shore:int=store.shore_berth
 var changed:=false
 match op:
  "pad":
   if w.expedition.get("phase")=="out" and w.expedition.has("rover") and flight.mode==flight.Mode.BERTH and flight.berth==flight.lab.SITE:
    var cart:Dictionary=w.expedition.rover
    cart.pad="meadow" if cart.pad=="coast" else "coast";changed=true
  "pilot","researcher","traverse":
   var at_lab:bool=outside or (computer.terminal==site and computer.page in [computer.RESEARCH,computer.BOARD] and walker.seated and not flight.remote_helm)
   if at_lab and site==w.Trip.LAB and (op=="researcher" or (visit_berth()==flight.berth and w.passage.is_empty())):
    changed=w.Trip.start(w,op)
  "wait","board":
   if nearby_pier()!=1 or w.expedition.get("carrier")!="reed":return "Meet Reed at Pier 03."
   if not ((site==w.Trip.LAB and w.expedition.phase=="ready") or (site==w.Trip.ISLAND and w.expedition.phase=="packed")):return "The field team is not ready to leave."
   if op=="wait":
    var seconds:int=w.Trip.wait_for_team(site,w.now)
    if seconds>0:w.advance(seconds,flight.avionics.sector);changed=true
   else:
    changed=w.Trip.embark_reed(w,site,number,flight.Regions.BERTH_CONTACT[flight.berth])
    if changed:store.shore_berth=-1
  "unload":changed=site>=0 and site==flight.Regions.BERTH_CONTACT[flight.berth] and w.Trip.land(w,site,"private")
  "pack":changed=field_camp.at_desk(self) and (not w.expedition.has("rover") or (rover.visible and rover.distance(rover.clearing())<=7)) and w.Trip.pack(w)
  "load":changed=not w.expedition.has("rover") and field_camp.at_desk(self) and flight.berth==visit_berth() and w.Trip.load_return(w)
  "file":changed=site==w.Trip.LAB and w.Trip.file(w)
 if not changed or not computer.save_order(-1,deed):
  store.shore_berth=shore;w.restore(before)
  return store.error if changed else "Check the team, berth and available seats."
 if op in ["traverse","pilot"]:return "Team aboard  ·  Start → Journal"
 if op=="board":board_ferry()
 if op=="wait":flight.avionics.orbit_time=w.now+w.fraction
 return {"pad":"Landing site updated.","researcher":"Meet the field team at Pier 03.","wait":"Reed is alongside.","board":"","unload":"Field team ashore.","pack":"Case sealed for transport.","load":"Researchers and case aboard · Return to Lantern Biostation.","file":"Biostation received the case and paid your grant."}[op]

# The interregional car is parented to the flight, since either shore can
# be culled. Piers belong to the respective sector and retire with the save.
func _open_service(index:int)->void:
 var ends:Array=Ferry.Line.ROUTES[index]
 var origin:int=flight.Regions.CONTACTS[ends[0]].sector
 var target:int=flight.Regions.CONTACTS[ends[1]].sector
 var mount:Node=flight if origin!=target else flight.sector_nodes[origin]
 lines[index]=Ferry.new()
 mount.add_child(lines[index])
 lines[index].build(self,index)

func sync_corridor() -> void:
 var linked:bool=flight.avionics.world.corridor!=""
 var previous:Ferry=lines[Ferry.Line.LINK]
 if linked and not previous:_open_service(Ferry.Line.LINK)
 elif not linked and previous:
  lines[Ferry.Line.LINK]=null
  for stop in previous.stops:stop.queue_free()
  previous.queue_free()

func restore_passage() -> void:
 sync_corridor()
 last_landing_attempt=-1;recall_retry_at=-1;exterior.transform=Transform3D.IDENTITY
 var w=flight.avionics.world
 for boat in lines:
  if not boat:continue
  boat.last_second=-1;boat.roster_leg=-1;boat.tick(false)
 if w.Line.travelling(w.passage):
  _outside(true);ferry.carry_aboard()
 elif w.passage.get("phase","") in ["visiting","transfer"]:
  step_onto_pier(w.Line.arrival_line(w.passage))
 elif store.shore_berth>=0:restore_shore()
 if not store.recall.is_empty():tick_recall()

# A ferry passenger may look up from a different region than their parked ship.
func passenger_sector() -> int:
 var w=flight.avionics.world
 if w.Line.travelling(w.passage):
  var run:Dictionary=w.Line.voyage(w.passage)
  var site:int=run.origin if w.now*2<run.leave+run.arrive else run.dest
  return w.R.CONTACTS[site].sector
 if visit_berth()>=0:return w.R.CONTACTS[w.R.BERTH_CONTACT[visit_berth()]].sector
 return flight.avionics.sector

func show_sector(sector:int,shore:int=-1,aboard:=false) -> void:
 flight.residency.shore=shore
 flight.residency.ferry=ferry if aboard else null
 flight.residency.ferry_region=sector
 flight.enter_region(sector)
 if shore>=0:flight.ensure_place(shore)
 for i in flight.sector_nodes.size():
  flight.sector_nodes[i].visible=i==sector
  flight.sector_nodes[i].process_mode=Node.PROCESS_MODE_INHERIT if i==sector else Node.PROCESS_MODE_DISABLED

func _shore_sky() -> void:
 flight.update_air(flight.to_local(walker.global_position),passenger_sector())

func guide_transfer(from:int) -> void:
 var site:=passage_site()
 var start:=lines[from].gate(site)
 var finish:=ferry.gate(site)
 var along:Vector3=(finish-start).normalized()
 var across:=along.cross(Vector3.UP)
 transfer_guide=Node3D.new();flight.add_child(transfer_guide)
 var label:=Label3D.new();transfer_guide.add_child(label)
 label.text="▼   "+ferry.Line.NAMES[ferry.line_id]+"   /   "+ferry.Line.PIERS[ferry.line_id]
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 label.modulate=Color("a1ffef");label.font_size=30;label.outline_size=8
 label.pixel_size=.01;label.position=finish+Vector3.UP*2.94
 label.no_depth_test=true
 var count:=floori(start.distance_to(finish)/1.5)
 for i in range(1,count):
  var point:=start.lerp(finish,float(i)/count)+Vector3.UP*.043
  for side in [-1,1]:
   art.beam(transfer_guide,point-along*.19+across*.15*side,point,.026,Color("87eadd"),true)
 var back:Vector3=flight.global_basis*(-along)
 walker.yaw=atan2(back.x,back.z);walker.pitch=-.18
 # On arrival from Willow the sign for Pier 02 sits between the camera
 # and the new marker. Frame the walkway beside the pilot just once.
 if from==0 and ferry.line_id==Ferry.Line.LINK:
  walker.yaw+=.245;walker.pitch=-.04;label.pixel_size=.017
 walker.pivot.rotation=Vector3(walker.pitch,walker.yaw,0)

func step_onto_pier(which:=-1) -> void:
 _outside(true)
 if which<0:which=ferry.Line.pier_for(passage_site())
 walker.global_position=lines[which].gate_world(passage_site())+Vector3.UP*0.08
 if flight.avionics.world.passage.get("phase")=="transfer" and which!=ferry.line_id:guide_transfer(which)
 _shore_sky()
 if visit_berth()==flight.berth:studio.set_exit_height(flight.GROUND_Y)
 walker.velocity=Vector3.ZERO;walker.require_neutral=true;walker.reset_physics_interpolation()

func lantern_port() -> bool:
 return outside and flight.mode==flight.Mode.BERTH and visit_berth()==0 and flight.station_rooms.has(0)

func island_trail():
 if not outside or flight.mode!=flight.Mode.BERTH:return null
 if fold_space:return fold_space
 return flight.trails.get(visit_berth())

func _open_walk_menu() -> void:
 if walker.seated:_show_dock();return
 if not outside:
  _open_quick();return
 if ferry.Line.travelling(flight.avionics.world.passage):ferry_menu();return
 if not kit.available():return
 kit.cancel_use()
 if day.ashore() and day.ready() and day.desk.open_map():return
 var map_here:bool=lantern_port() or echoes.on_crown() or island_trail()!=null
 if not map_here:
  if can_recall():ferry_menu("recall");return
  if computer.local_port()<0:
   _pause(true);menu.open_journal();return
 walker.walking=false;walker.velocity=Vector3.ZERO;walker.attend(null)
 computer.portable=true
 if map_here:computer.open(computer.PORT_MAP,0)
 else:computer.open_terminal()
 get_viewport().disable_3d=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _open_quick() -> void:
 _cancel_rack_use()
 if not _on_deck():return
 walker.walking=false;walker.velocity=Vector3.ZERO;walker.attend(null)
 _workshop_status()
 studio.machines.update_in=0.5
 quick.open(self)
 if hull_fit.active:
  # These three destinations belong to the parked cabin only. open()
  # rebuilds the ordinary grid when the captain returns to Wayfarer.
  for id in ["wardrobe","tank","trophies"]:quick.destinations[id].hide()
  if not quick.destinations[quick.last].visible:
   quick.last="pilot";quick.destinations.pilot.grab_focus();quick.focus_on("pilot")
  quick.connect_rows()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _close_quick() -> void:
 if not quick.visible:return
 quick.hide();walker.walking=true
 walker.require_neutral=true
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _workshop_status() -> void:
 if hull_fit.active:hull_fit.quarters.workshop.sync()
 else:studio.machines.workshop_status(fabricator)

func _visit(id:String) -> void:
 if not quick.visible:return
 _close_quick()
 if not _on_deck():return
 if crew.bridge.guest:
  if id=="pilot":crew.bridge.return_home("Back on your ship");return
  if id=="computer" or id=="switchboard":
   var i=int(id=="switchboard")
   if crew.seats.size()<=i:return
   var arrival=crew.seats[i].to_global(Vector3(0,0,1.16))
   if walker.can_stand(arrival):
    walker.position=arrival;walker.stop_maneuvers();walker.reset_physics_interpolation()
    crew.take(i+1)
   else:notify("The approach to this console is blocked")
   return
  if id=="cargo":id="fighter-bay"
 if id=="decorate":_edit(true);return
 if approach_station(id):_interact(id=="pilot")

func exit_ready() -> bool:
 if crew.bridge.guest:return crew.bridge.docked and not outside and not riding
 if hull_fit.active:
  return not outside and not riding and (eva.in_space() or hull_fit.docked(self)) and hull_fit.quarters.boarding.lifts.can_depart()
 return not outside and not riding and (eva.in_space() or (flight.mode==flight.Mode.BERTH and visit_berth()==flight.berth)) and is_equal_approx(studio.exit_lift.position.y,Art.LOWER_Y)

func approach_station(id:String) -> bool:
 if hull_fit.active:return hull_fit.approach(self,id)
 if lift_passage.active:
  notify(DeckText.t(lift_passage.WAIT));return false
 var goal:Vector3
 match id:
  "tank":goal=studio.aquarium.to_global(Vector3(0,0,0.95))
  "dock_lift":
   if not exit_ready():return false
   goal=studio.exit_lift.position
  "splitter":goal=studio.service.targets[id]+studio.machines.panels["fuel-loop"].basis.z*.54
  "buggy-bay","fighter-bay":goal=studio.service.targets[id]+Vector3.BACK*.48
  "cargo":goal=studio.service.cargo.to_global(Vector3(0,0,1.08))
  "shield-core","shift-core","port-drive","starboard-drive","switchboard","fuel-loop":goal=studio.service.targets[id]+studio.machines.panels[id].basis.z*0.54
  "pilot":goal=Walker.PILOT_ORIGIN+Vector3.BACK
  "computer","radio-scanner":goal=STATION_TARGETS[id]+Vector3.BACK*.94
  "workbench":goal=studio.printer.to_global(Vector3.BACK*1.04)
  "refinery":goal=studio.refinery.to_global(Vector3.BACK*1.04)
  "galley":goal=Art.galley_frame*(Vector3.BACK*1.33)
  "wardrobe","trophies":goal=STATION_TARGETS[id]
  _:return false
 var floor_y:float=Art.LOWER_Y if id=="dock_lift" or studio.service.targets.has(id) else 0.0
 goal.y=floor_y+0.08
 # Start on the aisle-facing side. Check the capsule and actual deck underfoot
 # before committing, including furniture placed since the last visit.
 var original:=walker.position
 for radius in [0.0,1.05,0.78,1.28]:
  for side in (1 if radius==0 else 12):
   var at:Vector3=goal+Vector3(sin(side*PI/6),0,cos(side*PI/6))*radius
   if not walker.safe_deck(at):continue
   walker.position=at
   if _station()==id:
    if absf(original.y-floor_y)>1.0:studio.lift.position.y=floor_y
    var facing:=at+Vector3.BACK
    if studio.service.targets.has(id):facing=studio.service.targets[id]
    elif id=="tank":facing=studio.aquarium.global_position
    elif id!="dock_lift":facing=STATION_TARGETS[id]
    walker.yaw=atan2(at.x-facing.x,at.z-facing.z);walker.pitch=-0.18
    walker.visual.rotation.y=walker.yaw+PI
    walker.reset_physics_interpolation();return true
 walker.position=original;notify("No clear approach to this station.");return false

func dye_online() -> bool:
 return flight.avionics.world.devices.online("wardrobe")

func can_try_pigment(color_id:String) -> bool:
 return dye_online() and has_pigment(color_id)

func has_pigment(color_id:String) -> bool:
 var stock:Dictionary=avatar_client.inventory
 return sample_player()!="" and stock.get("colors",{}).has(color_id) and stock.has("dye_block") and (avatar_client.units("pigment",color_id)>0 or color_id in stock.dye_block)

func try_pigment(color_id:String) -> void:
 if paused or avatar_client.busy or not can_try_pigment(color_id):return
 if not (computer.visible or fabricator.visible) or not approach_station("wardrobe"):return
 computer.return_to_computer=false
 computer.close();fabricator.close()
 fitting.enter()
 dye.open(color_id)

func _open_colours() -> void:
 if not dye_online():notify(flight.avionics.world.devices.hint("wardrobe"));return
 if avatar_client.garments.is_empty():return
 if not fitting.returning:
  dye.open();Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _pause(value:bool) -> void:
 if not value and paused and menu.page=="root" and save_problem.visible and day.opening.Recovery.missing(self):
  save_problem.hide();discard_exit.hide()
  menu.build(day.opening.Recovery.ROUTE)
  return
 if not value and paused and day.opening.fitting():
  if day.desk.kind=="appearance":
   day.desk.dressing.depart(day.desk)
   return
  if menu.page=="root" and save_problem.visible:
   # Continue must return to the choice before the walker can move.
   if day.desk.open("appearance"):
    save_problem.hide();discard_exit.hide()
   return
 if value:
  day.desk.stand()
  speech.interrupt()
  specialist.end(self)
  _cancel_rack_use()
  if frontier.active:frontier.descent.abort_pointer()
  if lifeline.available():fishing.panel.abort_contacts()
  instruments.panel_tap.clear()
  if instruments.page in ["Local","Chart"]:instruments.chart.release_pointer()
  if companion.is_inside_tree():companion.quiet()
 if paused==value:return
 paused=value
 day.trial.pause(paused or suspended_for_focus)
 if paused and day.trial.has_pending() and not suspended_for_focus:
  day.trial.retry()
 if paused:
  # Photo mode can cross decks while the regular visibility pass is paused.
  _service_visible(true);_salon_visible(true)
 if value:
  prompts.clear_world();eva.ready_tool=false;eva.neutral=true
  study.suspend();weapons.suspend()
  contact_ring.reset();foot.reset();kit.cancel_use()
  if desktop_input:desktop_input.mouse_delta=Vector2.ZERO
  saved_mouse=Input.mouse_mode;saved_focus=get_viewport().gui_get_focus_owner()
  stand_timer=-1;modifier=false;instruments.y_down=false
  saved_3d_disabled=get_viewport().disable_3d;get_viewport().disable_3d=false
  game_hud.hide();menu.show();menu.return_index=0
  Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  get_tree().paused=true;menu.build("root")
 else:
  if menu.page=="campus":day.desk.dismiss()
  if menu.page=="inventory":menu.pockets.close()
  if menu.page=="journal":menu.journal.close()
  if menu.page=="wiki":menu.wiki.hide()
  if menu.page=="course":menu.close_course(false)
  if menu.page=="photo":menu.photo.leave(self)
  menu.page="";menu.hide();save_problem.hide();discard_exit.hide()
  get_viewport().disable_3d=saved_3d_disabled
  game_hud.show();get_tree().paused=suspended_for_focus
  walker.require_neutral=true;wait_neutral=true
  Input.mouse_mode=saved_mouse
  if is_instance_valid(saved_focus) and saved_focus.is_visible_in_tree():saved_focus.grab_focus()
  saved_focus=null

func _open_galley(field:bool) -> void:
 walker.walking=false;walker.attend(null);galley.open(field)
 get_viewport().disable_3d=true

func _apply_meal(order:Dictionary,reply:Dictionary) -> bool:
 if profile=="" or order.get("pilot")!=profile or avatar_client.profile_id!=profile or not store.writable:return false
 if store.last_meal==order.args.operation_id:return true
 var effects:Variant=reply.get("effects")
 if not effects is Dictionary or effects.is_empty():return false
 for pool in effects:
  if pool not in ["health","energy","mana","shield"] or not Store.finite_number(effects[pool]) or effects[pool]<=0:return false
 var before:=walker.suit_state()
 var previous:String=store.last_meal
 for pool in effects:walker.vitals.restore(pool,effects[pool])
 store.last_meal=order.args.operation_id
 if store.save(rows):return true
 store.last_meal=previous;store.suit=before
 for pool in before:walker.vitals.set(pool,before[pool])
 walker.vitals.changed.emit()
 return false

func _fit_dock() -> void:
 dock.scale=computer.sheet.scale;dock.position=computer.sheet.position

func _show_dock(preferred:="services") -> void:
 if walker.helm_transfer.active:return
 if not walker.seated or fighter.active or flight.remote_helm or computer.freight_port()<0:return
 instruments.clear();_reset_helm_input()
 dock.present(computer,false,preferred);_fit_dock()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _dock_action(key:String) -> void:
 dock.hide();_reset_helm_input()
 if key in ["services","bazaar","repair","freight"]:
  return_to_dock=true;walker.walking=false
  computer.open_terminal();get_viewport().disable_3d=true
  if key=="freight":
   computer.freight.handover(dock.shipment)
  elif key!="services":computer.open_service(key)
  return
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 if key.begins_with("socket/"):
  var id:=key.trim_prefix("socket/")
  if dock.inspection and dock.inspection.valid(self) and id in flight.avionics.world.devices.missing_power():
   if _leave_pilot(true) and approach_station(id):
    notify(DeckText.shortfall(self,id))
  return
 if key=="launch":_pilot_interact()
 elif key=="exit":
  if not exit_ready():_show_dock("exit");dock.note="Waiting for boarding lift";return
  if _leave_pilot(true) and approach_station("dock_lift"):_interact()

func _close_fabricator() -> void:
 if computer.return_to_computer and not profile.is_empty() and computer.memory_owner==profile:
  computer.reopen_workstation()
  return
 walker.require_neutral=true
 get_viewport().disable_3d=false
 walker.walking=not paused
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
 if return_to_dock:
  return_to_dock=false
  if not paused:_show_dock()

func _reset_helm_input() -> void:
 boarding_keys=false
 contact_ring.reset()
 if desktop_input:desktop_input.mouse_delta=Vector2.ZERO
 modifier=false;stand_timer=-1;trigger_thrust=false;stabilizing=false
 wait_neutral=not Input.get_vector("pilot_left","pilot_right","pilot_down","pilot_up",0.18).is_zero_approx() or not Input.get_vector("look_left","look_right","look_down","look_up",0.18).is_zero_approx() or Input.is_action_pressed("pilot_thrust") or Input.is_action_pressed("pilot_fire")
 if not flight.autopilot.active():flight.throttle=0

func _pilot_interact() -> void:
 if walker.helm_transfer.active:return
 if flight.expedition.away():flight.expedition.operate(flight);return
 if flight.remote_helm:
  var shared=computer.captain_freight
  shared.transit.following=false
  shared.next_poll=0
  notify("Requesting helm")
  return
 if flight.mode==flight.Mode.BERTH:
  var missing:Array=flight.avionics.world.devices.missing_power()
  if walker.seated and not missing.is_empty() and not crew.bridge.guest:
   instruments.clear();_reset_helm_input()
   dock.preflight(computer,missing);_fit_dock()
   Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
   sound.cue("relay",-10.);return
  store.systems=flight.avionics.snapshot()
  if not store.save(rows):notify(store.error)
 stabilizing=false
 # A dedicated course hint can accept just that course. A landing always
 # keeps its normal selector and the actual pilot's preferred mode.
 if day.trial.operate():return
 # The same physical helm action opens the approach selector for touch,
 # keyboard and gamepad. Radio permission never confirms a manoeuvre.
 if flight.landing.offer(flight):
  instruments.open("Landing");return
 flight.guidance.operate(flight)

func _free_look() -> bool:
 if speech.is_inside_tree() and speech.visible:return false
 if dock.visible or computer.visible or fabricator.visible or galley.visible or not cabin_ready or paused or suspended_for_focus or transit_locked:return false
 if eva.active:return eva.phase==eva.Phase.SPACE
 if fighter.active or crew.panel.camera_view:return true
 if fitting.active or picture_picker.visible or rover.driving or survey.visible:return false
 if garden.active or mine.active or fishing.phase!=fishing.Phase.AWAY:return false
 return walker.walking and not walker.stationary and instruments.page==""

func _capture_gameplay() -> void:
 if DisplayServer.get_name()!="headless" and get_window().has_focus() and _free_look():
  get_viewport().gui_release_focus()
  Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _input(event:InputEvent) -> void:
 if not is_instance_valid(walker) or paused or suspended_for_focus:return
 if speech.visible:
  speech.handle(event);get_viewport().set_input_as_handled();return
 if day.handle(event):
  get_viewport().set_input_as_handled();return
 if lantern_visit and lantern_visit.handle(self,event):
  get_viewport().set_input_as_handled();return
 if companion.panel.visible:
  if companion.panel.handle(event):get_viewport().set_input_as_handled()
  return
 if (lift_passage.active or hull_fit.moving) and not event.is_action("pause_ship"):
  if event.is_action_pressed("cancel_ship"):
   if hull_fit.moving:hull_fit.quarters.boarding.lifts.cancel()
   else:lift_passage.cancel()
   get_viewport().set_input_as_handled();return
  if riding:get_viewport().set_input_as_handled();return
 if walker.helm_transfer.active and not event.is_action("pause_ship"):
  if event.is_action_pressed("cancel_ship"):walker.helm_transfer.cancel()
  get_viewport().set_input_as_handled();return
 if module_hold!="" and not pointer_hold and (event.is_action_released("interact") or event.is_action_released("field_interact")):
  _release_reader()
  get_viewport().set_input_as_handled();return
 if frontier.active:
  if not event.is_action("pause_ship"):
   frontier.input(event);get_viewport().set_input_as_handled()
  return
 if harbour.active:
  if not event.is_action("pause_ship"):
   harbour.input(event);get_viewport().set_input_as_handled()
  return
 if flight.market and flight.market.modal:
  if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_ship"):
   flight.market.desk.cancel();get_viewport().set_input_as_handled()
  return
 if computer.visible:return
 if crew.seat and not event.is_action("pause_ship"):
  crew.panel.handle(event);get_viewport().set_input_as_handled();return
 if dock.visible:
  if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag or event.is_action("pause_ship"):return
  if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A:
   if event.pressed:stand_timer=0
   elif stand_timer>=0:_dock_action("back")
  else:dock.handle(event)
  get_viewport().set_input_as_handled();return
 if prompts.pointer(event):
  get_viewport().set_input_as_handled();return
 if eva.active:
  if not event.is_action("pause_ship"):
   eva.input(event);get_viewport().set_input_as_handled()
  return
 if bay.actor==fighter and not event.is_action("pause_ship"):
  fighter.input(event);get_viewport().set_input_as_handled();return
 if contact_ring.route(event):get_viewport().set_input_as_handled();return
 if fighter.active:
  if not event.is_action("pause_ship"):
   fighter.input(event);get_viewport().set_input_as_handled()
  return
 if not walker.seated:
  if foot.wheel and foot.owner_key==-1 and foot.route(event):get_viewport().set_input_as_handled();return
  if study.handle(event) or weapons.handle(event):get_viewport().set_input_as_handled();return
  if kit.badge_press(event):get_viewport().set_input_as_handled();return
 if walker.seated and flight.expedition.away() and instruments.page=="":
  var key:=-1
  if event is InputEventJoypadButton:key=desktop_input.logical(3,event.button_index) if desktop_input else event.button_index
  if (key==JOY_BUTTON_X and event.is_pressed()) or (desktop_input and event.is_action_pressed("helm_target")) or (not desktop_input and event.is_action_pressed("pick_item")):
   flight.expedition.aim(flight);get_viewport().set_input_as_handled();return
  if key==JOY_BUTTON_Y or (desktop_input and (event.is_action("helm_deploy") or event.is_action("helm_lock") or event.is_action("helm_group"))):
   get_viewport().set_input_as_handled();return
 if desktop_input and walker.seated:
  if desktop_input.helm(self,event):get_viewport().set_input_as_handled();return
 if (event is InputEventMouseMotion or event is InputEventMouseButton) and event.device!=InputEvent.DEVICE_ID_EMULATION and _free_look():
  if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and event is InputEventMouseMotion:
   walker.mouse_look(event.screen_relative);get_viewport().set_input_as_handled();return
  if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
   # Allow the visible cargo cue to receive the click before recapturing.
   if prompts.station in ["cargo","cargo-slot"] and prompts.bubble.is_visible_in_tree() and prompts.bubble.get_global_rect().has_point(event.position):return
   _capture_gameplay();get_viewport().set_input_as_handled();return
 if rover.driving:
  if bay.actor==rover and not event.is_action("pause_ship"):
   if event.is_action_pressed("field_interact"):bay.skip=true
   get_viewport().set_input_as_handled();return
  if event.is_action_pressed("field_swap") and rover.touring():rover.recover();get_viewport().set_input_as_handled()
  elif event.is_action_pressed("field_interact"):rover.interact();get_viewport().set_input_as_handled()
  elif not event.is_action("pause_ship") and not event.is_action("cancel_ship"):get_viewport().set_input_as_handled()
  return
 if picture_picker.visible:
  if event is InputEventJoypadButton or event is InputEventJoypadMotion:
   picture_picker.push_input(event,true);get_viewport().set_input_as_handled()
  return
 if galley.visible and not event.is_action("pause_ship"):
  galley.control(event);get_viewport().set_input_as_handled();return
 # Keep a keyboard or mouse gesture in its own activity, even when a field
 # tool shares the key. The aquarium has real buttons, so let its GUI go first.
 if mine.active or garden.active or fishing.phase!=fishing.Phase.AWAY:
  if fishing.phase==fishing.Phase.AQUARIUM or event.is_action("pause_ship"):return
  if mine.active:mine.control(event)
  elif garden.active:garden.control(event)
  else:fishing.control(event)
  get_viewport().set_input_as_handled();return
 if quick.visible:
  if event.is_action_pressed("cancel_ship") or event.is_action_pressed("quick_ship"):_close_quick()
  elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
   var tile:=get_viewport().gui_get_focus_owner()
   if (tile in quick.tiles or tile==quick.exit_tile or tile==quick.receiver or tile==quick.splitter) and not tile.disabled and tile.is_visible_in_tree():tile.pressed.emit()
  elif event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A:pass
  else:return
  get_viewport().set_input_as_handled();return
 if not walker.seated:
  if ferry.Line.travelling(flight.avionics.world.passage) and not computer.visible:
   if event.is_action_pressed("quick_ship"):ferry_menu();get_viewport().set_input_as_handled();return
   if event.is_action_pressed("field_interact") or event.is_action_pressed("interact"):
    if is_instance_valid(leisure):_end_leisure()
    else:_use_nearby()
    get_viewport().set_input_as_handled();return
  if event.is_action_pressed("personal_inventory") and not foot.wheel and not editing and _free_look():
   _pause(true);menu.open_bag(true);get_viewport().set_input_as_handled();return
  if foot.route(event):get_viewport().set_input_as_handled();return
  if kit.input_event(event):get_viewport().set_input_as_handled();return
  if event.is_action_pressed("field_rations") and not transit_locked and walker.can_explore() and walker.is_on_floor():
   _open_galley(true);get_viewport().set_input_as_handled();return
  if event.is_action_pressed("quick_ship") and (_on_deck() or kit.available()):
   if not (event is InputEventJoypadButton and Input.is_joy_button_pressed(event.device,JOY_BUTTON_LEFT_SHOULDER)):_open_walk_menu()
   get_viewport().set_input_as_handled()
  return
 if instruments.page=="" and event.is_action_pressed("quick_ship") and computer.freight_port()>=0 and not flight.remote_helm:
  _show_dock();get_viewport().set_input_as_handled();return
 if event is InputEventKey:
  if event.is_action_pressed("ui_accept") and instruments.page=="":
   _pilot_interact();get_viewport().set_input_as_handled();return
  if event.is_action_pressed("quick_ship") and instruments.page=="":
   if event.shift_pressed:flight.avionics.jump()
   else:flight.avionics.toggle_cruise()
   get_viewport().set_input_as_handled();return
  if instruments.event(event):get_viewport().set_input_as_handled()
  return
 if not event is InputEventJoypadButton:return
 var key:int=event.button_index
 if desktop_input and instruments.page=="":key=desktop_input.logical(3,key)
 if key==JOY_BUTTON_A:
  if event.pressed and instruments.page!="":
   stand_timer=-1;instruments.back()
  elif event.pressed:stand_timer=0
  elif stand_timer>=0:
   stand_timer=-1
   if instruments.page!="":instruments.back()
   elif flight.mode==flight.Mode.FLYING:
    stabilizing=true;flight.throttle=0;flight.avionics.say("Stabilizing")
 elif instruments.page!="":
  modifier=false
  instruments.event(event)
 elif key==JOY_BUTTON_LEFT_SHOULDER:
  modifier=event.pressed
 elif event.pressed:
  match key:
   JOY_BUTTON_B:
    if modifier:flight.avionics.intercept()
    else:_pilot_interact()
   JOY_BUTTON_Y:
    if modifier:flight.avionics.cycle_group()
    else:flight.avionics.hardpoints()
   JOY_BUTTON_X:
    if modifier:flight.avionics.acquire()
    else:flight.avionics.nose_contact()
   JOY_BUTTON_BACK:
    if modifier:flight.avionics.jump()
    else:flight.avionics.toggle_cruise()
   JOY_BUTTON_LEFT_STICK:flight.avionics.boost_drive()
   JOY_BUTTON_RIGHT_STICK:instruments.open("Scope")
   JOY_BUTTON_DPAD_LEFT:instruments.open("Contacts")
   JOY_BUTTON_DPAD_RIGHT:instruments.open("Ship")
   JOY_BUTTON_DPAD_UP:instruments.open("Chart")
   JOY_BUTTON_DPAD_DOWN:instruments.open("Power")
 get_viewport().set_input_as_handled()

func _unhandled_input(event:InputEvent) -> void:
 if speech.visible or companion.panel.visible:return
 if harbour.active or frontier.active:return
 if flight.market and flight.market.modal:return
 if picture_picker.visible:return
 if not paused and fishing.phase==fishing.Phase.AQUARIUM:
  fishing.control(event);get_viewport().set_input_as_handled();return
 if event.is_action_pressed("cancel_ship"):
  if paused:_pause(false)
  elif is_instance_valid(leisure):_end_leisure()
  elif fitting.active:fitting.leave()
  elif walker.seated:_leave_pilot()
  elif editing:_edit(false)
  elif event is InputEventKey:_pause(true)
  get_viewport().set_input_as_handled();return
 if paused or riding:return
 if fitting.active:
  if dye.visible or parts.visible or avatar_client.looks_supported:return
  if event.is_action_pressed("decorate"):cards.open_parts()
  elif event.is_action_pressed("pick_item"):
   _open_colours()
  elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):cards.activate()
  elif event.is_action_pressed("next_item") or event.is_action_pressed("ui_down",true):cards.move(1)
  elif event.is_action_pressed("previous_item") or event.is_action_pressed("ui_up",true):cards.move(-1)
  get_viewport().set_input_as_handled();return
 if walker.seated:
  if event.is_action_pressed("interact"):
   if flight.mode==flight.Mode.FLYING and flight.avionics.deployed:flight.avionics.fire()
   else:_pilot_interact()
   get_viewport().set_input_as_handled()
  return
 if quick.visible:return
 if is_instance_valid(leisure):
  if event.is_action_pressed("interact") or event.is_action_pressed("field_interact"):
   _end_leisure();get_viewport().set_input_as_handled()
  return
 if event.is_action_pressed("decorate"):_edit(not editing)
 elif editing and event.is_action_pressed("undo_place"):_undo()
 elif editing:
  if event.is_action_pressed("next_item"):_cycle(1)
  elif event.is_action_pressed("previous_item"):_cycle(-1)
  elif event.is_action_pressed("rotate_left"):angle=wrapf(angle+PI/12,-PI,PI)
  elif event.is_action_pressed("rotate_right"):angle=wrapf(angle-PI/12,-PI,PI)
  elif event.is_action_pressed("ui_up") and _picture_item():_choose_picture()
  elif event.is_action_pressed("remove_piece"):_remove()
  elif event.is_action_pressed("confirm_place"):_place()
  elif event.is_action_pressed("pick_item"):_pick()
  elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:_place()
 elif event.is_action_pressed("interact"):_use_nearby()

func _service_visible(open:bool) -> void:
 if hull_fit.active:return
 if service_meshes.visible==open:return
 service_meshes.visible=open
 art.trim.reveal(art.trim.lower,open)
 # No light leaking through the sealed floor onto the pilot and upholstery.
 for lamp in studio.service_lights:lamp.visible=open

# Cull the upper room only if the whole open lift aperture misses a
# frustum plane. Include the shaft lip and margin for camera interpolation.
func _shaft_in_view(camera:Camera3D) -> bool:
 var center:=Vector3(Art.LIFT.x,-.07,Art.LIFT.y)
 for plane:Plane in camera.get_frustum():
  # Support of a shallow cylinder along this plane normal. A bounding sphere
  # extended almost a metre through the ceiling even on a level sightline.
  var n:=plane.normal
  var reach:=Art.SHAFT_RADIUS*Vector2(n.x,n.z).length()+.07*absf(n.y)
  if plane.distance_to(center)>reach+.10:return false
 return true

func _salon_visible(open:bool) -> void:
 if hull_fit.active:return
 if walker.camera.get_cull_mask_value(1)!=open:walker.camera.set_cull_mask_value(1,open)
 if salon_meshes.visible==open:return
 salon_meshes.visible=open
 art.trim.reveal(art.trim.upper,open)
 if not open:art.field_lamp.hide()
 cabin.get_node("HullRoof").visible=open
 for light in salon_lights:light.visible=open

func _deck_visibility() -> void:
 if hull_fit.active:return
 var camera:=walker.camera
 var below:bool=camera.global_position.y<-.18
 var open:bool=studio.lift.position.y<-.01
 _service_visible(paused or open or bay.cabin or camera.global_position.y<=.05 or walker.position.y<-.05 or studio.machines.watching_splitter())
 var sealed:bool=below and not viewing_exterior and not paused and camera.current and (not open or not _shaft_in_view(camera))
 _salon_visible(not sealed)

func _process(delta:float) -> void:
 if not is_instance_valid(walker):return
 if not hull_fit.active:specialist.step(self,delta)
 var technical:bool=not computer.desk.themed if computer.visible else walker.seated and not dock.visible
 prompts.instrument(fighter.active or rover.driving or eva.active or technical)
 if speech.visible:
  station_key.hide();suit_hud.hide();status.hide();dot.hide()
  prompts.clear_world();prompts.actions([])
  if harbour.active or frontier.active:return
 exterior.set_helm_occupied(walker.seated and not flight.remote_helm and not fighter.active)
 if frontier.active:
  if not paused:frontier.present()
  return
 if harbour.active:
  if not paused:harbour.present()
  return
 _deck_visibility()
 if lantern_visit and lantern_visit.optics.active:
  prompts.clear_world();prompts.actions([]);station_key.hide();suit_hud.hide();status.hide();dot.hide();return
 computer.captain_freight.observe()
 if not flight.traffic.is_processing() and flight.traffic.has_local_flights():flight.traffic.set_process(true)
 if flight.market and flight.market.modal:
  suit_hud.hide();station_key.hide();status.hide();dot.hide();return
 suit_hud.visible=not (fighter.active or rover.driving or paused or transit_locked or computer.visible or fabricator.visible or galley.visible or companion.panel.visible) and (walker.can_explore() or walker.resting_in_bed)
 if suit_hud.visible:suit_hud.sync(delta,not prompts.strip.visible)
 var services_here:bool=walker.seated and not flight.remote_helm and not dock.visible and not computer.visible and not fighter.active and instruments.page=="" and computer.freight_port()>=0
 station_key.visible=services_here or _on_deck() or kit.available() or (ferry.Line.travelling(flight.avionics.world.passage) and not computer.visible)
 if station_key.visible:
  station_key.text=FerryText.t("Local services") if services_here else FerryText.t("Ticket") if ferry.Line.travelling(flight.avionics.world.passage) else DeckText.t("Port map") if lantern_port() else DeckText.t("Axis map") if fold_space else DeckText.t("Deck map") if island_trail() is Machine else DeckText.t("Island map") if echoes.on_crown() or island_trail() else (DeckText.t("Stations") if not outside else DeckText.t("Call ship") if can_recall() else FerryText.t("Local services") if computer.local_port()>=0 else DeckText.L.t("Journal","notebook"))
 instruments.canopy.stand_fraction=clampf(stand_timer/STAND_HOLD,0,1)
 if dock.visible and dock.inspection and (not dock.inspection.valid(self) or not dock.inspection.matches(dock)):
  dock.hide();_capture_gameplay()
 if dock.visible and (not walker.seated or flight.remote_helm or fighter.active or dock.berth!=computer.freight_port()):
  dock.hide();_capture_gameplay()
 instruments.tick(delta,walker.seated and not walker.helm_transfer.active and not paused and not fighter.active and not dock.visible and not computer.visible)
 if not paused:
  flight.coast.animate(delta)
  motes.update_view(self,delta)
  var sky:=art.sky_environment.sky.sky_material as ShaderMaterial
  sky.set_shader_parameter("field_time",flight.coast.clock)
  if flight.cloud_sheet.visible:flight.cloud_ink.set_shader_parameter("field_time",flight.coast.clock)
  art.field_streams.ink.set_shader_parameter("field_time",flight.coast.clock)
  _field_reflections()
  if not walker.seated and not fighter.active and flight.mode==flight.Mode.BERTH:flight.avionics.update_traffic(delta)
  var local_world=flight.avionics.world
  if local_world.siskin.dirty:preload("siskin/notebook.gd").checkpoint(self)
  elif local_world.workshop.dirty:preload("siskin/notebook.gd").checkpoint(self,true)
  if local_world.courier_notice and not crew.bridge.guest:
   local_world.courier_notice=false
   var mail:=orchard.T.t(self,"Sella · We made it! Nila is planting both trees by the canal.")
   if not store.save(rows):mail+=" · Could not save"
   if computer.visible:
    if computer.page in [computer.LOGBOOK,computer.THROUGH]:computer.refresh()
    computer.notice.text=mail
   else:notify(mail)
 # Keep the physical readouts and sound in sync while a workshop panel is open.
 if not paused and not viewing_exterior and not outside:
  studio.machines.update_in-=delta
  if studio.machines.update_in<=0.0:
   studio.machines.update_in=0.5
   _workshop_status()
 if quick.visible or galley.visible or companion.panel.visible or speech.visible:
  if speech.visible:station_key.hide();suit_hud.hide()
  prompts.clear_world();prompts.actions([]);status.hide();dot.hide();return
 if eva.active and not paused:
  station_key.hide();dot.hide();status.hide();eva.present();return
 if fighter.active and not paused:
  station_key.hide();dot.hide();fighter.present();return
 if rover.driving and not paused:
  if bay.actor==rover:
   prompts.clear_world();prompts.actions(bay.actions());status.hide();dot.hide();return
  var controls:=[["field_use","Drive"],["field_aim","Reverse"],["field_interact",rover.prompt()]]
  if rover.touring() and rover.distance(rover.garage())>5.:controls.append(["field_swap","Recover"])
  prompts.clear_world();prompts.actions(controls)
  status.hide();dot.hide();return
 if crew.seat:
  prompts.clear_world();prompts.actions([]);status.hide();dot.hide();return
 if is_instance_valid(leisure):
  prompts.show_rest(walker,leisure,outside)
  status.hide();dot.hide();return
 if survey.visible:
  prompts.clear_world();prompts.actions([]);status.hide();dot.hide();return
 if dock.visible:
  prompts.clear_world();prompts.actions(dock.hints());status.hide();dot.hide();return
 if computer.visible:
  computer.update_dispatch()
  prompts.clear_world();computer.show_hints();status.hide();dot.hide();return
 if fabricator.visible:
  prompts.clear_world();prompts.actions(fabricator.action_hints());status.hide();dot.hide();return
 if not paused:
  if not viewing_exterior and hull_fit.active:
   hull_fit.quarters.workshop.animate(delta)
  elif not viewing_exterior:
   studio.animate(delta)
   studio.machines.animate(delta,flight.avionics,exterior)
  fitting.update(delta)
 garden.tick()
 if not paused:
  mine.tick(delta)
 if garden.active or mine.active:
  var activity_hints:Array=mine.hints() if mine.active else garden.hints()
  prompts.clear_world();prompts.actions([] if paused else activity_hints);status.hide();dot.hide();return
 if fishing.phase!=fishing.Phase.AWAY:
  fishing.tick(delta);prompts.clear_world();prompts.actions([] if paused else fishing.hints());status.hide();dot.hide();return
 if foot.wheel:
  prompts.clear_world();prompts.actions([]);station_key.hide();dot.hide();status.hide();return
 if walker.helm_transfer.active:
  prompts.clear_world();prompts.actions([]);station_key.hide();dot.hide();status.hide();return
 if walker.seated and not paused:
  walker.attend(null);message_time=maxf(0.0,message_time-delta)
  prompts.clear_world();prompts.actions([]);instruments.update_legend(modifier);dot.hide();status.hide()
  if instruments.legend.visible and not prompts.touch:station_key.hide()
  return
 var station = _station()
 # Keep the incoming kiosk usable without obscuring the onward sign.
 if station=="ferry_pier" and is_instance_valid(transfer_guide) and not at_ferry_gate():station=""
 var target=_station_target(station)
 var watching:bool=outside and kit.visible and kit.slot==1 and (kit.animal_focus!=null or (kit.held and island_trail() is Dig))
 var gaze=kit.animal_focus if watching else target
 walker.attend(null if paused or editing or fitting.active or riding or walker.seated else gaze)
 message_time=max(0.0,message_time-delta)
 var exploring:bool=not (paused or editing or fitting.active or riding or walker.seated)
 var tool_prompt:bool=exploring and kit.visible and kit.present_action(station)
 if exploring and not tool_prompt and target!=null and (not watching or station=="hare_catch"):
  var caption:String=STATION_ACTIONS.get(station,"Sit down")
  if station=="rift_watch":caption=echoes.watch.caption()
  if station.begins_with("ferry_"):caption=FerryText.t(caption)
  if station=="field_desk":caption=FerryText.L.t("Expedition desk","expedition-duty")
  elif station=="field_office":caption=FerryText.L.t(caption,"services-paper")
  if station.begins_with(study.PREFIX):caption=study.caption(station)
  elif station.begins_with(day.PREFIX):caption=day.caption(station)
  elif station.begins_with(search_scene.PREFIX):caption=search_scene.caption(station)
  elif station==supper.STOP:caption=supper.caption()
  elif station==companion.Port:caption=companion.caption()
  elif not outside:caption=DeckText.interact(station,caption)
  elif station=="stock_clerk":caption=training.trip.payday.t("Talk to %s")%training.trip.payday.name_for(passage_site())
  elif station in ["loading_bay","biologist"]:caption=training.trip.payday.t(caption)
  if station in ["cargo","cargo-slot"]:
   var slots=flight.avionics.world.devices
   caption=DeckText.t("Open cargo")
   if not slots.online():
    caption=DeckText.t(slots.blocked(self))
    if caption=="":caption=DeckText.t("Fit compression module")
   elif station=="cargo-slot" and not crew.bridge.guest:
    var reason:String=slots.blocked(self)
    caption+="  ·  "+DeckText.t("Hold to remove module" if reason=="" else reason)
  if station.begins_with("orchard/"):caption=orchard.T.t(self,orchard.ACTIONS[station.get_slice("/",1)])
  elif station.begins_with("fruit/"):caption=harvest.caption(self,station)
  elif station=="boardwalk":caption=flight.market.caption()
  elif station=="fold_in":caption="Enter gravity vault"
  elif station.begins_with("axis/"):caption=fold_space.caption(station.get_slice("/",1).to_int())
  elif station.begins_with("machine/"):
   var machine:=island_trail() as Machine
   caption=machine.caption(machine.point(station))
  if flight.lodge and station in flight.lodge.counters:caption=flight.lodge.caption(station)
  if flight.research and station in flight.research.counters:caption=flight.research.caption(station)
  if flight.council and station in flight.council.counters:caption=flight.council.caption(station)
  if flight.atoll and flight.atoll.handles(station):caption=flight.atoll.caption(station)
  if flight.ranch and station in flight.ranch.ACTIONS:caption=flight.ranch.caption(station)
  elif station in ["pit_lift","rim_lift","ore_exchange"]:caption=flight.kiln.caption(station,walker.global_position)
  elif station=="foundry":caption="Recycle hull scrap"
  elif station=="workroom":
   var shop=flight.avionics.world.company
   caption=shop.MARKS[shop.book.mark] if shop.book.get("home",-1)==passage_site() else preload("workrooms/desk.gd").t("Wharf workshop")
  elif station=="fruit_exchange":caption="Fruit & herbs · Local cargo"
  elif station=="catch_exchange":caption="Chilled catch · Local cargo"
  elif station=="island_depot" and passage_site()==flight.Regions.BAZAAR_CONTACT and computer.bazaar_installed():caption="Bazaar & local services"
  elif station=="island_depot" and visit_berth()!=flight.berth:caption="Local services · Recall ship"
  elif station=="island_depot" and flight.avionics.world.districts.has(passage_site()):
   caption=FerryText.L.t(flight.avionics.world.districts[passage_site()].title,"frontier-signs")+" · "+FerryText.t("Services")
  elif station=="quay_freight" and visit_berth()!=flight.berth:caption="Trade directory"
  if station=="rest" and outside:caption=DeckText.t("Sit down")
  if station=="rest" and _rest_place().get_meta("rest")=="bed":caption="Lie down · Recover in 40 s"
  if station==specialist.KEY:caption=specialist.caption(self)
  if station=="passenger":caption=passengers.Aboard.t("Talk")+"  ·  "+passengers.caption(passengers.nearby(walker.position))
  if station=="ferry_guest":caption=ferry.Aboard.t("Talk")+"  ·  "+ferry.Aboard.t("Passenger")
  if station==Ferry.Conductor.SIGN:caption=Ferry.Conductor.Words.t("approach")
  if station=="trophies" and not trophies.shown.is_empty():caption=str(trophies.shown.title)+" · Browse trophies"
  elif station=="cabin":caption=_shelf_action()
  elif station.begins_with("lantern_"):caption=flight.station_rooms[0].observatory.caption(station)
  elif station=="port_service":caption=flight.station_rooms[visit_berth()].service_title
  elif station=="port_crew":
   var room=flight.station_rooms[visit_berth()]
   caption=training.trip.payday.t("Talk to %s")%DeckText.L.t(room.STAFF[room.port].name,"conversation")
  elif station=="route_desk":
   var room=flight.station_rooms[visit_berth()]
   caption="Plot course to "+flight.Regions.CONTACTS[room.ROUTES[visit_berth()]].name
  elif station=="mine":caption=mine.prompt()
  elif station=="garden":caption=garden.prompt()
  elif station=="fish":caption=fishing.Shore.t(self,caption)
  elif station=="dock_lift":
   if crew.bridge.guest:caption="Return to own ship"
   elif outside and Footing.airlock(self):caption=Footing.t(Footing.BOARD)
   elif eva.in_space():
    var reason:=eva.blocker()
    caption=Footing.t("Choose EVA suit") if reason=="" else reason
   elif not day.board_caption().is_empty():caption=day.board_caption()
   elif _call_needed(true):caption=DeckText.t("Call dock lift")
   else:caption=DeckText.t("Board ship") if outside else DeckText.t("Exit to %s")%flight.NAMES[visit_berth()]
  elif flight.avionics.plant.health.has(station):
   var plant=flight.avionics.plant
   var integrity:float=plant.health[station]
   if integrity<plant.FIELD_LIMIT and not (crew.bridge.guest or flight.remote_helm or flight.autopilot.active()):
    caption=DeckText.t("Repair · %s %d%%")%[DeckText.name_for(station),floori(integrity)]
   elif integrity<100.:caption+="  ·  %d%%"%roundi(integrity)
  elif station=="lift":
   caption=DeckText.t("Call lift" if _call_needed(false) else ("Go below" if lift_destination_is_below() else "Go upstairs"))
  if station in studio.readers and not crew.bridge.guest and _at_slot(station):
   caption=DeckText.hint(self,station,caption)
  if station=="radio-scanner" and not flight.avionics.world.devices.online(station) and training.trip.story.available():
   if module_hold!=station or pointer_hold or hold_elapsed<=.2:
    caption=training.trip.story.text("Emergency recording  ·  Hold to fit module")
  if day.in_tram():prompts.show_focus(station,caption,"field_interact")
  elif station==specialist.KEY and specialist.camera:prompts.show_focus(station,caption,"field_interact" if prompts.gamepad else "interact")
  elif (station=="hare_observe" and kit.slot==1) or (station=="field_desk" and field_camp.serving()):prompts.clear_world()
  else:prompts.show_world(station,caption,walker.camera,target+Vector3.UP*0.44,walker.position+Vector3.UP*1.48,"field_interact" if prompts.gamepad or outside else "interact")
 elif not tool_prompt:prompts.clear_world()
 dot.visible=editing and not paused
 var flash:String=message if message_time>0 else ""
 if editing and not paused:
  if flash.is_empty():
   flash=("Move " if moving_index>=0 else "Place ")+Art.ITEMS[item_index].replace("-"," ")+("" if placement_valid else " · Aim inside the ship")
 if walker.seated and not paused:flash=""
 status.visible=not flash.is_empty()
 if status.visible:
  prompts.status_text(status,flash)
  _place_status()
 elif status.text!="":status.text=""
 if fitting.active:cards.visible=not avatar_client.looks_supported and not paused and not dye.visible and not parts.visible and not fitting.returning
 prompts.actions(_action_hints())
 if walker.seated:prompts.strip.hide()

# A live lesson owns the top slot. A new message must not push the
# current step around or cover it on the first frame after a conversation.
func _place_status()->void:
 if not status.visible:return
 var y:=56. if training.display and training.display.meter.visible else 18.
 if training.visible:y=maxf(y,ceilf(training.get_global_rect().end.y)+12.)
 if echoes.on_crown():y=maxf(y,233.)
 status.position=Vector2(18.,y)

func _action_hints() -> Array:
 if paused or riding:return []
 if walker.parkour.mode=="hang":
  return [["field_jump","Climb up"],["field_crouch","Drop"],[["field_crouch","field_jump"],"Bullet jump"]]
 if walker.parkour.mode=="wall_run":return [["field_jump","Press again to kick off"]]
 if fitting.active:
  if fitting.returning:return []
  if parts.visible:return parts.action_hints()
  if dye.visible:return dye.action_hints()
  return cards.action_hints(prompts.gamepad)
 if editing:
  var rows:Array=[["tab_pair","Furniture"],["rotation","Rotate"]]
  if _picture_item() and art_key=="":rows.append(["confirm_place","Choose picture"])
  elif placement_valid:rows.append(["confirm_place","Place"])
  if _picture_item() and art_key!="":rows.append(["ui_up","Change picture"])
  rows.append(["decor_offset","Offset"])
  if _nearest()>=0:rows.append(["pick_item","Move"]);rows.append(["remove_piece","Remove"])
  if has_undo:rows.append(["undo_place","Undo"])
  rows.append(["cancel_ship","Done"]);return rows
 return []

func _call_needed(outer:bool) -> bool:
 if hull_fit.active:return hull_fit.lift_action(outer)==&"call"
 return lift_passage.call_needed(studio.dock_gate if outer else studio.deck_gate,walker.position)

func lift_destination_is_below() -> bool:
 if hull_fit.active:return hull_fit.quarters.boarding.lifts.bridge.phase==0.
 return studio.lift.position.y>-1

func notify(text:String) -> void:
 if is_instance_valid(walker) and walker.seated:flight.avionics.say(text)
 else:message=text;message_time=6

func _draw_furniture() -> void:
 passengers.rebuild_grid=true
 _end_leisure()
 for node in furnishings.get_children():furnishings.remove_child(node);node.queue_free()
 for i in rows.size():
  var r:Dictionary=rows[i]
  var node=art.furniture(r.item,true,pictures.texture(store,r.picture) if r.has("picture") else null)
  node.transform=Transform3D(Art.mount_basis(Store.surface_normal(r),r.angle),Vector3(r.x,r.get("y",0),r.z))
  node.set_meta("row",i);furnishings.add_child(node)
 if hull_fit.active:return
 art.wayfarer.gallery.refresh(furnishings,art.trim.industrial)
 specialist.refit(self)
 art.cabin_contacts.refresh(art.deck_finish,furnishings)
 art.wayfarer.tread.paint(rows)

func _picture_item() -> bool:
 return Art.ITEMS[item_index] in ["picture-frame","poster"]

func _choose_picture() -> void:
 if not editing or not _picture_item() or picture_picker.visible or picture_thread.is_started():return
 picker_owner=store.owner;picker_mouse=Input.mouse_mode
 walker.walking=false;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 picture_picker.open_picker()

func _picker_visibility() -> void:
 if not picture_picker.visible and is_instance_valid(walker):
  walker.require_neutral=true;walker.walking=not paused
  Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if paused else picker_mouse

func _image_selected(path:String) -> void:
 if not editing or not _picture_item() or picker_owner!=store.owner:return
 if picture_thread.is_started():return
 var ticket:=picture_ticket
 if picture_thread.start(pictures.import_file.bind(path))!=OK:notify("Could not open the picture.");return
 notify("Opening picture…")
 while picture_thread.is_alive():await get_tree().process_frame
 var result:Dictionary=picture_thread.wait_to_finish()
 if not editing or ticket!=picture_ticket or picker_owner!=store.owner:return
 if result.has("error"):notify(result.error);return
 result.texture=pictures.texture_from(result.image);result.erase("image")
 art_import=result;art_key=result.key;_ghost()
 notify("Picture ready · Aim and place")

func _edit(value:bool) -> void:
 if value and crew.bridge.guest:notify("Only the captain can decorate this ship");return
 if value and (outside or fitting.active or riding):notify("Decorate while walking aboard your ship.");return
 if value and walker.seated:notify("Stand up to decorate your ship.");return
 if value and not store.writable:notify(store.error);return
 if picture_picker.visible:picture_picker.hide()
 picture_ticket+=1
 surface_offset=0.0
 if value and kit.slot==kit.WAND:kit.stow()
 walker.decoration_view(value)
 editing=value;moving_index=-1;aimed_row=-1;placement_valid=false
 art_key="";art_import={}
 if is_instance_valid(ghost):ghost.queue_free()
 ghost=null
 if value:prompts.clear_world();_ghost()
 elif not hull_fit.active:art.wayfarer.gallery.preview(null,art.trim.industrial,-1)

func _ghost() -> void:
 if is_instance_valid(ghost):ghost.hide();ghost.queue_free()
 var picture:Texture2D=null
 if _picture_item() and art_key!="":
  picture=art_import.get("texture") if art_import.get("key")==art_key else pictures.texture(store,art_key)
 ghost=art.furniture(Art.ITEMS[item_index],false,picture);cabin.add_child(ghost)
 if not _picture_item():
  var preview:=StandardMaterial3D.new()
  preview.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;preview.albedo_color=Color(0.4,0.9,0.7,0.55)
  for mesh in ghost.find_children("*","MeshInstance3D",true,false):mesh.material_override=preview
 _pose_preview()

func _pose_preview() -> void:
 ghost.visible=placement_valid
 if placement_valid:ghost.transform=Transform3D(Art.mount_basis(mount_normal,angle),placement)
 if not hull_fit.active:art.wayfarer.gallery.preview(ghost,art.trim.industrial,moving_index)

func _cycle(step:int) -> void:
 picture_ticket+=1
 surface_offset=0.0
 moving_index=-1;item_index=posmod(item_index+step,Art.ITEMS.size());_ghost()

func _aim(delta:float) -> void:
 var camera:=walker.camera
 var center:=get_viewport().get_visible_rect().size/2
 var origin:=camera.project_ray_origin(center)
 var direction:=camera.project_ray_normal(center)
 var ignored:Array[RID]=[walker.get_rid()]
 if moving_index>=0 and moving_index<furnishings.get_child_count():
  for body in furnishings.get_child(moving_index).find_children("*","CollisionObject3D",true,false):
   ignored.append(body.get_rid())
 var query:=PhysicsRayQueryParameters3D.create(origin,origin+direction*20.0,1|2|Art.DECOR_LAYER,ignored)
 var hit:=get_world_3d().direct_space_state.intersect_ray(query)
 aimed_row=-1
 if not hit.is_empty() and cabin.is_ancestor_of(hit.collider):
  placement=cabin.to_local(hit.position)
  mount_normal=(cabin.global_basis.inverse()*hit.normal).normalized()
  if mount_normal.dot(cabin.global_basis.inverse()*direction)>0:mount_normal=-mount_normal
  var parent:Node=hit.collider
  while parent!=cabin and not parent.has_meta("row"):parent=parent.get_parent()
  if parent.has_meta("row"):aimed_row=parent.get_meta("row")
 else:
  placement=cabin.to_local(origin+direction*(origin.distance_to(walker.pivot.global_position)+1.8))
  mount_normal=Vector3.UP
 var lift:float=Input.get_action_strength("fish_reel")-Input.get_action_strength("fish_hook") if prompts.gamepad else float(Input.is_key_pressed(KEY_R))-float(Input.is_key_pressed(KEY_C))
 surface_offset=clampf(surface_offset+lift*delta*1.2,-8,8)
 placement+=mount_normal*surface_offset
 placement_valid=mount_normal.length_squared()>0.99 and Store.valid_position(placement)
 _pose_preview()

func _commit(next:Array) -> bool:
 if not store.save(next):notify(store.error);return false
 pictures.discard_unused(store,undo_rows,rows+next)
 undo_rows=rows.duplicate(true);has_undo=true;rows=next;_draw_furniture();notify("Home saved");return true

func _place() -> void:
 if picture_thread.is_started():return
 if _picture_item() and art_key=="":_choose_picture();return
 if not placement_valid:return
 if moving_index<0 and rows.size()>=Store.MAX_ITEMS:notify("This home has room for 48 movable pieces.");return
 var next=rows.duplicate(true);var row={"item":Art.ITEMS[item_index],"x":placement.x,"y":placement.y,"z":placement.z,"angle":angle,
  "normal":[mount_normal.x,mount_normal.y,mount_normal.z]}
 var new_image:=false
 if _picture_item():
  row["picture"]=art_key
  if art_import.is_empty() and not FileAccess.file_exists(store.picture_path(art_key)):
   art_key="";_choose_picture();return
  if art_import.get("key")==art_key:
   new_image=not FileAccess.file_exists(store.picture_path(art_key))
   if not pictures.persist(store,art_import):notify("Could not save this picture.");return
 if moving_index>=0:next[moving_index]=row
 else:next.append(row)
 if _commit(next):moving_index=-1;surface_offset=0.0
 elif new_image:DirAccess.remove_absolute(store.picture_path(art_key))

func _nearest() -> int:
 if aimed_row>=0 and aimed_row<rows.size():return aimed_row
 var result=-1;var distance=3.0
 for i in rows.size():
  var d=Vector3(rows[i].x,rows[i].get("y",0),rows[i].z).distance_to(walker.position)
  if d<distance:result=i;distance=d
 return result

func _pick() -> void:
 var i=_nearest()
 if i<0:notify("Move closer to a piece of furniture.");return
 picture_ticket+=1
 surface_offset=0.0
 moving_index=i;item_index=Art.ITEMS.find(rows[i].item);angle=rows[i].angle;art_key=rows[i].get("picture","");art_import={};_ghost()

func _remove() -> void:
 if fitting.active or riding or outside:return
 if walker.seated:notify("Stand up to move furniture.");return
 var i=moving_index if moving_index>=0 else _nearest()
 if i<0:notify("Move closer to a piece of furniture.");return
 var next=rows.duplicate(true);next.remove_at(i)
 if _commit(next):moving_index=-1

func _undo() -> void:
 if fitting.active or riding or outside:return
 if walker.seated:notify("Stand up to change the arrangement.");return
 if not has_undo:notify("Nothing to undo yet.");return
 var previous=undo_rows.duplicate(true)
 if _commit(previous):
  pictures.discard_unused(store,undo_rows,rows);undo_rows=[];has_undo=false;moving_index=-1

func _take_helm(shortcut:bool) -> bool:
 var urgent:bool=flight.avionics.incoming>0
 if not shortcut or not hull_fit.active:return walker.helm_transfer.begin(walker,urgent)
 # Closing the menu latches both axes. The chair still requires neutral
 # sticks and Bridge.plan checks the real port aisle and other occupants.
 for device in Input.get_connected_joypads():
  if walker.sticks.physical(device,false)>.18 or walker.sticks.physical(device,true)>.20:return false
 walker.require_neutral=false
 var started:=walker.helm_transfer.begin(walker,urgent)
 walker.require_neutral=true
 return started

func _near_pilot() -> bool:
 if hull_fit.active:return hull_fit.quarters.station()=="pilot"
 var p=Vector2(walker.position.x,walker.position.z)
 return p.y>Walker.PILOT_ORIGIN.z+0.10 and p.distance_to(Vector2(0,Walker.PILOT_ORIGIN.z+0.80))<1.0

func _pilot_aisle()->Array[Vector3]:
 var positions:Array[Vector3]=[]
 for guest in passengers.guests.values():positions.append(guest.node.global_position)
 for guest in crew.bridge.visitors.actors.values():
  if not guest.shore:positions.append(guest.root.global_position)
 return positions

func _helm_keys_held()->bool:
 for action in ["pilot_pitch_up","pilot_pitch_down","pilot_yaw_left","pilot_yaw_right","roll_left","roll_right","throttle_down","throttle_up","fly_up","fly_down","fly_left","fly_right","pilot_brake"]:
  if Input.is_action_pressed(action):return true
 return false

func _helm_ready()->void:
 _reset_helm_input()
 if not hull_fit.review.is_empty():
  if walker.seated:hull_fit.review={}
  else:hull_fit.resume_desk.call_deferred(self,hull_fit.review)
 if not walker.seated:return
 day.take_watch()
 boarding_keys=_helm_keys_held()
 if arrival_menu==flight.berth and flight.mode==flight.Mode.BERTH:_show_dock()
 arrival_menu=-1

func _leave_pilot(quick_exit:=false) -> bool:
 var transfer:=walker.helm_transfer
 if transfer.active:return false
 if not walker.seated:return true
 var clear:=transfer.plan(walker,false) if quick_exit else transfer.begin(walker)
 if not clear:
  notify(transfer.NO_ROOM);return false
 day.trial.leave()
 if dock.visible:dock.hide();Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 instruments.clear();_reset_helm_input()
 if not flight.autopilot.active():
  flight.throttle=0;flight.avionics.cruise=false;flight.avionics.boost=0
 if quick_exit:walker.stand(transfer.start)
 return true

const STATION_TARGETS = {
 "galley":Art.GALLEY_ORIGIN+Vector3.UP*(0.95*Art.GALLEY_SCALE), "pilot": Vector3(0,0.9,-3.4), "workbench": Studio.PRINTER_POS+Vector3.UP*0.72,
 "refinery":Studio.REFINERY_POS+Vector3.UP*0.84,"computer":Studio.COMPUTER_POS+Vector3.UP*0.98,
 "radio-scanner":Studio.RECEIVER_POS+Vector3.UP,
 "wardrobe": Art.BOOTH+Vector3.UP*1.3, "trophies": TrophyCase.POS, "cabin": Studio.SHELF_POS,
 "lift": Vector3(Art.LIFT.x,0.12,Art.LIFT.y)
}
const STATION_ACTIONS={"splitter":"Use fuel splitter","harbor_control":"Talk to dispatch","quay_freight":"Freight exchange","rift":"Open echo rift","port-drive":"Inspect port drive","starboard-drive":"Inspect starboard drive","shield-core":"Inspect shield generator","shift-core":"Inspect shift core","switchboard":"Manage ship power","fuel-loop":"Check fuel system","island_depot":"Local services","field_buggy":"Drive buggy","field_office":"Field expeditions","field_desk":"Inspect expedition case","ferry_gangway":"Disembark at this pier","ferry_pier":"Timetable and tickets","ferry_seat":"Sit by the window","ferry_guest":"Talk to passenger","ferry_ticket":"Check passage","mess":"Use canteen galley","loading_bay":"Open freight dispatch","departures":"Passenger departures","passenger":"Talk","guest-seats":"Passenger manifest","buggy-bay":"Inspect buggy bay","fighter-bay":"Inspect fighter cradle","reserve-bay":"Inspect spare cradle","hare_tracks":"Equip scanner","hare_observe":"Equip scanner","hare_catch":"Catch reedhare","galley":"Cook","survey_desk":"Survey contracts","port_crew":"Talk","route_desk":"Plot island course","microscope":"Inspect reference slides","biologist":"Talk to Dr. Neri","sorter":"Inspect ore sorter","cargo":"Inspect cargo","economiser":"Inspect cruise economiser","capacitor":"Inspect boost capacitor","scanner":"Inspect field scanner lens","radiator":"Inspect loop radiator","inductor":"Inspect drive inductor","regulator":"Inspect shield regulator","mine":"Cut ore vein","garden":"Inspect flowers","fish":"Fish from pier","tank":"Inspect aquarium","crew_nav":"Navigation console","crew_engine":"Engineering console","pilot":"Sit at helm","workbench":"Use fabricator","refinery":"Use refinery","computer":"Use ship computer","radio-scanner":"Scan signals","wardrobe":"Open wardrobe","lift":"Use lift","dock_lift":"Dock lift","trophies":"Browse game trophies","cabin":"Inspect shelves"}

func receive_arrivals(landed:=false) -> String:
 if flight.mode!=flight.Mode.BERTH:return ""
 var a=flight.avionics
 var site:int=a.Regions.BERTH_CONTACT[flight.berth]
 var watch_note:Dictionary=flight.deeds.watch.handover
 var deed = Deeds.watch(self,"arrival")
 var before:Dictionary=a.world.snapshot()
 var receipt:String=a.world.Service.arrive(a.world,site)
 if landed:a.world.Haul.Outlets.landed(computer,site)
 if a.world.siskin.land(a.world,site):
  receipt+=("\n" if receipt!="" else "")+a.world.Cutter.text("Enno and Veika met by the medical team at Lantern Station.")
 if a.world.Ticket.land(a.world,site):receipt+=("\n" if receipt!="" else "")+orchard.T.t(self,"Sella met Nila · Glass Atoll")
 var order:Dictionary=a.world.orbital.job
 var reward:String=a.world.orbital.land(a.world,site)
 if a.world.Trip.land(a.world,site,"private"):
  receipt+=("\n" if receipt!="" else "")+"Field team ashore · "+(("Deploy the buggy from the lower hangar." if a.world.expedition.has("rover") else "Meet at the camp near Pier 03.") if site==1 else "File the case at the biostation.")
 if site==a.Rescue.INFIRMARY and a.world.lark_phase()=="aboard":
  if a.story_action("land",deed):
   if reward!="":receipt+=("\n" if receipt!="" else "")+a.world.orbital.arrival_notice(order,a.world.now,reward)
   var result:String=watch_note.text if watch_note.has("result") else a.reply
   return result if receipt.is_empty() else receipt+"\n"+result
 elif deed.save():
  if reward!="":receipt+=("\n" if receipt!="" else "")+a.world.orbital.arrival_notice(order,a.world.now,reward)
  if watch_note.has("text"):receipt+=("\n" if receipt!="" else "")+watch_note.text
  return receipt
 a.world.restore(before)
 return store.error

func at_quay() -> bool:
 var berth:=visit_berth()
 return flight.mode==flight.Mode.BERTH and flight.quay_desks.has(berth) and walker.global_position.distance_to(flight.to_global(flight.quay_desks[berth]))<1.72

func _station() -> String:
 if day.in_tram():return day.nearby()
 if walker.parkour.mode!="":return ""
 if fold_space:
  var point:=fold_space.at(walker.global_position)
  return "axis/"+str(point) if point>=0 else ""
 var machine:=island_trail() as Machine
 if machine and riding:return ""
 if outside and echoes.watch.near(echoes):return "rift_watch"
 if outside and echoes.close_to_gate():return "rift"
 var p=Vector2(walker.position.x,walker.position.z)
 if ferry.Line.travelling(flight.avionics.world.passage):
  if ferry.reed:return ferry.reed.station(ferry)
  var local:=ferry.to_local(walker.global_position)
  if local.distance_to(ferry.EXIT)<1.2 and flight.avionics.world.now>=ferry.Line.arrival(flight.avionics.world.passage):return "ferry_gangway"
  if Ferry.Conductor.near(ferry,local):return Ferry.Conductor.SIGN
  if local.z< -1.75:return "ferry_ticket"
  if local.z< -0.32:return "ferry_seat"
  if ferry.nearby_person():return "ferry_guest"
  return "ferry_ticket"
 var practice:=study.station()
 if not practice.is_empty():return practice
 var school:=day.nearby()
 if school!="":return school
 if hull_fit.active and not outside:
  var post:=hull_fit.quarters.station()
  if post=="dock_lift" and not (eva.in_space() or hull_fit.docked(self)):return ""
  return post
 if field_camp.at_desk(self):return "field_desk"
 if rover.visible and rover.global_position.distance_to(walker.global_position)<2.4:return "field_buggy"
 if outside:
  var pier:=nearby_pier()
  var contact:=orchard.nearby(self)
  if contact!="":
   var at:Vector3=orchard.objects[contact.get_slice("/",1)].global_position
   if pier<0 or at.distance_squared_to(walker.global_position)<lines[pier].gate_world(passage_site()).distance_squared_to(walker.global_position):return contact
  if pier>=0:return "ferry_pier"
 if hull_fit.active:
  if (hull_fit.docked(self) or Footing.airlock(self)) and hull_fit.quarters.station()=="dock_lift":return "dock_lift"
 elif lift_passage.available(studio.dock_gate,walker.position):
  if crew.bridge.guest and not crew.bridge.docked:return ""
  if (not outside and eva.in_space()) or (visit_berth()==flight.berth and flight.mode==flight.Mode.BERTH) or Footing.airlock(self):return "dock_lift"
 if machine:
  if machine in flight.machines and machine.frame.to_local(walker.global_position).distance_to(Fold.APERTURE)<2.17:return "fold_in"
  return machine.nearby(walker.global_position)
 if outside:
  if flight.mode==flight.Mode.BERTH and flight.station_rooms.has(visit_berth()):
   var room=flight.station_rooms[visit_berth()]
   if room.concourse and room.to_local(walker.global_position).distance_to(room.concourse.STOVE)<1.7:return "mess"
   var foot:Vector3=room.to_local(walker.global_position)
   if room.observatory:
    var service:String=room.observatory.nearest(foot)
    if service!="":return service
   if room.foundry and visit_berth()==flight.berth and foot.distance_to(room.ROUTE_DESK)<1.86:return "foundry"
   if foot.distance_to(room.freight_point(foot))<1.72:return "loading_bay"
   if training.trip.payday.nearby(room,foot):return "stock_clerk"
   if room.service_title!="" and room.to_local(walker.global_position).distance_to(room.desk_point("port_service",room.to_local(walker.global_position)))<1.7:return "port_service"
   if room.to_local(walker.global_position).distance_to(room.desk_point("departures",room.to_local(walker.global_position)))<1.7:return "departures"
   if room.resident!=null and room.resident.visible and room.resident.global_position.distance_to(walker.global_position)<1.9:return "port_crew"
   if room.survey_desk.is_finite() and room.to_local(walker.global_position).distance_to(room.survey_desk)<2.1:return "survey_desk"
   if room.ROUTES.has(visit_berth()) and room.to_local(walker.global_position).distance_to(room.ROUTE_DESK)<2.42:return "route_desk"
  if flight.mode==flight.Mode.BERTH and visit_berth()==flight.lab.SITE:
   var local:Vector3=flight.lab.to_local(walker.global_position)
   if local.z>=17.15 and local.distance_to(flight.lab.FIELD_OFFICE)<1.75:return "field_office"
   if local.z>13.5 and local.distance_to(flight.lab.BIOLOGIST)<2.25:return "biologist"
   if local.distance_to(flight.lab.SCOPE)<2.04:return "microscope"
  if passage_site()==flight.Regions.BAZAAR_CONTACT and flight.harbor:
   if flight.market and flight.market.nearby(walker.global_position):return "boardwalk"
   var counter:String=flight.harbor.nearby(walker.global_position)
   if counter=="quay_shuttle":return "island_depot"
   if counter!="":return counter
  if flight.mode==flight.Mode.BERTH and flight.lodge and visit_berth()==flight.lodge_berth:
   var lodge_action:String=flight.lodge.nearby(walker.global_position)
   if lodge_action!="":return lodge_action
  if flight.mode==flight.Mode.BERTH and flight.research and visit_berth()==flight.research_berth:
   var campus_action:String=flight.research.nearby(walker.global_position)
   if campus_action!="":return campus_action
  if flight.mode==flight.Mode.BERTH and flight.council and visit_berth()==flight.council_berth:
   var action:String=flight.council.nearby(walker.global_position)
   if action!="":return action
  if flight.mode==flight.Mode.BERTH and flight.atoll and visit_berth()==flight.atoll_berth:
   var atoll_action:String=flight.atoll.nearby(walker.global_position)
   if atoll_action!="":return atoll_action
  if flight.mode==flight.Mode.BERTH and flight.ranch and visit_berth()==flight.ranch_berth:
   var ranch_action:String=flight.ranch.nearby(walker.global_position)
   if ranch_action!="":return ranch_action
  if flight.mode==flight.Mode.BERTH and flight.kiln and visit_berth()==flight.kiln_berth:
   var works_action:String=flight.kiln.nearby(walker.global_position)
   if works_action!="":return works_action
  if flight.mode==flight.Mode.BERTH and visit_berth()==flight.terrace_berth and flight.terraces:
   if flight.terraces.parent.to_local(walker.global_position).distance_to(flight.terraces.DESK_FRUIT)<1.64:return "fruit_exchange"
  if flight.mode==flight.Mode.BERTH and flight.fishery and visit_berth()==flight.fishery_berth and flight.fishery.parent.to_local(walker.global_position).distance_to(flight.fishery.EXPORT)<1.62:return "catch_exchange"
  if flight.mode==flight.Mode.BERTH and flight.workrooms.has(visit_berth()) and walker.global_position.distance_to(flight.workrooms[visit_berth()].target())<1.72:return "workroom"
  if at_quay():
   var counter:=search_scene.counter(self)
   return counter if counter!="" else "island_depot"
  var field_action:=search_scene.station(self)
  if field_action!="":return field_action
  # A passing animal or a print beside the boardwalk must not mask the pier.
  if flight.mode==flight.Mode.BERTH and flight.fishing_spots.has(visit_berth()):
   if walker.global_position.distance_to(flight.to_global(flight.fishing_spots[visit_berth()]))<2.6:return "fish"
  var hare_action:String=hare.prompt()
  if hare_action!="":return hare_action
  if flight.mode==flight.Mode.BERTH and mine.visible and walker.global_position.distance_to(mine.global_position)<2.35:return "mine"
  if flight.mode==flight.Mode.BERTH and garden.visible and walker.global_position.distance_to(garden.global_position)<2.3:return "garden"
  if flight.mode==flight.Mode.BERTH and flight.island_depots.has(visit_berth()) and walker.global_position.distance_to(flight.to_global(flight.island_depots[visit_berth()]))<1.72:return "island_depot"
  if supper.nearby(self):return supper.STOP
  if companion.nearby():return companion.Port
  if (passage_site()==1 or lantern_port()) and _rest_place():return "rest"
  return harvest.nearby(self)
 if lift_passage.available(studio.deck_gate,walker.position):return "lift"
 if absf(walker.position.y-Art.LOWER_Y)<0.45:
  var service:String=studio.service.nearest(p,module_hold=="cargo-slot",walker.pitch)
  return companion.Port if service=="" and companion.nearby() else service
 if walker.position.y< -0.4 or walker.position.y>0.85:return ""
 if sorter and sorter.visible:
  var bin_pos:Vector3=sorter.to_local(walker.position)
  if bin_pos.x>=-1.89 and bin_pos.x<=-.48 and absf(bin_pos.z)<1.34:return "sorter"
 for booth in studio.mission_deck.saloons:
  if not booth.visible:continue
  var saloon_pos:Vector3=booth.to_local(walker.position)
  if saloon_pos.x>=-1.60 and saloon_pos.x<=-0.48 and absf(saloon_pos.z)<0.43:return "guest-seats"
 if not crew.bridge.guest and passengers.nearby(walker.position)!="":return "passenger"
 if specialist.nearby(self):return specialist.KEY
 if _rest_place(0.60)!=null:return "rest"
 if studio.aquarium.to_local(walker.position).distance_to(Vector3(0,0,0.95))<1.42:return "tank"
 var station_id=crew.nearby(p)
 if station_id:return station_id
 if _near_pilot():return "pilot"
 var nearest:=""
 var reach:=1.5
 # The controls face aft. Do not prompt through the desk from the pilot aisle.
 if p.y>Studio.DESK_POS.z+.23 and absf(p.x)<1.23:
  var device:="computer" if p.x<=.01 else "radio-scanner"
  var target:Vector3=STATION_TARGETS[device]
  if p.distance_to(Vector2(target.x,target.z))<1.27:return device
 for station in ["workbench","refinery","galley"]:
  var at:Vector3=STATION_TARGETS[station]
  var distance:=p.distance_to(Vector2(at.x,at.z))
  if distance<reach:nearest=station;reach=distance
 if nearest!="":return nearest
 var booth_distance:float=p.distance_to(Vector2(Art.BOOTH.x,Art.BOOTH.z))
 var case_distance:float=p.distance_to(Vector2(TrophyCase.POS.x,TrophyCase.POS.z))
 if case_distance<1.45 and (booth_distance>=1.32 or case_distance<booth_distance):return "trophies"
 if booth_distance<1.32:return "wardrobe"
 if p.distance_to(Vector2(Studio.SHELF_POS.x,Studio.SHELF_POS.z))<1.56:return "cabin"
 if _rest_place()!=null:return "rest"
 if companion.nearby():return companion.Port
 return ""

func _rest_place(distance:float=1.18) -> Node3D:
 if hull_fit.active and not outside:return hull_fit.quarters.berth.bed if hull_fit.quarters.station()=="rest" else null
 if outside and passage_site()==1:return flight.orchard_park.closest(walker.global_position,distance)
 if lantern_port():return flight.station_rooms[0].people.nearest(walker.global_position,distance)
 var best:Node3D
 for anchor:Node3D in get_tree().get_nodes_in_group("ship_rest"):
  if not cabin.is_ancestor_of(anchor) or not anchor.is_visible_in_tree():continue
  if anchor.has_meta("guest_index") and studio.mission_deck.occupied[int(anchor.get_meta("guest_index"))].visible:continue
  var d:=walker.global_position.distance_to(anchor.to_global(anchor.get_meta("approach")))
  if d<distance:best=anchor;distance=d
 return best

func _end_leisure() -> void:
 if day.desk.stand(true):return
 if crew.seat:crew.leave();return
 if not is_instance_valid(leisure):return
 if flight.market and leisure==flight.market.seat_anchor:
  flight.market.stand_up();return
 walker.finish_rest();leisure=null

# Both cockpits sample the same calibrated inputs, including desktop rebindings.
func helm_sample(delta:float,shift:bool,neutral:bool=false) -> Dictionary:
 var translate:=Vector2.ZERO if contact_ring.wait_left or (contact_ring.elapsed>=0 and contact_ring.dial.left_ready) else walker.sticks.read("pilot_left","pilot_right","pilot_down","pilot_up",false)
 var rotate:=Vector2.ZERO if contact_ring.wait_stick or contact_ring.elapsed>=0 else walker.sticks.read("look_left","look_right","look_down","look_up",true)
 var thrust:=Input.get_action_strength("pilot_thrust")
 var fire:=Input.get_action_strength("pilot_fire")
 if neutral:
  neutral=not (translate.is_zero_approx() and rotate.is_zero_approx() and thrust==0 and fire==0)
  translate=Vector2.ZERO;rotate=Vector2.ZERO;thrust=0;fire=0
 var steer:bool=flight.guidance.simple!=shift
 var yaw:=rotate.x if steer else 0.0
 var roll:=0.0 if steer else rotate.x
 var axes:=Vector2(yaw+Input.get_axis("pilot_yaw_left","pilot_yaw_right"),rotate.y+Input.get_axis("pilot_pitch_down","pilot_pitch_up"))
 if desktop_input:axes=(axes+desktop_input.steer(delta,walker)).clamp(Vector2(-1,-1),Vector2.ONE)
 roll+=Input.get_axis("roll_left","roll_right")
 translate+=Vector2(Input.get_axis("fly_left","fly_right"),Input.get_axis("fly_down","fly_up"))
 var trim:=Input.get_axis("throttle_down","throttle_up")
 var brake:bool=Input.is_action_pressed("pilot_brake") or (not desktop_input and Input.is_physical_key_pressed(KEY_TAB))
 return {"axes":axes.limit_length(),"roll":clampf(roll,-1,1),"translate":translate.limit_length(),"trim":trim,
  "thrust":thrust,"drive":-0.32*thrust if shift else thrust,"fire":fire,"brake":brake,"neutral":neutral,
  "grip":Vector2(rotate.x+Input.get_axis("roll_left","roll_right")+Input.get_axis("pilot_yaw_left","pilot_yaw_right"),axes.y).limit_length()}

func _fly_manual(delta:float) -> Vector2:
 if boarding_keys and _helm_keys_held():
  if desktop_input:desktop_input.mouse_delta=Vector2.ZERO
  flight.tick(delta,Vector2.ZERO,0,0,Vector2.ZERO,false)
  return Vector2.ZERO
 boarding_keys=false
 var pad:=helm_sample(delta,modifier,wait_neutral)
 wait_neutral=pad.neutral
 var axes:Vector2=pad.axes
 if not axes.is_zero_approx() and not flight.expedition.away() and not flight.autopilot.active() and not flight.avionics.raid.pulling:
  var operator_book:=Traits.helm(flight)
  if operator_book:
   var avionics=flight.avionics
   var tracking:bool=operator_book.has("space","track_error") and avionics.deployed and avionics.hostile_id>=0 and avionics.target==avionics.hostile_id and avionics.contact_present(avionics.target)
   var approach:bool=operator_book.has("pilot","approach_sway") and not avionics.deployed and (flight.mode==flight.Mode.LANDING or flight.in_approach(flight.destination))
   axes=Traits.steer(operator_book,axes,approach,tracking)
 var roll:float=pad.roll
 var translate:Vector2=pad.translate
 var thrust:float=pad.thrust
 var fire:float=pad.fire
 var trim:float=pad.trim
 if thrust>0:
  trigger_thrust=true
  flight.throttle=move_toward(flight.throttle,pad.drive,delta*3.5)
 elif trigger_thrust:
  flight.throttle=0;trigger_thrust=false
 if not flight.expedition.away() and fire>0.35 and flight.avionics.pulse_time<=0 and flight.avionics.missile_time<=0:flight.avionics.fire()
 if not axes.is_zero_approx() or roll!=0 or not translate.is_zero_approx() or thrust>0 or trim!=0:stabilizing=false
 if flight.autopilot.active() and (thrust>0 or fire>0.35):flight.autopilot.manual(flight)
 if stabilizing:flight.level_ship(delta)
 day.trial.controls(pad,stabilizing)
 flight.tick(delta,axes,roll,trim,translate,pad.brake or stabilizing)
 return pad.grip

func _physics_process(delta:float) -> void:
 if not paused and flight.deeds.watch.check(flight):_sync_service_deck()
 if frontier.active:
  if not paused:frontier.step(delta)
  return
 if harbour.active:
  if not paused:harbour.step(delta)
  return
 if not speech.visible:
  _module_input(delta)
  _panel_contact()
 if paused:return
 if footing.step(self):return
 day.tick(delta)
 if paused:return
 if clan_course>0:tick_clan_course(delta)
 if avatar_client.inventory_profile==profile and not avatar_client.busy and not avatar_client.inventory.is_empty() and avatar_client.pending.is_empty():
  avatar_client.read_cooperative()
 if eva.active:
  if eva.phase!=eva.Phase.WORK:
   flight.avionics.advance(delta);eva.step(delta);passengers.tick(delta,true);return
  eva.step(delta)
 if fold_space:
  if not outside or flight.mode!=flight.Mode.BERTH:fold_space.close(self,false)
  else:fold_space.tick(self,delta)
 for machine in flight.machines:machine.advance(delta)
 walker.field_gravity=1.;walker.field_current=Vector3.ZERO
 if outside and flight.mode==flight.Mode.BERTH:
  orchard.sync(self)
  var trail=island_trail()
  var ark:=trail as Ark
  if trail is Dig and not riding:trail.tick(self,delta)
  if ark:ark.habitat_tick(delta,walker.global_position)
  wildlife.tick(self,delta,ark,trail as Dig)
 crew.tick(delta)
 region_session.shore.physics()
 if rover.driving:rover.step(delta)
 if not crew.bridge.guest:passengers.tick(delta,flight.mode==flight.Mode.FLYING)
 hare.tick(delta);study.tick(delta)
 if paused:return
 search_scene.tick(self,delta)
 supper.tick(self,delta)
 kit.tick(delta);echoes.step(delta);echo_hud.refresh()
 if editing and not picture_picker.visible:_aim(delta)
 if stand_timer>=0 and walker.seated:
  stand_timer+=delta
  if stand_timer>=STAND_HOLD:
   stand_timer=-1;_leave_pilot()
 tick_recall()
 var active_region:int=passenger_sector() if outside else flight.avionics.sector
 for boat in lines:
  if boat:boat.tick(true,active_region)
 var voyage:Dictionary=flight.avionics.world.passage
 if ferry.Line.travelling(voyage) and ferry.line_id in [Ferry.Line.LINK,Ferry.Line.ALDER]:
  var shore:=passenger_sector()
  if not flight.sector_nodes[shore].visible:show_sector(shore,-1,true)
 if ferry.Line.travelling(voyage) and last_landing_attempt!=int(voyage.leg) and flight.avionics.world.now>=ferry.Line.arrival(voyage)+ferry.Line.DWELL-1:
  last_landing_attempt=int(voyage.leg)
  var result:=passage_action("alight",voyage.leg,-1)
  if result!="":notify(FerryText.notice(result))
 if outside and Engine.get_physics_frames()%8==0:
  var trail=island_trail()
  if trail and trail.destination>=0:trail.update_guide(trail.frame.to_local(walker.global_position))
 if outside and flight.lodge and visit_berth()==flight.lodge_berth:
  flight.lodge.tick(self,flight.avionics.orbit_time,walker.global_position)
 if outside and flight.research and visit_berth()==flight.research_berth:
  flight.research.tick(flight.avionics.world,passage_site(),flight.avionics.orbit_time,flight.avionics.target,walker.global_position,computer.use_shared_freight())
 if outside and flight.council and visit_berth()==flight.council_berth:
  flight.council.tick(flight.avionics.world,passage_site(),flight.avionics.orbit_time,walker.global_position,computer.use_shared_freight())
 if outside and flight.atoll and visit_berth()==flight.atoll_berth:
  var district=flight.atoll
  var near:bool=district.parent.to_local(walker.global_position).distance_squared_to(district.Plan.PLAZA)<75.*75.
  district.tick(flight.avionics.world,passage_site(),flight.avionics.orbit_time,flight.climates[passage_site()],near)
 if outside and flight.ranch and visit_berth()==flight.ranch_berth:
  var ranch=flight.ranch
  var active=ranch.parent.to_local(walker.global_position).distance_squared_to(ranch.HALL)<63.*63.
  var shore=region_session.shore
  if not active and shore.site==flight.ranch_berth and shore.lead==shore.me:
   for id in shore.actors:
    var p:Vector3=shore.point(id)
    if p.is_finite() and ranch.parent.to_local(p).distance_squared_to(ranch.HALL)<63.*63.:active=true;break
  ranch.tick(flight.avionics.world,passage_site(),active,delta)
 if outside and flight.kiln and visit_berth()==flight.kiln_berth:
  var works=flight.kiln
  var yard:Vector3=works.parent.to_local(walker.global_position)
  if not riding:works.call_empty_lifts(yard,delta)
  works.tick(flight.avionics.world,passage_site(),yard.distance_squared_to(works.Plan.PIT)<74.*74.)
 if outside and flight.terraces and visit_berth()==flight.terrace_berth:
  var farm=flight.terraces
  var near_farm:bool=farm.parent.to_local(walker.global_position).distance_squared_to(Vector3(0,2,21))<55.*55.
  farm.tick(flight.avionics.world,passage_site(),near_farm)
 if outside and flight.fishery and visit_berth()==flight.fishery_berth:
  var bay=flight.fishery
  var foot:Vector3=bay.parent.to_local(walker.global_position)
  bay.tick(flight.avionics.world,passage_site(),foot.distance_squared_to(Vector3(0,0,84))<54.*54.)
 if outside and flight.quay_workers.has(visit_berth()):
  var clerk=flight.quay_workers[visit_berth()]
  if Engine.get_physics_frames()%18==0:
   var near:=walker.global_position.distance_squared_to(clerk.global_position)<42.*42.
   if near!=clerk.visible:clerk.duty(near)
  if clerk.visible:clerk.step(flight.avionics.world.now+flight.avionics.world.fraction)
  if flight.workrooms.has(visit_berth()):
   var workroom=flight.workrooms[visit_berth()]
   var region=flight.avionics.world
   if Engine.get_physics_frames()%12==0:
    workroom.sync(region,walker.global_position.distance_squared_to(workroom.target())<42.*42.)
   elif workroom.in_range:workroom.animate(region.now+region.fraction)
 if outside and flight.station_rooms.has(visit_berth()):
  var rooms:Node3D=flight.station_rooms[visit_berth()]
  rooms.sync_teams(flight.avionics.world)
  if rooms.observatory:rooms.observatory.desk.refresh(self)
  var orbital=flight.avionics.world.orbital
  var departure:=""
  if flight.berth==visit_berth() and not crew.bridge.guest:
   if not orbital.job.is_empty() and not orbital.ready():departure=orbital.job.id
   else:
    var freight=computer.freight
    var shipment:Dictionary=freight.manifest()
    if not shipment.is_empty() and freight.destination(shipment)!=computer.freight_port():departure=shipment.id
  rooms.guide_departure(rooms.to_local(walker.global_position),departure)
  rooms.staff_round(flight.avionics.world.now+flight.avionics.world.fraction)
  rooms.cycle_lock(delta,rooms.to_local(walker.global_position))
 if fighter.active and flight.mode==flight.Mode.FLYING:
  fighter.carrier_tick(delta)
  exterior.set_propulsion(0.,flight.throttle*flight.avionics.drive_output(),.6)
 elif fighter.active:
  flight.avionics.advance(delta)
 elif walker.seated or flight.mode!=flight.Mode.BERTH:
  var mode_before=flight.mode
  day.trial.before_tick()
  var stick:=Vector2.ZERO
  if walker.helm_transfer.active and walker.helm_transfer.boarding and flight.avionics.incoming>0:
   walker.helm_transfer.duration=walker.helm_transfer.EMERGENCY
  if not walker.seated or walker.helm_transfer.active:
   if flight.mode==flight.Mode.LANDING and flight.landing.method=="manual" and flight.landing.stage!=flight.landing.CAPTURE:flight.landing.cancel(flight)
   flight.tick(delta,Vector2.ZERO,0,0,Vector2.ZERO,not flight.autopilot.active() and flight.mode!=flight.Mode.LANDING)
  elif contact_ring.visible:
   flight.tick(delta,Vector2.ZERO,0,0,Vector2.ZERO,false)
  elif instruments.y_down or instruments.page!="":
   stick=Vector2.ZERO
   if not flight.autopilot.active():flight.throttle=0
   flight.tick(delta,stick,0,0,Vector2.ZERO,instruments.page=="Landing")
  elif flight.mode in [flight.Mode.FLYING,flight.Mode.LANDING]:stick=_fly_manual(delta)
  else:flight.tick(delta,Vector2.ZERO,0,0,Vector2.ZERO,false)
  if mode_before==flight.Mode.LANDING and flight.mode==flight.Mode.BERTH and not crew.bridge.guest and not flight.remote_helm:
   store.berth=flight.berth
  day.trial.after_tick()
  if mode_before==flight.Mode.DEPARTING and flight.mode==flight.Mode.FLYING:
   preload("siskin/notebook.gd").sailed(self)
  exterior.answer_lights(flight.avionics.optical.reply)
  exterior.hardpoints_out=flight.avionics.deployed
  match flight.mode:
   flight.Mode.DEPARTING:exterior.set_propulsion(1.0-flight.transition,flight.transition*0.30)
   flight.Mode.LANDING:exterior.set_propulsion(flight.transition,(1.0-flight.transition)*0.30)
   flight.Mode.BERTH:exterior.set_propulsion(1.0,0.0)
   flight.Mode.FLYING:
    var thrust:float=flight.throttle*flight.avionics.drive_output()
    var plume_scale:=1.0 if flight.avionics.boost>0 else (0.88 if flight.avionics.cruise else 0.60)
    exterior.set_propulsion(0.0,thrust,plume_scale)
  if walker.seated and not walker.helm_transfer.active:
   walker.steer(stick,flight.throttle)
   walker.pose.watch(walker.visual,stick,flight.throttle,flight.avionics.boost>0,flight.avionics.incoming>0,delta,Vector2(walker.yaw,walker.pitch))
  if mode_before==flight.Mode.LANDING and flight.mode==flight.Mode.BERTH:
   store.systems=flight.avionics.snapshot()
   var receipt:=receive_arrivals(true)
   var fuel_note:=day.refuel_trial()
   if not fuel_note.is_empty():receipt+=("\n" if not receipt.is_empty() else "")+fuel_note
   arrival_menu=flight.berth if not walker.seated or walker.helm_transfer.active else -1
   _show_dock()
   if not receipt.is_empty():
    if dock.visible:dock.note=receipt
    else:notify(receipt)
 elif not outside and not flight.remote_helm and not crew.bridge.guest:
  # At berth with an empty helm, only the onboard circuits remain live.
  # Do not advance flight, traffic, or the regional clocks a second time.
  flight.avionics.recharge(delta)
 # Flight moves the sector around the cabin after the crew tick. While
 # locked to its guide, keep the craft (and its chase camera) on the ship.
 if bay.active and not bay.ground and flight.mode==flight.Mode.FLYING:
  bay.align_guide()
 # Updating the carrier can change the sky. Apply the active viewpoint last.
 if fighter.active:flight.update_air(fighter.position)
 elif crew.panel.camera_view:flight.update_air(crew.wing.position)
 elif outside:
  if Engine.get_physics_frames()%12==0:_shore_sky()
 elif not flight.expedition.away() and (flight.vista.eye_position!=flight.location or (flight.air_contact>=0 and Engine.get_physics_frames()%12==0)):
  flight.update_air()
 var berth_underfoot:=visit_berth()
 # A crossing may descend below the captain's own berth. Measure a fall
 # from the current deck, never from the island where the ship stayed.
 var ground:float=ferry.global_position.y if berth_underfoot<0 and outside and ferry else flight.GROUND_Y
 if berth_underfoot>=0:ground=flight.to_global(flight.BERTHS[berth_underfoot]+Vector3.UP*flight.GROUND_Y).y
 if outside and not riding and walker.global_position.y<ground-1.6:
  var hollow=island_trail()
  if hollow and hollow.below_shore(hollow.frame.to_local(walker.global_position)):return
  if visit_berth()!=flight.berth:
   _rescue_character();return
  if Footing.airborne(self):
   Footing.indoors(self,true);return
  if flight.mode==flight.Mode.BERTH:
   Footing.shore(self)
   notify(Footing.t(Footing.WALK));walker.damage(35)
 if lantern_visit:
  lantern_visit.advance(self,delta);return
 if hull_fit.moving:
  hull_fit.advance(self,delta);return
 var arrived:=false if hull_fit.active else lift_passage.advance(self,delta)
 if not riding or lift_passage.active:return
 if not arrived:
  # Island machinery retains its own platform and stop coordinates.
  ride_time=minf(1,ride_time+delta/1.75)
  ride_platform.position.y=lerpf(lift_start,lift_end,smoothstep(0,1,ride_time))
  walker.global_position=ride_platform.global_position+Vector3.UP*0.045
 if ride_time>=1:
  if ride_platform==studio.exit_lift:
   if outside!=is_equal_approx(lift_end,flight.GROUND_Y):_outside(is_equal_approx(lift_end,flight.GROUND_Y))
   if not outside and store.shore_berth>=0:
    store.shore_berth=-1
    if not store.save(rows):notify(store.error)
  elif island_trail() is Machine:ride_platform.hide()
  walker.stationary=false;riding=false;ride_platform=null

func _outside(value:bool) -> void:
 if lantern_visit:lantern_visit.finish(self,false)
 if is_instance_valid(transfer_guide):transfer_guide.queue_free();transfer_guide=null
 if flight.atoll and leisure in flight.atoll.seats:_end_leisure()
 if is_instance_valid(leisure) and flight.station_rooms.has(0):
  var residents=flight.station_rooms[0].people
  if is_instance_valid(residents) and residents.is_ancestor_of(leisure):_end_leisure()
 var dig:=island_trail() as Dig
 if dig:dig.leave()
 walker.field_gravity=1.;walker.field_current=Vector3.ZERO
 wildlife.leave()
 if fold_space:fold_space.close(self,false)
 walker.stop_maneuvers()
 foot.reset();foot.clear_marker()
 if not value and foot.ability>1:foot.ability=0
 kit.stow()
 if flight.sector_nodes.size()>0:
  var berth:=visit_berth() if value else -1
  show_sector(passenger_sector() if value else flight.avionics.sector,berth,value and berth<0)
 if not value:
  for trail in flight.trails.values():trail.destination=-1
 if not value:
  for room in flight.station_rooms.values():room.clear_departure()
  if flight.station_rooms.has(0):flight.station_rooms[0].concourse.track("")
 outside=value
 orchard.sync(self)
 if flight.market:flight.market.visit(value and passage_site()==flight.Regions.BAZAAR_CONTACT)
 walker.shadow.plaza=flight.market if flight.market and flight.market.on_foot else null
 if echoes.pilot:echoes.enter(visit_berth() if value else -1)
 field_camp.sync(self);rover.sync();walker.field_controls=value;walker.field_sprinting=false
 if flight.fishery:flight.fishery.duty(false)
 if flight.lodge:flight.lodge.duty(false)
 if flight.research:flight.research.duty(false)
 if flight.council:flight.council.duty(false)
 if flight.atoll:flight.atoll.duty(false)
 if flight.ranch:flight.ranch.duty(false)
 if flight.kiln:flight.kiln.duty(false)
 if flight.terraces:flight.terraces.duty(false)
 for clerk in flight.quay_workers.values():clerk.duty(false)
 for workroom in flight.workrooms.values():
  if workroom.in_range:workroom.sync(flight.avionics.world,false)
 for berth in flight.station_rooms:
  if berth!=visit_berth():
   var prior=flight.station_rooms[berth]
   prior.crew_on_duty(false)
   if not prior.crew_groups.is_empty():prior.clear_teams()
   for lamp in prior.lamps:lamp.visible=false
 if flight.station_rooms.has(visit_berth()):
  var room=flight.station_rooms[visit_berth()]
  room.crew_on_duty(value)
  if value:room.sync_teams(flight.avionics.world,true)
  else:room.clear_teams()
  for light in flight.station_rooms[visit_berth()].lamps:light.visible=value
 flight.lab.staff_visible(visit_berth()==flight.lab.SITE and value)
 if hare.home!=null:hare.set_site(visit_berth() if value else -1)
 if mine.home!=null:mine.set_site(visit_berth() if value else -1)
 if garden.home!=null:garden.set_site(visit_berth() if value else -1)
 walker.collision_mask=(flight.WALK_LAYER|Exterior.HULL_COLLISION) if value else 3
 if value:_shore_sky()
 else:flight.update_air()
 _set_ship_view(value);lift_shutter.hide()
 if hull_fit.active:hull_fit.quarters.sync_view()
 walker.reset_physics_interpolation()

func _rescue_character() -> void:
 if echoes.watch.active():echoes.watch.rescue(echoes)
 if fold_space:fold_space.close(self,false)
 walker.stop_maneuvers()
 if outside and visit_berth()!=flight.berth:
  if visit_berth()<0:ferry.carry_aboard()
  else:restore_shore()
  walker.vitals.refill();walker.react("recover");return
 if Footing.airborne(self):Footing.indoors(self,true)
 elif outside:
  if flight.mode==flight.Mode.BERTH:Footing.shore(self)
 else:walker.position=Vector3(0,0.08,-0.55)
 walker.vitals.refill();walker.reset_physics_interpolation()
 walker.react("recover")
 notify(Footing.t(Footing.WALK) if outside else "Suit recovery · back aboard")

func _ride(platform:AnimatableBody3D,stop:float) -> void:
 study.suspend();weapons.suspend()
 if platform==studio.lift or platform==studio.exit_lift:
  lift_passage.begin(self,studio.deck_gate if platform==studio.lift else studio.dock_gate,stop)
  return
 ride_platform=platform;lift_start=platform.position.y;lift_end=stop
 ride_time=0;riding=true;walker.stationary=true;walker.velocity=Vector3.ZERO;message_time=0

func _station_target(station:String) -> Variant:
 if station==supper.STOP:return supper.target()
 if station.begins_with(search_scene.PREFIX):return search_scene.target(self,station)
 if station.begins_with(study.PREFIX):return study.target(station)
 if station.begins_with(day.PREFIX):return day.target(station)
 if station.begins_with("lantern_"):return flight.station_rooms[0].observatory.target(station)
 if station==companion.Port:return companion.focus_at()
 if station==specialist.KEY and specialist.actor:return specialist.actor.target()
 if hull_fit.active and (station=="dock_lift" or (not outside and not ferry.Line.travelling(flight.avionics.world.passage))):
  if station.is_empty():return null
  var at:=hull_fit.quarters.target(station,station in studio.readers and _at_slot(station))
  return at if at.is_finite() else null
 var target=STATION_TARGETS.get(station)
 if station=="boardwalk":target=flight.market.focus_point()
 if station in ["crew_nav","crew_engine"]:target=crew.seats[int(station=="crew_engine")].position+Vector3.UP
 if station=="fold_in":target=island_trail().frame.to_global(Fold.APERTURE+Vector3(1.12,1.1,0))
 elif station.begins_with("axis/"):target=fold_space.frame.to_global(fold_space.nodes[station.get_slice("/",1).to_int()].p+Vector3.UP*1.32)
 elif station.begins_with("machine/"):
  var machine:=island_trail() as Machine
  target=machine.frame.to_global(machine.nodes[machine.point(station)].p+Vector3.UP*1.35)
 elif station=="rift":target=echoes.gate.global_position
 elif station=="rift_watch":target=echoes.watch.target()
 elif station=="field_buggy":target=rover.to_global(Vector3.UP)
 elif station.begins_with("orchard/"):target=orchard.focus(station.get_slice("/",1))
 elif station.begins_with("fruit/"):target=harvest.focus(self,station)
 elif station=="field_desk":target=field_camp.to_global(field_camp.DESK)
 elif station=="field_office":target=flight.lab.to_global(flight.lab.FIELD_OFFICE)
 elif station=="ferry_pier":
  target=flight.to_global(OrchardPier.frame(flight)*OrchardPier.TICKET+Vector3.UP) if ticket_arch() else lines[nearby_pier()].gate_world(passage_site())
 elif station=="ferry_seat":target=ferry.seat.global_position
 elif station==Ferry.Conductor.SIGN:target=ferry.operator_seat.global_position+Vector3.UP
 elif station=="ferry_guest":target=ferry.nearby_person().global_position+Vector3.UP
 elif station=="ferry_gangway":target=ferry.to_global(ferry.EXIT+Vector3.UP*0.8)
 elif station=="ferry_ticket":target=ferry.board.global_position if ferry.reed else ferry.to_global(Vector3(0,1.3,-2.6))
 if station=="rest":target=_rest_place().global_position
 if station=="passenger":
  var id:String=passengers.nearby(walker.position)
  if id!="":target=passengers.guests[id].node.position+Vector3.UP
 elif station=="sorter":target=sorter.to_global(Vector3(-.84,1.,0))
 elif station=="guest-seats":target=studio.mission_deck.manifest_point(walker.position)
 elif studio.service.targets.has(station):target=studio.service.targets[station]
 elif station=="stock_clerk":
  var person=training.trip.payday.worker(flight.station_rooms.get(visit_berth()))
  if person:target=person.global_position+Vector3.UP*1.23
 elif station=="port_crew":
  target=flight.station_rooms[visit_berth()].resident.global_position+Vector3.UP*1.26
 elif station=="mess":target=flight.station_rooms[0].to_global(flight.station_rooms[0].concourse.STOVE)
 elif station=="loading_bay":
  var room=flight.station_rooms[visit_berth()]
  target=room.to_global(room.freight_point(room.to_local(walker.global_position)))
 elif station=="port_service":
  var room=flight.station_rooms[visit_berth()];target=room.to_global(room.desk_point(station,room.to_local(walker.global_position)))
 elif station in ["route_desk","survey_desk","departures"]:
  var room=flight.station_rooms[visit_berth()]
  target=room.to_global(room.survey_desk if station=="survey_desk" else (room.desk_point(station,room.to_local(walker.global_position)) if station=="departures" else room.ROUTE_DESK))
 elif station=="hare_tracks" and hare.near_track!=null:target=hare.near_track.global_position
 elif station.begins_with("hare_"):target=hare.target()
 elif station=="mine":target=null if mine.depleted(mine.mining_day) else mine.global_position+Vector3.UP*0.6
 elif station=="microscope":target=flight.lab.to_global(flight.lab.SCOPE)
 elif station=="biologist":target=flight.lab.keeper.global_position+Vector3.UP*1.28
 elif station=="garden":target=null if garden.harvested() else garden.global_position+Vector3.UP*0.55
 elif flight.harbor and flight.harbor.DESKS.has(station):target=flight.harbor.to_global(flight.harbor.DESKS[station]+Vector3.UP*.87)
 elif flight.lodge and station in flight.lodge.counters:target=flight.lodge.parent.to_global(flight.lodge.counters[station])
 elif flight.research and station in flight.research.counters:target=flight.research.parent.to_global(flight.research.counters[station])
 elif flight.council and station in flight.council.counters:target=flight.council.parent.to_global(flight.council.counters[station])
 elif flight.atoll and flight.atoll.handles(station):target=flight.atoll.target(station)
 elif flight.ranch and station in flight.ranch.ACTIONS:target=flight.ranch.target(station)
 elif station in ["pit_lift","rim_lift","ore_exchange"]:target=flight.kiln.target(station,walker.global_position)
 elif station=="fruit_exchange":target=flight.terraces.parent.to_global(flight.terraces.DESK_FRUIT)
 elif station=="catch_exchange":target=flight.fishery.parent.to_global(flight.fishery.EXPORT)
 elif station=="foundry":
  var room=flight.station_rooms[visit_berth()]
  target=room.to_global(room.ROUTE_DESK)
 elif station=="workroom":target=flight.workrooms[visit_berth()].target()
 elif station=="island_depot":
  target=flight.to_global(flight.quay_desks[visit_berth()] if at_quay() else flight.island_depots[visit_berth()])
 elif station=="fish":target=flight.to_global(flight.fishing_spots[visit_berth()])
 elif station=="tank":target=studio.aquarium.to_global(Vector3(0,1.05,0.42))
 elif station=="lift":target=Vector3(Art.LIFT.x,walker.position.y+.12,Art.LIFT.y)
 elif station=="dock_lift":target=Vector3(studio.EXIT_CENTER.x,walker.position.y+.18,studio.EXIT_CENTER.y)
 return target

# A direct press at a console reaches the same point as the prompt. The
# quick-station menu still teleports and opens its destination immediately.
# A short use still opens the device. Maintenance is deliberate and local:
# a quick-menu visit, an inventory shortcut or walking past cannot remove a board.
const HOLD_MODULE:=1.05
var module_hold:=""
var hold_elapsed:=0.
var pointer_hold:=false

# The shelf and its reader open the same cargo list. Only a press that began on
# the fitted reader can remove a board. Never infer "toggle" on release.
var reader_context:={}
var reader_progress:ColorRect

func _at_slot(id:String) -> bool:
 return not hull_fit.active or hull_fit.quarters.at_reader(id)

func _start_reader(pointer:bool,id:="cargo-slot") -> void:
 if not _at_slot(id):return
 var slots=flight.avionics.world.devices
 var unit:String=slots.CARGO if id=="cargo-slot" else id
 if not slots.FACTORY.has(unit) or id!=_station():return
 module_hold=id;pointer_hold=pointer;hold_elapsed=0.
 reader_context={"pilot":profile,"hull":store.model,"slots":slots,"unit":unit,
  "board":slots.fitted.get(unit,""),"captain":crew.captain,"seat":crew.seat}
 if not reader_progress:
  reader_progress=ColorRect.new()
  reader_progress.color=Color("68f2d1")
  reader_progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
  prompts.bubble.add_child(reader_progress)
  reader_progress.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
 reader_progress.position=Vector2(14,prompts.bubble.size.y-6)
 reader_progress.size=Vector2(0,3)
 reader_progress.show()

func _reader_valid() -> bool:
 return not reader_context.is_empty() and not crew.bridge.guest and not quick.visible and not foot.wheel \
  and _on_deck() and _free_look() and crew.seat==reader_context.seat and crew.captain==reader_context.captain \
  and profile==reader_context.pilot and store.owner==profile and store.model==reader_context.hull \
  and flight.avionics.world.devices==reader_context.slots and _station()==module_hold and _at_slot(module_hold) \
  and reader_context.slots.fitted.get(reader_context.unit,"")==reader_context.board

func _cancel_rack_use() -> void:
 if pressing in ["cargo","cargo-slot"] or (studio and pressing in studio.readers):pressing=""
 if prompts.pressed_station=="cargo-slot" or (studio and prompts.pressed_station in studio.readers):prompts.pressed_station=""
 module_hold="";pointer_hold=false;hold_elapsed=0.
 reader_context.clear()
 if reader_progress:reader_progress.hide()

func _release_reader() -> void:
 var tap:=_reader_valid()
 _cancel_rack_use()
 if tap:_touch_station()

func _reader_input(delta:float) -> void:
 var down:=Input.is_action_pressed("interact") or Input.is_action_pressed("field_interact")
 if pointer_hold:down=prompts.pressed_station==module_hold and prompts.bubble.button_pressed
 if not down or not _reader_valid():
  _cancel_rack_use();return
 if module_hold=="cargo-slot" and hold_elapsed<.18 and hold_elapsed+delta>=.18 and studio.service.packed_count>0 and reader_context.slots.blocked(self)=="":
  notify(DeckText.t("Goods stay aboard. Refit the module to access them."))
 hold_elapsed+=delta
 reader_progress.size.x=maxf(0.,prompts.bubble.size.x-28)*minf(1.,hold_elapsed/HOLD_MODULE)
 if hold_elapsed<HOLD_MODULE:return
 var slots=reader_context.slots
 var id:=module_hold
 _cancel_rack_use()
 if id!="cargo-slot":
  _exchange_module(id);return
 # exchange rechecks reservations, outstanding writes and ownership at commit.
 var reason:String=slots.exchange(self,slots.CARGO,"")
 if reason!="":notify(DeckText.t(reason));return
 if walker.is_on_floor() and not walker.is_moving:walker.gesture_at(studio.service.reader.slot.global_position)
 notify(DeckText.t("Cargo offline · Module returned to inventory"))

func _module_input(delta:float) -> void:
 if module_hold=="":
  if prompts.pressed_station=="cargo-slot" and prompts.bubble.button_pressed and flight.avionics.world.devices.online() and not crew.bridge.guest:
   _start_reader(true)
  elif prompts.pressed_station in studio.readers and prompts.bubble.button_pressed and not crew.bridge.guest:
   _start_reader(true,prompts.pressed_station)
  else:return
 if module_hold!="":_reader_input(delta)

func _exchange_module(id:String) -> void:
 if not _at_slot(id):return
 var slots=flight.avionics.world.devices
 var install:bool=not slots.online(id)
 var reason:String=slots.exchange(self,id,slots.FACTORY[id] if install else "")
 if reason!="":
  notify(DeckText.shortfall(self,id) if install and reason.ends_with(" module required") else DeckText.t(reason));return
 var reader=studio.readers[id]
 if install:reader.insert()
 if walker.is_on_floor() and not walker.is_moving:walker.gesture_at(reader.slot.global_position)
 if install and id in slots.POWER:
  var next:=DeckText.power_fault(flight.avionics,id)
  if next=="":next=DeckText.t(slots.instruction(flight.avionics,id))
  if next!="":notify(DeckText.name_for(id)+" · "+next);return
 notify(DeckText.t("%s online" if install else "%s offline · Module returned to inventory")%DeckText.name_for(id))

var pressing:=""
const TOUCH_PANELS=["computer","radio-scanner","workbench","refinery","wardrobe","galley","tank","sorter","cargo",
 "foundry","workroom","loading_bay","departures","port_service","survey_desk","island_depot",
 "field_desk","field_office","harbor_control","quay_freight","ferry_ticket","microscope",
 "bread_exchange","dairy_exchange","ore_exchange","fruit_exchange","catch_exchange"]
func _use_nearby() -> void:
 if not pressing.is_empty():return
 var id:=_station()
 if module_hold!="":
  if pointer_hold:_release_reader()
  return
 if not crew.bridge.guest and (Input.is_action_pressed("interact") or Input.is_action_pressed("field_interact")):
  if id=="cargo-slot" and flight.avionics.world.devices.online():
   _start_reader(false);return
  if id in studio.readers and _at_slot(id):
   _start_reader(false,id);return
 module_hold=""
 _touch_station()

func _touch_station() -> void:
 var id:=_station()
 if id.begins_with(study.PREFIX):study.interact(id);return
 if id.begins_with(day.PREFIX):
  day.use(id);return
 if id in studio.readers and _at_slot(id) and id!="wardrobe" and not crew.bridge.guest and not flight.avionics.world.devices.online(id):
  if id!="radio-scanner" or not training.trip.story.available():
   _exchange_module(id);return
 if (id in TOUCH_PANELS or studio.service.targets.has(id) or id.begins_with("fruit/")) and walker.can_explore() and not walker.is_moving and walker.is_on_floor() and is_instance_valid(walker.motion) and not walker.motor.crouched:
  var at=_station_target(id)
  if at is Vector3:
   if walker.equipment.definition!=null:kit.stow()
   walker.gesture_at(at)
   if walker.motion.gesturing():
    pressing=id
    return
 _interact()

func _panel_contact() -> void:
 if pressing.is_empty():return
 var nearby:=_station()
 var same_rack:=pressing in ["cargo","cargo-slot"] and nearby in ["cargo","cargo-slot"]
 if paused or editing or not walker.can_explore() or not walker.motion or not walker.motion.gesturing() or (nearby!=pressing and not same_rack):
  pressing=""
  return
 var player:AnimationPlayer=walker.motion.player
 if player.current_animation_position>=player.current_animation_length*.34:
  pressing=""
  _interact()

func _interact(quick_helm:=false) -> void:
 if speech.visible:return
 if lift_passage.active or hull_fit.moving:
  if not riding:notify(DeckText.t(lift_passage.WAIT))
  return
 if walker.helm_transfer.active:return
 if walker.seated:
  _leave_pilot()
  return
 prompts.clear_world()
 var station:=_station()
 if station==supper.STOP:supper.interact(self);return
 if station.begins_with(search_scene.PREFIX):search_scene.interact(self,station);return
 if station.begins_with(study.PREFIX):study.interact(station);return
 if station.begins_with(day.PREFIX):day.use(station);return
 if station.begins_with("lantern_"):
  flight.station_rooms[0].observatory.enter(self,station);return
 if station==companion.Port:companion.open();return
 if station==specialist.KEY:specialist.talk(self);return
 if crew.bridge.guest:
  if station=="dock_lift":crew.bridge.request_exit();return
  if station=="pilot":notify("Captain at the helm  ·  Take a side console");return
  if not outside and station not in ["crew_nav","crew_engine","rest","fighter-bay","lift"]:
   notify("Personal station  ·  Return to your ship in Field link");return
  if station=="fighter-bay" and crew.roster.size()!=4:notify("Fighter requires four crew");return
  if outside and station in ["ferry_pier","field_buggy","fold_in","port_service","departures","foundry","workroom","island_depot","loading_bay"]:
   notify("Return to your ship before starting a separate trip");return
 if station=="radio-scanner" and not flight.avionics.world.devices.online(station) and training.trip.story.available():
  training.trip.story.open_receiver();return
 if station in studio.readers and station!="wardrobe" and not flight.avionics.world.devices.online(station):
  notify(DeckText.shortfall(self,station));return
 if station=="reserve-bay":
  notify(preload("device_readout.gd").trd("Spare cradle · Vacant"));return
 if station=="splitter":
  walker.walking=false;walker.attend(null)
  computer.open_splitter();return
 if hull_fit.active and station=="cargo" and not flight.avionics.world.devices.online():
  notify(DeckText.shortfall(self,flight.avionics.world.devices.CARGO));return
 if station=="cargo-slot":station="cargo"
 if station=="cargo" and not flight.avionics.world.devices.online():
  var slots=flight.avionics.world.devices
  var error:String=slots.exchange(self,slots.CARGO,slots.MATRIX)
  if error!="":notify(DeckText.t(error))
  else:
   studio.service.reader.insert()
   notify(DeckText.t("Cargo online · Spatial compression active"))
  return
 if station.begins_with("orchard/"):
  orchard.interact(self,station.get_slice("/",1));return
 if station.begins_with("fruit/"):
  harvest.collect(self,station);return
 if station=="boardwalk":
  flight.market.interact();return
 if not outside and station!="" and kit.slot==kit.WAND:kit.stow()
 if station in ["crew_nav","crew_engine"]:
  crew.take(1+int(station=="crew_engine"));return
 if station=="fighter-bay" and crew.roster.size()==4 and not crew.captain:
  crew.take(3);return
 if flight.lodge and station in flight.lodge.counters:
  flight.lodge.interact(self,station);return
 if flight.research and station in flight.research.counters:
  flight.research.interact(self,station);return
 if flight.council and station in flight.council.counters:
  flight.council.interact(self,station);return
 if station.begins_with("neighbour/"):
  flight.atoll.chat(self,station);return
 if station.begins_with("atoll_seat/"):
  leisure=flight.atoll.rest_place(walker.global_position)
  if leisure:walker.rest_at(leisure)
  return
 if station=="fold_in":
  var source:=island_trail() as Machine
  fold_space=Fold.new()
  fold_space.open(self,source);return
 if station.begins_with("axis/"):
  fold_space.use(self,station.get_slice("/",1).to_int());return
 if station.begins_with("machine/"):
  var machine:=island_trail() as Machine
  kit.stow();machine.activate(self,machine.point(station));return
 if station=="rift_watch":echoes.watch.use(echoes);return
 if station=="rift":echoes.open();return
 if outside and station!="" and not station.begins_with("hare_") and station!="fish":kit.stow()
 match station:
  "ferry_gangway":
   var result:=passage_action("alight",flight.avionics.world.passage.leg,-1)
   if result!="":notify(FerryText.notice(result))
  "field_buggy":rover.mount()
  "field_office","field_desk":ferry_menu("field-status",true)
  "ferry_pier","ferry_ticket":
   if station=="ferry_pier" and not search_scene.hand_over(self,"reed"):return
   ferry_menu()
  "ferry_seat":
   leisure=ferry.seat;walker.rest_at(leisure)
  Ferry.Conductor.SIGN:Ferry.Conductor.start(ferry)
  "ferry_guest":
   var guest:=ferry.nearby_person()
   if guest:
    walker.acknowledge(guest.global_position+Vector3.UP)
    ferry.chat(guest)
  "passenger":
   var id:String=passengers.nearby(walker.position)
   if id!="":
    walker.acknowledge(passengers.guests[id].node.global_position+Vector3.UP)
    passengers.chat(passengers.guests[id])
  "rest":
   leisure=_rest_place()
   if leisure:walker.rest_at(leisure)
  "port_crew":
   var room=flight.station_rooms[visit_berth()]
   speech.port(room)
  "route_desk":
   var room=flight.station_rooms[visit_berth()]
   if flight.avionics.navigate_to(room.ROUTES[visit_berth()]):
    walker.gesture_at(room.to_global(room.ROUTE_DESK))
    notify(flight.avionics.reply)
  "microscope":survey.inspect()
  "stock_clerk":survey.talk.open(survey,flight.station_rooms.get(visit_berth()))
  "biologist":survey.open()
  "hare_tracks","hare_observe","hare_catch":hare.interact()
  "mine":mine.open()
  "garden":garden.open()
  "pit_lift","rim_lift":flight.kiln.ride(self,station)
  "call_dairy","call_fleece":flight.ranch.ring(self,station)
  "bread_exchange","dairy_exchange","ore_exchange","fruit_exchange","catch_exchange":
   walker.walking=false;walker.attend(null)
   computer.open_terminal();computer.open_service("news" if station=="bread_exchange" or computer.visiting() else "stock")
  "fish":fishing.open_shore()
  "tank":fishing.open_tank()
  "pilot":
   if editing:_edit(false)
   if quick_helm and not hull_fit.active:
    if walker.equipment.definition!=null:kit.stow()
    walker.sit();_helm_ready()
   elif _take_helm(quick_helm):
    if walker.equipment.definition!=null:kit.stow()
    _reset_helm_input()
   else:notify(walker.helm_transfer.BLOCKED)
  "foundry","workroom","harbor_control","quay_freight","port-drive","starboard-drive","switchboard","fuel-loop","shield-core","shift-core","island_depot","loading_bay","port_service","departures","survey_desk","computer","radio-scanner","sorter","cargo","economiser","capacitor","scanner","radiator","inductor","regulator","guest-seats","buggy-bay","fighter-bay":
   if station=="harbor_control":
    # The gesture ends a few frames after the original contact. Another
    # modal may have taken the captain's input in the meantime.
    if not menu_nav.surface().is_empty() or speech.dispatch():return
   walker.walking=false;walker.attend(null)
   if outside and visit_berth()!=flight.berth and station in ["loading_bay","port_service","departures","survey_desk"]:
    ferry_menu("stock" if station=="loading_bay" else "shift" if station=="port_service" else "ticket");return
   if station=="foundry":computer.open_deck_station("foundry")
   elif station=="port_service":computer.open_deck_station("yard-production" if flight.avionics.world.is_yard(computer.freight_port()) else "port-service")
   elif station in ["harbor_control","quay_freight"]:
    computer.open_terminal()
    computer.open_service("news" if station=="harbor_control" or computer.visiting() else "stock")
   elif station=="workroom":
    var b:Dictionary=flight.avionics.world.company.book
    if b.is_empty() or b.home==passage_site() or flight.avionics.world.workshop.office(flight.avionics.world,passage_site()):
     computer.open(computer.COMPANY,0)
    else:
     computer.open_terminal()
     computer.open_service("news" if computer.visiting() else "stock")
   elif station=="island_depot":computer.open_terminal()
   elif station=="loading_bay":computer.open_warehouse(true)
   elif station=="departures":computer.open_departures()
   elif station=="survey_desk":computer.open_survey_desk()
   elif station in ["guest-seats","buggy-bay","fighter-bay"]:computer.open_engineering(station)
   elif station in studio.machines.NAMES:computer.open_engineering(station)
   elif station=="radio-scanner":computer.open_receiver(true)
   elif station=="sorter":computer.open_sorter()
   elif station=="cargo":computer.open_hold()
   elif station in computer.KITS:computer.open_engineering(station)
   elif station=="computer":computer.open_workstation()
   else:computer.open(0,0)
   if not computer.visible:
    walker.walking=true;return
   status.hide();computer.show_hints()
   get_viewport().disable_3d=not (computer.engineering.visible and computer.engineering.compact())
   Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  "galley","mess":_open_galley(false)
  "workbench","refinery":
   if station=="workbench":studio.scan=2.4
   walker.walking=false;walker.attend(null);fabricator.open(station=="refinery")
   status.hide();prompts.actions(fabricator.action_hints())
   get_viewport().disable_3d=true
   Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  "wardrobe":
   fitting.enter()
   if avatar_client.looks_supported:parts.begin()
   else:cards.refresh()
  "trophies":
   walker.walking=false;walker.attend(null)
   trophies.open_gallery()
   status.hide();computer.show_hints();get_viewport().disable_3d=true
   Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  "cabin":
   if Time.get_ticks_msec()-avatar_client.stock_received_ms>5000:avatar_client.refresh_workshop()
   if shelf_choices.is_empty():
    notify(ShelfText.t("A flower from shore, a piece of ore or a keepsake from the Bazaar would fit here.","field-tools"))
   else:
    var next:=shelf_choices.find_custom(func(row):return row.id==store.shelf_id)+1
    var choice:Dictionary=shelf_choices[next] if next<shelf_choices.size() else {}
    if not store.select_specimen(rows,choice.get("id","")):notify(store.error)
    else:
     walker.gesture_at(studio.to_global(Studio.SHELF_POS))
     if choice.get("result_type")=="keepsake":notify(preload("bazaar_stamp/leaf.gd").t("Rook’s ticket punch · On display"))
     elif choice.is_empty():notify(ShelfText.t("The shelf is empty","field-tools"))
     else:notify(ShelfText.t("On display · %s","field-tools")%ShelfText.t(str(choice.sku).capitalize(),"goods"))
  "lift":
   if hull_fit.active:hull_fit.use_lift(self)
   else:_ride(studio.lift,Art.LOWER_Y if lift_destination_is_below() else 0.0)
  "dock_lift":
   if outside and not search_scene.hand_over(self,"lift"):return
   if outside and Footing.airlock(self):Footing.indoors(self,true)
   elif not outside and eva.in_space():eva.open()
   elif hull_fit.active:hull_fit.use_lift(self)
   elif flight.mode==flight.Mode.BERTH and not (outside and day.call_master()):_ride(studio.exit_lift,Art.LOWER_Y if outside else flight.GROUND_Y)


func fish_stock() -> Array:
 return facilities.results("aquarium")

func _owned_fish() -> Array:
 if not can_query_fish():return store.fish
 # After a lost transfer reply the server may already own the same instance.
 var stock:Array=store.fish.duplicate()
 var local_ids:Dictionary={}
 for row in stock:local_ids[row.id]=true
 for row in avatar_client.fish_tank+avatar_client.fish_bag:
  if not local_ids.has(row.id):
   stock.append(row);local_ids[row.id]=true
 return stock

func update_fish() -> void:
 studio.set_fish(fish_stock())
 if fishing.phase==fishing.Phase.AQUARIUM:fishing.refresh()
 if survey.visible and survey.is_inside_tree():survey.refresh_specimen()

func tank_full() -> bool:return studio.fish.size()>=Catch.TANK_LIMIT

func save_fish(next:Array) -> String:
 if not Catch.valid_stock(next):return "No space · move a fish first"
 var deed = Deeds.watch(self,"catch")
 var previous:Array=store.fish
 store.fish=next
 if not deed.save():
  store.fish=previous;return store.error if not store.error.is_empty() else "Could not save the livewell"
 update_fish()
 return ""

func sample_player() -> String:
 if profile.is_empty() or not is_instance_valid(avatar_client) or avatar_client.profile_id!=profile or avatar_client.inventory_profile!=profile:return ""
 return str(avatar_client.inventory.get("player_id",""))

func keep_sample(sku:String,day:int) -> String:
 var w=flight.avionics.world
 var before=w.life.snapshot()
 var site:int=passage_site()
 if w.PORTS.has(site):w.life.harvest(site,sku==hare.SKU,9 if sku==hare.SKU else (5 if sku in mine.ORES else 2))
 var problem:=store.record_harvest(rows,sku,day,sample_player())
 if problem!="":w.life.restore(before)
 if problem.is_empty():
  finds.sample(sku)
  var team=crew.bridge.field
  if garden.active and sku in garden.PLANTS:
   team.record(team.PLANT)
   if training.lesson=="garden" and training.pilot==profile:training._next()
  elif mine.active and sku in mine.ORES:team.record(team.ORE)
  elif sku==hare.SKU:team.record(team.TRACK)
  sync_samples()
 return problem

func sync_samples() -> void:
 if profile.is_empty() or avatar_client.profile_id!=profile or not avatar_client.supported:return
 if avatar_client.busy or not sample_retry.is_stopped() or not store.writable:return
 var player:=sample_player()
 if player=="" and store.shelf_probe()!="" and not avatar_client.notice.is_empty():
  sample_retry.start(30.0);return
 for catalogue:Array in [garden.PLANTS,mine.ORES,[hare.SKU]]:
  for sku in catalogue:
   var cargo:=store.field_cargo(sku)
   if not cargo.has(sku):continue
   var entry:Dictionary=cargo[sku]
   for value in entry.days:
    var day:=int(value)
    if day>garden.today():continue
    if player=="":
     if avatar_client.notice.is_empty():avatar_client.refresh_workshop()
     else:sample_retry.start(30.0)
     return
    var target:String=entry.get("targets",{}).get(str(day),"")
    if target!="" and target!=player:continue
    if rejected_harvests.has([player,sku,day]):continue
    if not avatar_client.supports_sample(sku):continue
    if target=="" and not store.bind_harvest(rows,sku,day,player):
     sample_retry.start(30.0);return
    avatar_client.store_sample(sku,day,profile)
    return

func sample_sent(batch:Array,item:String,issue:String) -> void:
 if batch[0]!=profile or avatar_client.profile_id!=profile:return
 if issue=="invalid_harvest_day":
  rejected_harvests[[batch[3],batch[1],batch[2]]]=true
 elif issue!="" or store.confirm_sample_transfer(rows,batch[1],batch[2],"" if batch[1]==hare.SKU else item)!="":
  sample_retry.start(30.0)

func fillet_catch()->String:
 var life=flight.avionics.world.life
 if life.pantry.get("fillet",0)>=life.CAP:return "Galley full · keep or release"
 var deed = Deeds.watch(self,"catch")
 var before=life.snapshot()
 life.pantry.fillet=life.pantry.get("fillet",0)+1
 var site:int=passage_site()
 if flight.avionics.world.PORTS.has(site):life.harvest(site,false,3)
 if not deed.save():life.restore(before);return "Could not save catch"
 finds.add("fillet","fish","Fresh fillet","Galley  /  Pantry","Your fillet’s in the galley pantry, ready to cook.")
 crew.bridge.field.record(crew.bridge.field.CATCH)
 return ""

func keep_fish(item:Dictionary) -> String:
 var next:Array=store.fish.duplicate(true)
 var kept:=item.duplicate()
 if can_export() and avatar_client.profile_id==profile and not avatar_client.fish_player.is_empty():
  kept.destination=avatar_client.fish_player
 next.append(kept)
 var w=flight.avionics.world
 var before=w.life.snapshot()
 var site:int=passage_site()
 if w.PORTS.has(site):w.life.harvest(site,false,3)
 var problem:=save_fish(next)
 if problem!="":w.life.restore(before)
 if problem.is_empty():
  crew.bridge.field.record(crew.bridge.field.CATCH)
  finds.add("fish/"+str(item.species),"fish",fishing.Shore.catch_title(self,item),"Cargo  /  Fish","Want this one in your tank? You can move it at the aquarium.")
  sync_catches()
  walker.react("succeed")
 return problem

func release_fish(id:String) -> String:
 var next:Array=store.fish.filter(func(row):return row.id!=id or row.place!="bag")
 if next.size()==store.fish.size():return "Fish unavailable"
 return save_fish(next)

func move_fish(id:String,place:String) -> String:
 if place=="tank" and tank_full():return "Aquarium full"
 var next:Array=store.fish.duplicate(true)
 for item in next:
  if item.id==id and item.place!="sending" and place in ["tank","bag"]:
   item.place=place
   var problem:=save_fish(next)
   if problem.is_empty() and place=="bag":sync_catches.call_deferred()
   return problem
 return "Fish unavailable"

func can_export() -> bool:
 return can_query_fish() and avatar_client.fish_ready

func can_query_fish() -> bool:
 return not profile.is_empty() and is_instance_valid(avatar_client) and avatar_client.fish_supported

func sync_catches() -> void:
 if not can_query_fish() or avatar_client.profile_id!=profile or not store.writable:return
 if avatar_client.fish_busy or not fish_retry.is_stopped():return
 for fish in store.fish:
  if fish.place=="tank":continue
  if not can_export():
   if avatar_client.fish_error.is_empty():avatar_client.read_fish()
   else:fish_retry.start(30.0)
   return
  if avatar_client.fish_player.is_empty():return
  if fish.get("destination",avatar_client.fish_player)!=avatar_client.fish_player:continue
  if fish.place!="sending" or not fish.has("destination"):
   var next:Array=store.fish.duplicate(true)
   for row in next:
    if row.id==fish.id:
     row.place="sending";row.destination=avatar_client.fish_player;break
   var problem:=save_fish(next)
   if not problem.is_empty():
    fishing.outcome=problem;fish_retry.start(30.0);return
  avatar_client.send_fish(fish,profile)
  return

func retry_catches() -> void:
 if not can_query_fish() or avatar_client.profile_id!=profile:return
 if not avatar_client.fish_ready and not avatar_client.fish_busy:avatar_client.read_fish()
 else:sync_catches()

func fish_sent(owner:String,id:String,problem:String) -> void:
 if owner!=profile:return
 var limited:=problem=="Daily Landing Limit"
 if problem.is_empty():
  var remaining:Array=store.fish.filter(func(row):return row.id!=id)
  problem=save_fish(remaining)
 elif limited:
  var kept:Array=store.fish.duplicate(true)
  for fish in kept:
   if fish.id==id:fish.place="bag";break
  save_fish(kept)
 if problem.is_empty():
  fishing.outcome="Added to inventory · Fishing"
  sync_catches()
  if not avatar_client.fish_busy:avatar_client.read_fish()
 else:
  fishing.outcome="Daily catch limit · saved aboard" if limited else "Catch saved aboard · inventory sync pending"
  if problem=="Identity Changed":avatar_client.fish_ready=false
  fish_retry.start(3600.0 if limited else 30.0)
 fishing.refresh()

func _finish_exit(code:=0) -> void:
 if closing:return
 crew.bridge.return_home()
 if eva.active:eva.finish()
 closing=true
 crew.leave()
 await crew.net.shutdown()
 await region_session.close()
 if DisplayServer.get_name()=="headless":
  get_tree().quit(code);return
 var shutdown=preload("res://scripts/ship_shutdown.gd").new()
 get_tree().root.add_child(shutdown);shutdown.begin(self,code)

func _save_for_exit() -> bool:
 # A changed draft already commits the complete Home through the pilot.
 if day.desk.dressing.pending():return day.desk.dressing.flush(day.desk)
 return store.save(rows)

func _quit(update:=false) -> void:
 if closing:return
 speech.interrupt()
 if _save_for_exit():
  _finish_exit(menu.daily.RESTART if update and menu.daily.build>0 else 0)
  return
 # Start replaces the campus page even if the game was already paused.
 if not day.desk.kind.is_empty():day.desk.dismiss()
 _pause(true)
 save_problem.text=store.error if not store.error.is_empty() else "Could not save your ship."
 save_problem.show()
 menu.return_index=0
 discard_exit.show();menu.build("root")

var market_sheet
var speech=preload("res://scripts/conversations/talk.gd").new()
var menu_nav=preload("res://scripts/menu_pad.gd").new()
var clan_visit
const ClanVisit=preload("clan_crossing.gd")

const CLAN_CROSSING:=4.0
var clan_course:=0.
var crossing_panel:PanelContainer
var crossing_meter:ProgressBar
var crossing_text:Label

func clan_interlock() -> String:
 if clan_visit:return "Already visiting a space"
 if flight.remote_helm or crew.bridge.guest:return "Return to your own ship first"
 if outside or riding or walker.seated or eva.active or fighter.active or rover.driving:return "Use the ship computer on board"
 if computer.terminal>=0 or computer.portable:return "Visit the ship computer"
 if flight.mode not in [flight.Mode.BERTH,flight.Mode.FLYING]:return "Wait for landing or departure"
 if flight.avionics.charge>0 or flight.avionics.transit>0:return "Wait for shift drive"
 if flight.autopilot.active():return "Finish or cancel the current route"
 if not FileAccess.file_exists(ClanVisit.SOURCE):return "Install the Bazaar content pack"
 return ""

func start_clan_course() -> void:
 if clan_course>0 or not computer.visible:return
 var reason:=clan_interlock()
 if reason!="":computer.notice.text=reason;return
 if not crossing_panel:
  var ui=preload("res://addons/avatar/deck_ui.gd")
  crossing_panel=PanelContainer.new()
  computer.add_child(crossing_panel)
  crossing_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
  crossing_panel.mouse_filter=Control.MOUSE_FILTER_STOP
  ui.panel(crossing_panel)
  var center:=CenterContainer.new();crossing_panel.add_child(center)
  var box:=VBoxContainer.new();center.add_child(box)
  box.custom_minimum_size.x=420;box.add_theme_constant_override("separation",18)
  var title:=Label.new();title.text="Clan Bazaar   /   Autopilot";title.add_theme_font_size_override("font_size",24)
  box.add_child(title);ui.heading(title,"course")
  crossing_text=Label.new();box.add_child(crossing_text)
  crossing_meter=ProgressBar.new();crossing_meter.custom_minimum_size.y=10;crossing_meter.show_percentage=false
  box.add_child(crossing_meter);ui.meter(crossing_meter)
  var cancel:=Button.new();cancel.text="Cancel autopilot";box.add_child(cancel)
  ui.button(cancel,"back");cancel.pressed.connect(cancel_clan_course)
 crossing_panel.show();crossing_panel.move_to_front()
 clan_course=CLAN_CROSSING
 crossing_text.text="Securing departure point…";crossing_meter.value=0
 flight.throttle=0;flight.avionics.cruise=false

func cancel_clan_course(reason:="Transit cancelled") -> void:
 clan_course=0
 if crossing_panel:crossing_panel.hide()
 if computer.visible:computer.notice.text=reason

func tick_clan_course(delta:float) -> void:
 var reason:=clan_interlock()
 if not computer.visible or reason!="":cancel_clan_course(reason);return
 if flight.mode==flight.Mode.FLYING and flight.velocity.length()>.1:
  crossing_text.text="Stabilizing ship…";return
 clan_course=maxf(0,clan_course-delta)
 crossing_meter.value=100*(1-clan_course/CLAN_CROSSING)
 crossing_text.text="Plotting private passage…" if clan_course>2 else "Locking return point…"
 if clan_course>0:return
 crossing_panel.hide()
 if not store.save(rows):
  computer.notice.text="Could not save ship";return
 var destination=load(ClanVisit.SOURCE)
 if not destination or not destination.can_instantiate():
  computer.notice.text="Clan destination unavailable";return
 clan_visit=ClanVisit.new()
 add_child(clan_visit)
 move_child(menu_nav,-1)
 clan_visit.board(self,destination.new())

func _notification(what:int) -> void:
 if not cabin_ready:return
 if clan_visit and what==NOTIFICATION_WM_CLOSE_REQUEST:
  clan_visit.space.depart();return
 if what==NOTIFICATION_WM_CLOSE_REQUEST:_quit()
 elif what==NOTIFICATION_APPLICATION_FOCUS_OUT and not suspended_for_focus:
  _cancel_rack_use()
  # Home and Quick Apps can cover any station or the helm. Freeze that exact
  # activity rather than opening the local Start menu and closing the station.
  study.suspend();weapons.suspend()
  contact_ring.reset();foot.reset();kit.cancel_use()
  prompts.clear_world();eva.ready_tool=false;eva.neutral=true
  restore_pointer_capture=Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
  if restore_pointer_capture:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  suspended_for_focus=true; sound.suspend(true)
  day.desk.stand()
  day.trial.pause(true)
  if walker.seated:stand_timer=-1;modifier=false;wait_neutral=true
  walker.require_neutral=true
  get_tree().paused=true
  Engine.max_fps=10
 elif what==NOTIFICATION_APPLICATION_FOCUS_IN and suspended_for_focus:
  suspended_for_focus=false
  day.trial.pause(paused)
  if restore_pointer_capture:_restore_window_pointer.call_deferred()
  if not profile.is_empty():avatar_client.refresh_workshop()
  get_tree().paused=paused
  Engine.max_fps=preferences.values.get("Frame limit",60)

func _restore_window_pointer() -> void:
 if not restore_pointer_capture or suspended_for_focus:return
 restore_pointer_capture=false
 if not paused and not picture_picker.visible and get_window().has_focus():
  Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
 supper.clear()
 search_scene.clear()
 study.clear()
 weapons.clear()
 if picture_thread.is_started():picture_thread.wait_to_finish()
 pictures.discard_unused(store,undo_rows,rows)
 hull_fit.dispose()

# Prepare the shore material variants under the opaque boarding screen.
# Move only a spare camera. No flight reset, pilot teleport or site visit.
const BoardingGraphics=preload("res://scripts/boarding_graphics.gd")
func prepare_shore(display) -> void:
 if not display or display.compatibility or DisplayServer.get_name()=="headless":return
 # A software renderer has no reusable hardware pipeline cache. Let it
 # draw terrain on demand instead of rasterising a hidden island on entry.
 if RenderingServer.get_video_adapter_type()==RenderingDevice.DEVICE_TYPE_CPU:return
 var vp:=get_viewport()
 var token:=BoardingGraphics.key(display,vp)
 if BoardingGraphics.cached(token):return
 var old:=vp.get_camera_3d()
 if not old:return
 var camera:=Camera3D.new()
 boarding_stage="Preparing island graphics"
 camera.fov=old.fov
 camera.near=old.near
 camera.far=old.far
 add_child(camera)
 var shore:Vector3=flight.BERTHS[1]+Vector3.UP*flight.GROUND_Y
 camera.global_transform=flight.global_transform*Transform3D(flight.dock_basis(1),shore)
 camera.translate_object_local(Vector3(0,1.65,-6.0))
 camera.make_current()
 # Instance the SDK coat, skinned mesh and contact shader together. This
 # display specimen has no game state, collision, scanner ID or reward hooks.
 var sample:=preload("res://addons/avatar/fauna/habitat.gd").new()
 camera.add_child(sample)
 sample.position=Vector3(0,-.65,-2.5)
 var sites:Array[Vector3]=[Vector3.LEFT*.42,Vector3.RIGHT*.42,Vector3.BACK*.5]
 sample.populate("boarding",wildlife.species("orchard","seeds"),"seeds",3.,sites,2,.0)
 var original:=vp.scaling_3d_scale
 var hidden:=not visible
 show()
 flight.update_air(shore)
 var scales:=[original]
 if display.handheld and display.values["Adaptive resolution"]!="Off":
  if original==1.:scales.append(.85)
  elif display.values["Render scale"]==display.AUTO_SCALE:scales.append(1.)
 for scale_factor in scales:
  if not is_equal_approx(vp.scaling_3d_scale,scale_factor):vp.scaling_3d_scale=scale_factor
  camera.global_basis=flight.global_basis*flight.dock_basis(1)*Basis.from_euler(Vector3(-.16,0,0))
  await RenderingServer.frame_post_draw
 if not is_equal_approx(vp.scaling_3d_scale,original):vp.scaling_3d_scale=original
 flight.update_air()
 old.make_current()
 camera.queue_free()
 if hidden:hide()
 BoardingGraphics.completed(token)
