# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Settings owns the pause. The replay owns only its SubViewport, a voice
## and controls. Never open a course, install an actor or move a live camera.
const Replay = preload("watch_replay.gd")
const Roll = preload("../nearshore/first_light.gd")
const L = preload("../game_language.gd")
var film: Replay
var roll: Roll
var _return := ""
var _focus: Control
var _guard := 0.

func active() -> bool:
	return film != null


func start(menu) -> void:
	if active(): return
	var h = menu.ship
	film = Replay.new()
	if not film.begin(h,menu):
		film = null
		h.notify(L.t("The introduction could not start.","watch-controls"))
		return
	_return = menu.page
	_focus = menu.get_viewport().gui_get_focus_owner()
	if _return == "desktop":
		menu.desktop_settings.hide()
	else:
		menu.card.hide()
	menu.page = "intro"
	_guard = .18
	roll = Roll.new()
	roll.mount(h,menu,true)


func handle(menu, event: InputEvent) -> void:
	if not active() or menu.ship.suspended_for_focus: return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("cancel_ship") \
			or event.is_action_pressed("pause_ship"):
		close(menu)
		return
	if _guard <= 0. and roll.keys.handle(event): close(menu)


func update(menu, dt: float) -> void:
	var h = menu.ship
	if not active(): return
	if not h.paused or not menu.is_visible_in_tree() or h.closing or menu.page != "intro":
		close(menu,false)
		return
	if h.suspended_for_focus: return
	_guard = maxf(0.,_guard-dt)
	var step := clampf(dt,0.,.1)
	if not film.step(step):
		var interrupted := film.elapsed < Replay.DURATION
		close(menu)
		if interrupted: h.notify(L.t("The introduction could not start.","watch-controls"))
		return
	if not film.ready: return
	roll.line(h,film.elapsed,step)
	roll.fade.color.a = maxf(1.-smoothstep(0.,.57,film.elapsed),smoothstep(Replay.DURATION-.86,Replay.DURATION,film.elapsed))


func close(menu, restoring := true) -> void:
	if not active(): return
	film.finish()
	film = null
	roll.finish(menu.ship)
	roll = null
	if restoring and menu.ship.paused and menu.page == "intro":
		menu.page = _return
		if _return == "desktop":
			menu.desktop_settings.show()
		else:
			menu.card.show()
		if is_instance_valid(_focus) and _focus.is_visible_in_tree():
			_focus.grab_focus()
	_focus = null
	_return = ""
