# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Mounted and driven by Home. The little desk never handles global input,
## authorizes a place, mutates the profile, starts a movie or posts a receipt.
const Pages = preload("pages.gd")
const Visit = Pages.Visit
const Profile = Visit.Profile
const Card = Pages.Card
const Sheet = preload("spread.gd")
const Practical = Sheet.Practical
const Retest = Sheet.Retest
const Paper = Sheet.P
const Pointer = preload("../menu_pointer.gd")
const PilotCard = preload("../pilot_card/folio.gd")

signal action_requested(action: Dictionary, base: String, revision: int)
signal scan_requested(revision: int)
signal route_requested(place: String, revision: int)
signal close_requested()

var _visit: Visit
var _pages: Pages
var _sheet := Sheet.new()
var _prompts
var _step := "browse"
var _page := ""
var _tab := 0
var _on_tab := false
var _index := 0
var _first := 0
var _rows := []
var _parents := []
var _marks := {}
var _targets := {}
var _bench: Practical
var _retest: Retest
var _grip: Pages.Grip
var _review := {}
var _offer := {}
var _passed := {}
var _positive := false
var _ticket := 0
var _pending := 0
var _surface := 0
var _message := ""
var _pad := false
var _hot := ""
var _aim := false
var _finger := -1
var _device := 0
var _press := ""
var _origin := Vector2.ZERO
var _drag := false
var _review_click := -1
var _closed := false


func _init() -> void:
	size = Paper.CANVAS
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	visibility_changed.connect(_visibility)


func _ready() -> void:
	set_process(_retest != null and not _retest.done())


func _visibility() -> void:
	_cancel_pointer()
	if _visit and not is_visible_in_tree() and not _pending:
		_passed.clear()
		if _step != "browse":
			_browse()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_pointer()
		_positive = false
		_finish_retest()
		queue_redraw()


func set_prompts(prompts) -> void:
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed") \
			and _prompts.device_changed.is_connected(queue_redraw):
		_prompts.device_changed.disconnect(queue_redraw)
	_prompts = prompts
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed"):
		_prompts.device_changed.connect(queue_redraw)
	queue_redraw()


func fit(area: Vector2) -> void:
	_cancel_pointer()
	scale = Vector2.ONE * maxf(0.001, minf(area.x / size.x, area.y / size.y))
	position = (area - size * scale) * 0.5
	queue_redraw()


func input_surface() -> String:
	return "counsel/" + str(_surface) if _visit else ""


func pending_id() -> int:
	return _pending


func clear_profile() -> void:
	_cancel_pointer()
	_finish_retest()
	_retest = null
	_grip = null
	_visit = null
	_pages = null
	_bench = null
	_pending = 0
	_surface += 1
	_step = "browse"
	_page = ""
	_tab = 0
	_index = 0
	_first = 0
	_on_tab = false
	_positive = false
	_review_click = -1
	_closed = false
	_rows = []
	_parents.clear()
	_marks.clear()
	_targets.clear()
	_review = {}
	_offer = {}
	_passed = {}
	_message = ""
	_sheet.elided.clear()
	queue_redraw()


func bind_pilot(pilot: Profile, mode: String, revision: int, equipment: Dictionary = {}) -> bool:
	if _pending or (_visit and not _visit.same_pilot(pilot, revision)):
		return false
	var next := Visit.new()
	if not next.read(pilot, mode, revision, equipment):
		clear_profile()
		return false
	_closed = false
	if _visit and _visit.same_inputs(next):
		_cancel_pointer()
		queue_redraw()
		return true
	_remember()
	var resume := _visit != null and _visit.mode == mode
	var changed := resume and _step in ["bench", "review", "retest", "grip"]
	_visit = next
	_pages = Pages.new(next)
	_passed = {}
	if not next.deferred.is_empty():
		_parents.clear()
		_tab = 0
		_page = _pages.tabs[_tab]
	elif not resume:
		_parents.clear()
		_tab = 0
		if mode == "capsules":
			_tab = 2 if next.gate.general.is_empty() and next.rights > 0 else 1
		_page = _pages.tabs[_tab]
	_browse("sync" if not next.deferred.is_empty() else "")
	if changed:
		_message = Pages.reason("stale")
	return true


