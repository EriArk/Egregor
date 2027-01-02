# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Shared by the ship computer and the field radio. Normal held buttons, touch and
## MenuPointer pass through the same task, with no input in the world.
const Job = preload("dock_repair.gd")
const Places = preload("../school_map/words.gd")
const Loom = Job.Loom
const P = preload("../world_paper.gd")
const Pointer = preload("../menu_pointer.gd")
const ORIGIN := Vector2(111, 206)
const PITCH := 94.
const BACK := -2
const NEXT := -3
const GUIDE := Rect2(780, 254, 401, 135)
const DISPLAY := Rect2(780, 406, 401, 94)
var pc
var job := Job.new()
var grid: Loom
var focus := 0
var epoch := 0
var _paid := ""
var _failure := ""
var _pressed := -1
var _contact := Vector2i.ZERO
var _hover := -1
var _spun := -1
var _motion := 0.
signal radio_closed(note: String)
var _radio := false
var _place := ""

func setup(computer) -> void:
	pc = computer
	hide()
	mouse_filter = MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	set_process(false)

func begin(offer: Dictionary, radio := false) -> bool:
	if visible or (not radio and (not pc.visible or not pc.sheet.visible)):
		return false
	if radio != (offer.get("scope", {}).get("origin", {}).get("kind") == "echo") or not job.begin(pc, offer):
		return false
	_place = Places.port_name(offer.site)
	grid = job.work
	_paid = ""
	_failure = ""
	_radio = radio
	if not radio:
		pc.sheet.hide()
	show()
	_face()
	return true

func _face() -> void:
	epoch += 1
	_pressed = -1
	_hover = -1
	_spun = -1
	_motion = 0.
	focus = grid.socket + 1
	while grid.pins[focus] == 15:
		focus += 1
	queue_redraw()

func _exit_tree() -> void:
	job.cancel()

func clear() -> void:
	if not visible:
		return
	job.cancel()
	grid = null
	set_process(false)
	hide()
	if not _radio:
		pc.sheet.show()

func back(note := "") -> void:
	if not visible:
		return
	clear()
	if _radio:
		radio_closed.emit(note)
	else:
		pc.refresh()
		if not note.is_empty():
			pc.notice.text = note

func watch() -> void:
	if visible and _paid.is_empty() and not job.current(pc):
		back(Job.t("The work order changed. Check the board again."))

func _complete() -> bool:
	return grid.live == Loom.COUNT

func _deliver() -> void:
	if not _paid.is_empty():
		back()
		return
	if not _complete():
		return
	if not grid.verified:
		if not grid.test_line():
			return
		if not grid.verified:
			_face()
			pc.ship.sound.cue("relay", -11., 1.2)
			return
	var result := job.finish(pc)
	epoch += 1
	_pressed = -1
	_hover = -1
	if result.ok:
		_paid = result.receipt.measure
		_failure = ""
		pc.ship.sound.cue("freight", -12., 1.1)
	elif result.reason == "save":
		_failure = Job.t("Couldn’t save. Your work is still here. Try again.")
	else:
		watch()
	queue_redraw()

func _turn(cell: int) -> void:
	if not visible or _complete() or not job.current(pc):
		return
	focus = cell
	var before := grid.live
	if grid.turn(cell):
		_spun = cell
		_motion = .12
		set_process(true)
		if _complete():
			epoch += 1
			pc.ship.sound.cue("clear", -14., 1.06)
		elif grid.live > before:
			pc.ship.sound.cue("relay", -16., 1. + .012 * grid.live)
		else:
			pc.ship.sound.cue("toggle", -16., .96)
	queue_redraw()

func _process(dt: float) -> void:
	_motion = maxf(0., _motion - dt)
	queue_redraw()
	if _motion == 0.:
		set_process(false)

