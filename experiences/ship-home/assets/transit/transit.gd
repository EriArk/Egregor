# SPDX-License-Identifier: GPL-3.0-or-later
extends CanvasLayer
const L=preload("res://scripts/game_language.gd")

static func _t(text:String) -> String:
	return L.t(text,"transit") if ProjectSettings.get_setting("application/egregore/desktop",false) else text

const GAME := "res://main.tscn"
const Party = preload("party.gd")
# Load the approach hull before prefetch starts. An immediate Play must not
# block the render thread on a GLB currently being loaded by the cabin worker.
const Flight = preload("flight.gd")
@export var destination: String
@export var location: String
@export var accent: Color
var screen: Control
var flight: SubViewportContainer
var artwork: TextureRect
var kicker: Label
var title: Label
var hint: Label
var credit: Label
var picture := "res://assets/transit/arrival.jpg"
var game: Node
var phase := ""
var flight_frames := 0
var since := 0
var attached_at := 0
var avatar_wait_started := -1
var party := Party.new()
var attach_pending := false
var arrival_generation := 0
var revealing := false
var cabin_attached := false

# Standalone can request the scene while the title is up. Share one engine
# job across the scene change, including the case where Play wins the race.
static var loader:=Thread.new()
static var imports:Array[Thread]=[]

static func prepare() -> Error:
	if loader.is_started():return OK
	var result:=loader.start(ResourceLoader.load.bind(GAME,"PackedScene"))
	if result==OK:guard_import(loader)
	return result

# Background resource loads can wait for the render thread. Keep pumping
# frames on window close, Quit and updater restarts until that work is done.
static func guard_import(job:Thread) -> void:
	var tree:=Engine.get_main_loop() as SceneTree
	if not tree.auto_accept_quit and imports.is_empty():return
	if not imports.has(job):imports.append(job)
	if not tree.auto_accept_quit:return
	tree.auto_accept_quit=false
	tree.root.close_requested.connect(request_exit)
	while not imports.is_empty():
		await tree.process_frame
		for i in range(imports.size()-1,-1,-1):
			if not imports[i].is_alive():imports.remove_at(i)
	tree.root.close_requested.disconnect(request_exit)
	# After boarding, Home owns the close event and saves before quitting.
	if not (tree.current_scene and tree.current_scene.get("cabin_ready")):
		tree.auto_accept_quit=true

static func request_exit(code:=0) -> void:
	var tree:=Engine.get_main_loop() as SceneTree
	while loader.is_alive() or not imports.is_empty():await tree.process_frame
	tree.quit(code)

static func take_scene() -> PackedScene:
	if not loader.is_started() or loader.is_alive():return null
	return loader.wait_to_finish() as PackedScene

func _exit_tree() -> void:
	take_scene()

func _ready() -> void:
	layer=120
	process_mode=Node.PROCESS_MODE_ALWAYS
	_begin_flight()
	if OS.get_environment("OCTOFOX_SHIP_LAUNCH").is_empty():
		_boarding_error()
		return
	if prepare()!=OK:_load_error()

func _begin_flight() -> void:
	arrival_generation+=1
	revealing=false
	if screen==null:
		screen=ColorRect.new()
		screen.color=Color("101626")
		add_child(screen)
		if ProjectSettings.get_setting("application/egregore/desktop",false):L.apply_font(screen)
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		flight=Flight.new()
		screen.add_child(flight)
		flight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		artwork=TextureRect.new()
		screen.add_child(artwork)
		artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		artwork.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		artwork.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var shade:=TextureRect.new()
		var fade:=GradientTexture2D.new()
		fade.gradient=Gradient.new()
		fade.gradient.colors=PackedColorArray([Color("080e1a00"),Color("080e1af5")])
		fade.fill_from=Vector2(.5,.48)
		fade.fill_to=Vector2(.5,1.02)
		shade.texture=fade
		screen.add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		kicker=_label(13,32,-131)
		title=_label(36,30,-113)
		hint=_label(15,32,-53)
		credit=_label(13,0,-40)
		credit.anchor_left=1
		credit.offset_left=-165
		credit.offset_right=-28
		credit.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		credit.text=_t("Made with Godot")
	flight.show()
	flight.set_process(true)
	flight.space.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	artwork.hide()
	kicker.text="E G R E G O R E"
	kicker.modulate=Color("b5e9e1")
	title.text=_t(destination)
	hint.text=_t("Left stick  /  arrows     ·     Steer")
	phase="flight"
	flight_frames=0
	since=Time.get_ticks_msec()
	set_process_input(true)
	if game:game.set_transit_controls(true)

func _label(font_size: int, left: int, top: int) -> Label:
	var label:=Label.new()
	screen.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	label.offset_left=left
	label.offset_top=top
	label.offset_bottom=top+font_size*1.5
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_shadow_color",Color("101828"))
	label.add_theme_constant_override("shadow_offset_y",1)
	return label