# A completion belongs to the outstanding local ticket, not to whichever
# panel or profile happens to be on top when a callback arrives.
func resolve(pilot: Profile, revision: int, request_id: int, accepted: bool,
		equipment: Dictionary = {}) -> bool:
	if not _visit or _pending <= 0 or _pending != request_id or not _visit.same_pilot(pilot, revision):
		return false
	var next := Visit.new()
	if not next.read(pilot, _visit.mode, revision, equipment):
		return false
	var scan: bool = _offer.action.kind == "scan"
	if accepted and (not next.confirms(_offer) or (not scan and revision <= _visit.revision)):
		return false
	_remember()
	var unchanged := _visit.same_inputs(next)
	_visit = next
	if not unchanged:
		_pages = Pages.new(next)
		_passed = {}
	_pending = 0
	_positive = false
	_bench = null
	_offer = {}
	if accepted:
		_pages.receipt(_review)
		_step = "result"
		_arrange(true)
	else:
		_browse()
		_message = Pages.t("Could not save. Review and try again.") if unchanged else Pages.reason("stale")
		if scan and unchanged:
			_message = Pages.t("Return to the ring and try again.")
	return true


func _remember() -> void:
	if _visit and not _rows.is_empty():
		_marks[_visit.mode + "/" + _page] = {"key": _rows[_index].key, "offset": _index - _first}


func _restore(preferred := "") -> void:
	var rows := _pages.rows(_page)
	while rows.is_empty() and not _parents.is_empty():
		var previous: Dictionary = _parents.pop_back()
		_page = previous.page
		_tab = previous.tab
		rows = _pages.rows(_page)
	if rows.is_empty():
		_page = _pages.tabs[_tab]
		rows = _pages.rows(_page)
	_rows = rows
	var mark: Dictionary = _marks.get(_visit.mode + "/" + _page, {})
	var key: String = preferred if preferred != "" else mark.get("key", "")
	_index = 0
	for i: int in rows.size():
		if rows[i].key == key:
			_index = i
			break
	_first = clampi(_index - int(mark.get("offset", 0)), 0, maxi(0, rows.size() - Sheet.VISIBLE))
	_on_tab = false
	_message = ""
	_arrange(true)


func _browse(preferred := "") -> void:
	_finish_retest()
	_retest = null
	_grip = null
	_bench = null
	_review = {}
	_offer = {}
	_positive = false
	_step = "browse"
	_restore(preferred)


func _arrange(new_surface := false) -> void:
	if new_surface:
		_surface += 1
		_cancel_pointer()
	_targets = Sheet.targets(_pages, _step, _rows.size(), _first, _bench, _result_route())
	queue_redraw()


func _turn(tab: int, strip := false) -> void:
	_remember()
	_parents.clear()
	_tab = posmod(tab, _pages.tabs.size())
	_page = _pages.tabs[_tab]
	_restore()
	_on_tab = strip


func _open(page: String) -> void:
	_remember()
	_parents.append({"page": _page, "tab": _tab})
	if page in _pages.tabs:
		_tab = _pages.tabs.find(page)
	_page = page
	_restore()


func _back(preferred := "") -> void:
	_cancel_pointer()
	if _step != "browse":
		_remember()
		_browse()
	elif not _parents.is_empty():
		_remember()
		var saved: Dictionary = _parents.pop_back()
		_tab = saved.tab
		_page = saved.page
		_restore(preferred)
	else:
		_remember()
		_passed = {}
		_closed = true
		close_requested.emit()


func _stale() -> void:
	var pilot := _visit.pilot
	var place := _visit.mode
	var revision := _visit.revision
	var kit := _visit.equipment
	_passed = {}
	_remember()
	if not bind_pilot(pilot, place, revision, kit):
		clear_profile()
		close_requested.emit()
		return
	_browse()
	_message = Pages.reason("stale")


func _ready_choice(item: Dictionary) -> void:
	var action := _pages.command(item)
	var quote := _visit.quote(action)
	if quote.has("reason"):
		if quote.reason == "stale":
			_stale()
		else:
			_message = Pages.reason(quote.reason)
			queue_redraw()
		return
	_remember()
	_offer = quote
	_review = _pages.slip(item, quote)
	_positive = false
	_message = ""
	_review_click = -1
	if action.kind == "trial" and _passed != quote:
		_bench = Practical.new()
		if not _bench.begin(action):
			_browse()
			_message = Pages.reason("proof")
			return
		_step = "bench"
	else:
		_step = "review"
	_arrange(true)


func _exercise(command: String, target := "") -> void:
	var was := _bench.progress()
	if target != "":
		_bench.activate(target)
	else:
		_bench.navigate(command)
	if _bench.passed():
		if _visit.quote(_offer.action) != _offer:
			_stale()
			return
		_passed = _offer.duplicate(true)
		_bench = null
		_step = "review"
		_positive = false
		_arrange(true)
	else:
		_arrange(_bench.progress() != was)