func handle(e: InputEvent) -> void:
	if not visible or not e.is_pressed() or e.is_echo():
		return
	_pressed = -1
	_hover = -1
	if e.is_action_pressed("cancel_ship") or e.is_action_pressed("ui_cancel"):
		back()
	elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact"):
		if _complete():
			_deliver()
		else:
			_turn(focus)
	elif not _complete():
		for side in 4:
			if e.is_action_pressed(["ui_up","ui_right","ui_down","ui_left"][side], true):
				var next := Loom.neighbour(focus, side)
				if next >= 0:
					focus = next
					queue_redraw()
				break

func radio_input(event: InputEvent) -> void:
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		_gui_input(make_input_local(event))
	elif event.is_action_pressed("quick_ship"):
		back()
	else:
		handle(event)

func _hit(point: Vector2) -> int:
	if P.BACK_HIT.has_point(point):
		return BACK
	if _complete():
		return NEXT if P.ACTION.has_point(point) else -1
	if Rect2(ORIGIN, PITCH * Vector2(Loom.WIDTH, Loom.HEIGHT)).has_point(point):
		var p := Vector2i((point - ORIGIN) / PITCH)
		return p.x + p.y * Loom.WIDTH
	return -1

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_PAUSED, NOTIFICATION_VISIBILITY_CHANGED]:
		_pressed = -1
		_hover = -1

func _gui_input(e: InputEvent) -> void:
	if not visible or e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if not (e is InputEventMouseButton or e is InputEventMouseMotion or e is InputEventScreenTouch or e is InputEventScreenDrag):
		return
	if e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_LEFT:
		return
	if not _radio:
		accept_event()
	var who := Vector2i(e.device, e.index if e is InputEventScreenTouch or e is InputEventScreenDrag else -1)
	if _pressed != -1 and who != _contact:
		return
	var hit := _hit(e.position)
	if hit != _hover:
		_hover = hit
		mouse_default_cursor_shape = CURSOR_ARROW if hit == -1 else CURSOR_POINTING_HAND
		queue_redraw()
	if e is InputEventMouseMotion or e is InputEventScreenDrag:
		if hit != _pressed:
			_pressed = -1
		return
	if e.pressed:
		_pressed = hit
		_contact = who
		queue_redraw()
		return
	var was := _pressed
	_pressed = -1
	if was == -1 or hit != was or e.canceled:
		return
	if hit == BACK:
		back()
	elif hit == NEXT:
		_deliver()
	else:
		_turn(hit)

func _legend() -> void:
	var keys = pc.ship.prompts
	if keys.touch:
		return
	var pad: bool = keys.legend_pad()
	var aim := Pointer.steering()
	var hints := []
	if not _complete() and not aim:
		hints.append([keys.glyph("grid"), Job.t("Move"), false])
	var verb := Job.t("Continue") if _complete() else Job.t("Turn")
	if aim:
		verb = Job.L.t("Click", "notebook")
	hints.append([keys.menu_key(true) if pad else "Enter", verb, pad])
	hints.append([keys.menu_key(false) if pad else "Esc", Job.L.t("Back", "notebook"), pad])
	P.legend(self, hints)