func _process(delta: float) -> void:
	var now:=Time.get_ticks_msec()
	var flying:=phase=="flight"
	if flying:flight_frames+=1
	if party.bridge:
		party.tick(delta,flying,flight.drift if flying else Vector2.ZERO)
		if flying:flight.set_party(party.roster,party.own,party.poses)
	if phase in ["error","boarding-error","idle"]:return
	if not game:
		if attach_pending:return
		if not loader.is_alive():
			attach_pending=true
			_attach_game.call_deferred()
		return
	# Show the arrival artwork while fitting out the local docks. Admission,
	# avatar checks and the first covered camera frame still gate input.
	if not game.cabin_ready:
		var stage:String=game.boarding_stage
		if not game.flight.assembling.is_empty():stage=game.flight.assembling
		if flying and game.flight.chart_ready and _approach_complete(now):_arrive()
		hint.text=_t(stage)+(_t("     ·     Left stick / arrows to steer") if phase=="flight" else "")
		return
	if not cabin_attached:
		cabin_attached=true
		_bind_game()
		if phase=="flight":hint.text=_t("Left stick  /  arrows     ·     Steer")
		else:hint.text=_t("Preparing your character…")
	if phase=="flight" and _approach_complete(now):
		_arrive()
	elif phase=="arrival" and now-since>=850:
		if game.transit_boarding_ready():
			# The first covered frame can spend seconds compiling shaders.
			# Allow the avatar service its own interval after SDK admission.
			if avatar_wait_started<0:avatar_wait_started=now
			# The fallback is for an acknowledged but unavailable avatar.
			# Never reveal a placeholder while the subscription is still in flight.
			if game.transit_avatar_ready() or (now-avatar_wait_started>=10000 and not game.avatar_client.awaiting_avatar()):
				_reveal()
		elif not game.avatar_client.active or now-attached_at>=game.avatar_client.boarding_timeout_ms:
			_boarding_error()

func _approach_complete(now:int) -> bool:
	return flight_frames>=12 and now-since>=(4500 if not party.own.is_empty() else 2100)

func _attach_game() -> void:
	var scene:=take_scene()
	if not scene:
		_load_error()
		return
	game=scene.instantiate()
	game.staged_start=true
	# A staged build may finish between process and draw. Hold input from the
	# outset, including the frame before _bind_game can configure the walker.
	game.transit_locked=true
	game.hide()
	get_tree().root.add_child(game)
	get_tree().current_scene=game
	get_tree().root.move_child(self,-1)
	game.tree_exiting.connect(queue_free)

func _bind_game() -> void:
	game.show()
	game.set_transit_controls(true)
	attached_at=Time.get_ticks_msec()
	var session:Node=game.transit_session()
	if session:
		party.bind(session)
		party.bridge.session_ready.connect(_on_session)
		if not party.bridge.session.is_empty():_on_session(false)

func _on_session(_host: bool) -> void:
	party.admit()
	if party.own.is_empty():return
	_begin_flight()

func _arrive() -> void:
	phase="arrival"
	since=Time.get_ticks_msec()
	flight.hide()
	flight.set_process(false)
	flight.space.render_target_update_mode=SubViewport.UPDATE_DISABLED
	artwork.texture=load(picture)
	artwork.show()
	kicker.text=_t(destination).to_upper()
	kicker.modulate=accent
	title.text=_t(location)
	hint.text=_t("Arriving…") if game.transit_avatar_ready() else _t("Preparing your character…")

func _reveal() -> void:
	if revealing:return
	revealing=true
	var generation:=arrival_generation
	# The scene and its camera draw behind the canvas while game input stays locked.
	if DisplayServer.get_name()=="headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	if generation!=arrival_generation or phase!="arrival" or not is_instance_valid(game):return
	if not game.transit_boarding_ready():
		_boarding_error()
		return
	game.set_transit_controls(false)
	screen.queue_free()
	screen=null
	flight=null
	phase="idle"
	set_process_input(false)
	# Keep the small lobby listener for a session admitted from the game's menu.
	print("Egregore arrival complete: ",destination)
	if not party.bridge:queue_free()

func _boarding_error() -> void:
	phase="boarding-error"
	title.text=_t("Ship sign-in required")
	hint.text=_t("Open your ship from OctoFox OS after signing in with Fluxer.   ·   A / Enter to exit")
	set_process(false)
	flight.hide()
	flight.space.render_target_update_mode=SubViewport.UPDATE_DISABLED

func _load_error() -> void:
	phase="error"
	title.text=_t("Could not load %s")%_t(destination)
	hint.text=_t("A / Enter to retry")
	push_error(title.text)

func _input(event: InputEvent) -> void:
	if phase=="idle":return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_accept"):
		if phase=="error":get_tree().reload_current_scene()
		elif phase=="boarding-error":get_tree().quit()