func _send() -> void:
	if _step != "review" or _pending or _offer.is_empty():
		return
	if _visit.quote(_offer.action) != _offer or (_offer.action.kind == "trial" and _passed != _offer):
		_stale()
		return
	# Latch BEFORE emitting. A handler can re-enter synchronously, including
	# a successful save and resolve within the signal dispatch itself.
	_ticket += 1
	_pending = _ticket
	_step = "waiting"
	_arrange(true)
	if _offer.action.kind == "scan":
		scan_requested.emit(_visit.revision)
	else:
		action_requested.emit(_offer.action.duplicate(true), _offer.base, _visit.revision)


func _result_route() -> bool:
	return _step == "result" and _review.has("next")


func _try_grip() -> void:
	if not Pages.Grip.available(_visit) or not _visit.current():
		_stale()
		return
	_remember()
	_grip = Pages.Grip.new(_visit)
	_step = "grip"
	_positive = false
	_review = {}
	_arrange(true)


func _handle_grip(cmd: String) -> void:
	if not _visit.current():
		_stale()
		return
	match cmd:
		"left", "down": _grip.adjust(-1)
		"right", "up": _grip.adjust(1)
		"enter": _grip.measured = not _grip.measured
	queue_redraw()


func _start_retest() -> void:
	if not _pages.has_stand or not _visit.current():
		_stale()
		return
	_remember()
	# Home mounts this book directly in Start. An isolated paper (tests)
	# still has a complete, silent instrument without a sound mixer.
	var home = get_parent().get("ship") if is_inside_tree() else null
	_retest = Retest.new()
	_retest.begin(_visit.pilot.career, self, home.sound if is_instance_valid(home) else null)
	_step = "retest"
	_positive = false
	_review = {}
	_arrange(true)
	set_process(true)


func _finish_retest() -> void:
	if _retest:
		_retest.finish()
		set_process(false)


func _process(dt: float) -> void:
	if not _retest:
		return
	var phase := _retest.phase()
	var frame := floori(_retest.elapsed * 60.0)
	_retest.advance(dt)
	var changed := phase != _retest.phase()
	if (changed or _retest.done()) and not _visit.current():
		_stale()
		return
	if _retest.done():
		set_process(false)
		_arrange(true)
	elif changed or (not _retest.reduced and frame != floori(_retest.elapsed * 60.0)):
		queue_redraw()


func _activate() -> void:
	if _step == "grip":
		_handle_grip("enter")
		return
	if _step == "retest":
		if _retest.done():
			_start_retest()
		elif not _visit.current():
			_stale()
		else:
			_finish_retest()
			_arrange(true)
		return
	if _step == "result":
		if _result_route() and _positive:
			if _review.next == "retest":
				_start_retest()
			elif _review.next == "grip":
				_try_grip()
			elif _visit.current():
				route_requested.emit(_review.next, _visit.revision)
			else:
				_stale()
		else:
			_back()
		return
	if _step == "review":
		if _positive:
			_send()
		else:
			_back()
		return
	if _on_tab:
		_on_tab = false
		queue_redraw()
		return
	if not _visit.current():
		_stale()
		return
	var item: Dictionary = _rows[_index]
	match item.op:
		"open": _open(item.value)
		"retry_sync":
			# Home polls the outbox only when the book is closed. Never go
			# through action_requested, the capsule or a new local payment.
			if _visit.retry_sync():
				_remember()
				_closed = true
				close_requested.emit()
			else:
				_message = Pages.t("Reconnect and try again.")
				queue_redraw()
		"retest": _start_retest()
		"grip": _try_grip()
		"route":
			_remember()
			route_requested.emit(item.value, _visit.revision)
		"pick":
			_pages.selected[item.id] = item.option
			_back("combined" if _pages.selected.size() == Pages.MIXED else item.id)
		"remove":
			_remember()
			_pages.selected.erase(item.value)
			_restore()
		"scan", "general", "effect", "trial": _ready_choice(item)
		_: queue_redraw()


func _choose(index: int) -> void:
	_on_tab = false
	_message = ""
	_index = clampi(index, 0, _rows.size() - 1)
	_first = clampi(_first, maxi(0, _index - Sheet.VISIBLE + 1), _index)
	_arrange()


func _scroll(delta: int) -> void:
	var first := clampi(_first + delta, 0, maxi(0, _rows.size() - Sheet.VISIBLE))
	var offset := _index - _first
	if first == _first:
		_choose(_index + delta)
	else:
		_first = first
		_choose(first + offset)