func _terminal(i: int, aim: bool) -> void:
	var centre := ORIGIN + PITCH * Vector2(i % Loom.WIDTH + .5, floori(float(i) / Loom.WIDTH) + .5)
	var rect := Rect2(centre - Vector2(44,44), Vector2(88,88))
	var on := grid.current[i] > 0
	var chosen := not _complete() and P.owns_confirm(focus == i, _hover == i, aim)
	var shade := P.SELECTED if on else P.PAPER
	if i == grid.socket:
		shade = P.SUN
	draw_style_box(P.frame(shade, P.HONEY if chosen else P.LINE, 0, 0, 14, 4 if chosen else 1), rect)
	var tint := P.HEAD if on else Color("a99878")
	var core := Color("48ac88") if on else Color("ddcdaa")
	var rotation := -PI * .5 * pow(_motion / .12, 2.) if i == _spun else 0.
	draw_set_transform(centre, rotation)
	for side in 4:
		if (grid.pins[i] & (1 << side)) == 0:
			continue
		var d := Vector2(Loom.DIRS[side])
		var next := Loom.neighbour(i,side)
		var joined: bool = next >= 0 and (grid.pins[next] & (1 << ((side + 2) % 4))) != 0
		var tip := d * (PITCH / 2. if joined else 34.)
		draw_line(Vector2.ZERO, tip, tint, 16., true)
		draw_line(Vector2.ZERO, tip, core, 7., true)
		if not joined:
			draw_line(tip - d.orthogonal() * 10., tip + d.orthogonal() * 10., P.GOLD if on else tint, 5., true)
	draw_circle(Vector2.ZERO, 14., tint, true, -1., true)
	draw_circle(Vector2.ZERO, 8., P.CREAM if on else P.FOG, true, -1., true)
	if i == grid.socket:
		draw_circle(Vector2.ZERO, 22., P.HEAD, true, -1., true)
		draw_colored_polygon(PackedVector2Array([Vector2(3,-15),Vector2(-10,2),Vector2(0,2),Vector2(-3,15),Vector2(11,-3),Vector2(2,-3)]),P.SUN)
	elif on:
		draw_circle(Vector2.ZERO, 4., P.SEA, true, -1., true)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if not visible or not grid:
		return
	var aim := Pointer.steering()
	var done := _complete()
	var paid := not _paid.is_empty()
	P.spread(self, _place, "" if _radio else pc.wallet.caption(), Job.L.t("Back","notebook"), aim and _hover == BACK, _hover == BACK)
	P.page_heading(self, P.CATALOGUE, "work", Job.t("Loader workshop"))
	P.page_heading(self, P.INSPECTOR, "cargo", Job.t("Quick couplings"), true)
	for i in Loom.COUNT:
		_terminal(i, aim)
	for i in Loom.LAYERS:
		var part := Rect2(780 + i * 206, 199, 195, 42)
		var active := i == grid.panel
		var passed := i < grid.panel or (active and done)
		P.pill(self, part, P.HEAD if active else P.SOFT if passed else P.PAPER)
		var ink := P.CREAM if active else P.HEAD if passed else P.MUTED
		P.Icons.draw(self, "check" if passed else "tune", part.position + Vector2(24,21), 21, ink)
		P.print_at(self,part.position + Vector2(44,28),Job.t("Hoist" if i == 0 else "Clamp"),139,21,ink)
	var note := Job.t("Turn the plugs until power from the gold socket reaches the whole panel.")
	if paid:
		note = Job.t("The crew will use your couplings on the next freight call. Loading or unloading will be quicker.")
	elif not _failure.is_empty():
		note = _failure
	elif done:
		note = Job.t("The hoist is live. Now connect the clamp.") if grid.panel == 0 else Job.t("Both circuits are live. The pair is ready for the crew.")
	P.lines(self, GUIDE, note, 24, P.ROSE if not _failure.is_empty() else P.INK)
	P.card(self, DISPLAY, P.SOFT if done else P.PAPER, 18, false)
	var total := _paid if paid else Job.t("Pay for the pair · %d cr") % Job.WAGE
	P.print_at(self, Vector2(802,442), total, 357,24,P.HEAD)
	P.print_at(self, Vector2(802,478), Job.t("Powered · %d / %d") % [grid.live,Loom.COUNT],357,21,P.MUTED)
	if done:
		var ink := P.command(self,P.ACTION,true,not aim or _hover == NEXT,_hover == NEXT,_pressed == NEXT)
		var label := Job.t("Next circuit" if grid.panel == 0 else "Hand over")
		if not _failure.is_empty():
			label = Job.t("Retry")
		elif paid:
			label = Job.t("Done")
		P.print_at(self,Vector2(790,574),label,381,25,ink,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		P.lines(self,P.ACTION,Job.t("A capped end needs a matching plug."),20,P.MUTED)
	_legend()
