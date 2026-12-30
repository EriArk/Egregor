# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One silent transition surface spanning the cut to the dressing book.
## Watch animates the actual harbour; it has no access to course events.
const Watch = preload("../arrival_art/watch.gd")
const Controls = preload("../arrival_art/watch_controls.gd")
const Voice = preload("../quay_speech/murmur.gd")
var elapsed := 0.
var watch: Watch
var keys: Controls
var fade: ColorRect
var voice: Voice
var _cue := ""
var _prior_mouse := -1
var _cut := false
var _cooldown := 0.
var _hud := true


# Boarding can release its canvas after draw, before our first physics
# tick. Cover the parked walker’s camera as soon as the island is attached.
# Bind the real lens, controls, audio and input only once admission is ready.
func cover(layer: Node) -> void:
	if is_instance_valid(fade):
		fade.color.a = 1.
		fade.show()
		return
	fade = ColorRect.new()
	fade.name = "ArrivalFade"
	fade.color = Color("072434")
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade)


func mount(h, layer: Node, replay := false) -> void:
	if is_instance_valid(keys):
		return
	_hud = h.game_hud.visible and not h.paused
	_prior_mouse = Input.mouse_mode
	cover(layer)
	keys = Controls.new()
	keys.name = "ArrivalCaptions"
	layer.add_child(keys)
	keys.bind(h)
	voice = Voice.new()
	keys.add_child(voice)
	voice.bind(h,replay)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func intro(h, isle) -> bool:
	mount(h,h.speech.get_parent())
	keys.bind(h)
	fade.show()
	fade.color.a = 1.
	h.game_hud.hide()
	h.walker.visual.hide()
	elapsed = 0.
	_cut = false
	_cooldown = .22
	watch = Watch.new()
	return watch.begin(h,isle)


func line(h, seconds: float, dt: float) -> void:
	keys.at(seconds,false)
	var caption := keys.caption(seconds)
	var cue: String = caption.get("text","")
	voice.level = float(h.preferences.values.get("Character voices",90))*.01
	if cue != _cue:
		voice.stop()
		_cue = cue
		if not cue.is_empty():
			var role := "portal" if seconds < 32.5 else "reception"
			voice.start("academy_day/"+role,cue,"warm",-1,"Citizen")
	if not cue.is_empty():
		voice.tick(dt)


func tick(h, dt: float) -> bool:
	elapsed += dt
	_cooldown = maxf(0.,_cooldown-dt)
	var quiet: bool = float(h.preferences.values.get("Effect intensity",100)) <= 35.
	h.walker.visual.hide()
	watch.step(elapsed,quiet)
	var opening := 1. - smoothstep(0.,.57,elapsed)
	var leaving := smoothstep(Watch.DURATION-.86,Watch.DURATION,elapsed)
	fade.color.a = maxf(opening,leaving)
	line(h,elapsed,dt)
	return _cut or elapsed >= Watch.DURATION


func book(h) -> void:
	mount(h,h.speech.get_parent())
	stop_watch()
	h.walker.visual.hide()
	h.game_hud.hide()
	keys.hide()
	fade.hide()


func arrival(h) -> void:
	mount(h,h.speech.get_parent())
	stop_watch()
	_cut = false
	_cooldown = .16
	keys.at(0.,true)
	fade.hide()
	h.game_hud.hide()
	h.walker.visual.show()


func moving(h, dt: float) -> bool:
	h.game_hud.hide()
	_cooldown = maxf(0.,_cooldown-dt)
	return _cut


func handle(event: InputEvent) -> void:
	if is_instance_valid(keys) and _cooldown <= 0. and keys.handle(event):
		_cut = true


func stop_watch() -> void:
	if watch:
		watch.finish()
		watch = null
	if is_instance_valid(voice):
		voice.stop()
	_cue = ""


func finish(h) -> void:
	stop_watch()
	if is_instance_valid(keys):
		keys.finish()
		keys.queue_free()
		if _hud and not h.paused:
			h.game_hud.show()
		if _prior_mouse >= 0 and not h.paused and DisplayServer.get_name() != "headless":
			Input.mouse_mode = _prior_mouse as Input.MouseMode
	if is_instance_valid(fade):
		fade.hide()
		fade.queue_free()
	keys = null
	voice = null
	fade = null
	elapsed = 0.
	_cooldown = 0.
	_cut = false
	_prior_mouse = -1