func _navigate(cmd: String) -> void:
	_cancel_pointer()
	if cmd == "back":
		_back()
	elif _step == "grip":
		_handle_grip(cmd)
	elif _step == "bench":
		_exercise(cmd)
	elif cmd == "enter":
		_activate()
	elif _step == "review" or _result_route():
		if cmd in ["left", "right"]:
			_positive = cmd == "right"
	elif _step == "browse":
		match cmd:
			"left", "right": _turn(_tab + (-1 if cmd == "left" else 1), _on_tab)
			"up", "down":
				if _on_tab:
					_on_tab = false
				elif cmd == "up" and _index == 0 and _parents.is_empty():
					_on_tab = true
				else:
					_choose(_index + (-1 if cmd == "up" else 1))
			"previous", "next": _scroll(-Sheet.VISIBLE if cmd == "previous" else Sheet.VISIBLE)
			"first": _choose(0)
			"last": _choose(_rows.size() - 1)
	queue_redraw()


static func _command(event: InputEvent) -> String:
	# Honour the player's bindings before the shared book's physical defaults.
	if event is InputEventAction and event.action == &"interact":
		return "enter"
	if event is InputEventKey and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
		for id: String in ["cancel_ship", "confirm_place", "interact", "previous_item", "next_item",
				"ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_cancel"]:
			if not InputMap.has_action(id) or not event.is_action(id):
				continue
			match id:
				"cancel_ship", "ui_cancel": return "back"
				"previous_item", "ui_left": return "left"
				"next_item", "ui_right": return "right"
				"ui_up": return "up"
				"ui_down": return "down"
				_: return "enter"
	return PilotCard._command(event)


func handle_event(event: InputEvent) -> bool:
	if not _visit or not visible or (is_inside_tree() and not is_visible_in_tree()):
		return false
	if _pending or _closed:
		return true
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		return _pointer(event)
	var cmd := _command(event)
	if cmd.is_empty():
		return false
	if event.is_pressed() and not (event.is_echo() and cmd in ["enter", "back", "left", "right"]):
		_pad = event is InputEventJoypadButton
		_navigate(cmd)
	return true


func _cancel_pointer() -> void:
	_hot = ""
	_aim = false
	_press = ""
	_finger = -1
	_drag = false


func _hit(at: Vector2) -> String:
	if _pending:
		return ""
	for key: String in _targets:
		if _targets[key].has_point(at):
			return key
	return ""


func _click(key: String) -> void:
	if key in ["back", "cancel"]:
		_back()
	elif _step == "grip" and key in ["left", "right"]:
		_handle_grip(key)
	elif _step == "bench":
		_exercise("", key)
	elif key == "action":
		_on_tab = false
		if _step == "review":
			_send()
		else:
			if _result_route():
				_positive = true
			_activate()
	elif key.begins_with("tab/"):
		_turn(key.get_slice("/", 1).to_int())
	elif key.begins_with("row/"):
		var index := key.get_slice("/", 1).to_int()
		var selected := index == _index and not _on_tab
		_choose(index)
		# Rows may navigate. They never submit, start an exam or consume a right.
		if selected and _rows[index].op == "open":
			_activate()
	elif key in ["previous", "next"]:
		_navigate(key)
	if key == "action" and (_step in ["review", "waiting"] or _result_route()):
		_review_click = Time.get_ticks_msec()


func _pointer(event: InputEvent) -> bool:
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if event.device == InputEvent.DEVICE_ID_EMULATION or (touch and event.index < 0):
		return true
	var finger: int = event.index if touch else -2
	if _finger != -1 and (_finger != finger or _device != event.device):
		return true
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if not point.is_finite():
		_cancel_pointer()
		queue_redraw()
		return true
	var key := _hit(point)
	# A repeated press and its release must not steal the safe initial
	# focus from Cancel, even on a virtual pointer without double_click.
	if _finger == -1 and key == "action" and (_step == "review" or _result_route()) \
			and (event is InputEventMouseButton or event is InputEventScreenTouch) \
			and (touch or event.button_index == MOUSE_BUTTON_LEFT):
		if (event.double_tap if touch else event.double_click) \
				or (_review_click >= 0 and Time.get_ticks_msec() - _review_click < 400):
			_cancel_pointer()
			queue_redraw()
			return true
	var aiming := not touch and event.device == Pointer.DEVICE
	if not touch:
		_pad = aiming
	if _hot != key or _aim != aiming:
		_hot = key
		_aim = aiming
		if aiming and _finger == -1 and key.begins_with("row/"):
			_choose(key.get_slice("/", 1).to_int())
		queue_redraw()
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if _finger == finger:
			var delta := point - _origin
			_drag = _drag or delta.length() > 13
			if _drag and _step == "browse" and Paper.SHELF.has_point(_origin) and absf(delta.y) > absf(delta.x):
				var step := int(delta.y / 55.0)
				if step != 0:
					_scroll(-step)
					_origin.y += step * 55.0
					_hot = _hit(point)
		return true
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		if event.pressed and not event.canceled and _finger == -1:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				_back()
			elif _step == "browse" and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_scroll(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				_hot = _hit(point)
		return true
	if event.pressed and not event.canceled:
		if _finger != -1:
			return true
		_finger = finger
		_device = event.device
		_origin = point
		_press = key
		_drag = false
	elif _finger == finger:
		var clicked: bool = not event.canceled and not _drag and key != "" and key == _press \
			and point.distance_to(_origin) <= 13
		_finger = -1
		_press = ""
		_drag = false
		if touch:
			_hot = ""
		if clicked:
			_click(key)
	queue_redraw()
	return true


func _disabled() -> bool:
	return _pending > 0 or (_step == "browse" and _rows[_index].op == "")


func _focus() -> String:
	if _pending:
		return ""
	if _aim and _targets.has(_hot) and not (_hot == "action" and _disabled()):
		return _hot
	match _step:
		"review": return "action" if _positive else "cancel"
		"result": return "cancel" if _result_route() and not _positive else "action"
		"bench": return _bench.key()
		"retest", "grip": return "action"
	return "tab/" + str(_tab) if _on_tab else "row/" + str(_index)


func _verb() -> String:
	match _step:
		"waiting": return Pages.t("Please wait…")
		"review": return Pages.t("Submit") if _review.kind == "trial" else Pages.t("Confirm")
		"result":
			if not _result_route():
				return Card.t("Back")
			match _review.next:
				"grip": return Pages.t("Try the crate")
				"lab": return Pages.t("To the lab")
				"range": return Pages.t("To the range")
				"retest": return Pages.t("Test the rotors")
			return Pages.t("To the capsules")
		"bench": return _bench.verb()
		"retest": return Pages.t("Run again") if _retest.done() else Pages.t("Show result")
		"grip":
			if not _grip.measured:
				return Pages.t("Catch handle")
			return Pages.t("Release handle") if _grip.caught(1) else Pages.t("Run again")
	return _rows[_index].verb


func _key_name(id: String, fallback: String) -> String:
	if is_instance_valid(_prompts) and InputMap.has_action(id):
		var word: String = _prompts.glyph(id)
		if word != "":
			return word
	return fallback


func _hints() -> Array:
	if _pending:
		return [["…", _verb(), false]]
	var bound := is_instance_valid(_prompts)
	var pad: bool = _prompts.legend_pad() if bound else _pad
	var accept := _key_name("confirm_place", "Enter")
	var cancel := _key_name("cancel_ship", "Esc")
	var pair := _key_name("previous_item", "[") + " " + _key_name("next_item", "]")
	if pad:
		accept = _prompts.menu_key(true) if bound else "A"
		cancel = _prompts.menu_key(false) if bound else "B"
		pair = _prompts.button_name(JOY_BUTTON_LEFT_SHOULDER) + "  " + _prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER) \
			if bound else "LB  RB"
	var verb := _verb()
	if _aim:
		verb = Card.t("Click")
	elif _step == "review" and not _positive:
		verb = Pages.t("Cancel")
	elif _result_route() and not _positive:
		verb = Pages.t("Later")
	elif _on_tab:
		verb = Card.t("Open")
	var items := [[accept, verb, pad]]
	var choose := Card.t("Choose")
	match _step:
		"browse": items.append_array([["↕", choose, false], [pair, Card.t("Tabs"), false]])
		"grip": items.append(["↔", Pages.t("Angle"), false])
		"review", "result":
			if _step == "review" or _result_route():
				items.append(["↔", choose, false])
		"bench":
			if _bench.kind == "route":
				items.append(["↕", choose, false])
				if _targets.has("undo"):
					items.append(["←", Pages.t("Undo step"), false])
			else:
				items.append(["↕  ↔", choose, false])
	items.append([cancel, Card.t("Back"), pad])
	return items


func layout() -> Dictionary:
	if not _visit:
		return {}
	return {"mode": _visit.mode, "page": _page, "key": _rows[_index].key, "tab": _tab, "step": _step,
		"first": _first, "count": _rows.size(), "index": _index, "revision": _visit.revision,
		"targets": _targets.duplicate(), "hot": _hot, "focus": _focus(), "pressed": "" if _drag else _press,
		"disabled": _disabled(), "verb": _verb(), "hints": _hints(), "message": _message}


func _draw() -> void:
	if _visit:
		_sheet.paint(self, _pages, layout(), _rows, _bench, _review, _retest, _grip)
