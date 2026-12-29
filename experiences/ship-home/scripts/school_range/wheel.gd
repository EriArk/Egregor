# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The existing on-foot ring. A hold previews rows only. The ticket is
## returned to its issuing Loadout on every exit, including focus loss.
const Ring = preload("../action_ring.gd")
const Tabs = preload("wheel_tabs.gd")
const Drill = preload("drill.gd")
const Comparison = Drill.Comparison
const Controls = preload("controls.gd")
const Catalog = preload("../armory/catalog.gd")
const L = preload("../game_language.gd")
const HOLD := .22
var _dial := Ring.new()
var _device := Vector3i.ZERO
var _age := 0.
var _axis := Vector2.ZERO
var _ticket := 0
var _kit: Drill.Loadout
var _rows: Array = []
var _slots: Array = []
var _revision := 0
var _session := 0
var _walker
var _pad := false
var _keys := false
var _tabs: Tabs
var _cancel_release := false
var _title := ""
var _detail := ""
var _hint := ""
var _at := ""
var _pages: Array = []
var _trial_reason := ""
var _only := ""
var page := 0
var selected := -1


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func opened() -> bool:
	return _ticket != 0


func source_matches(e: InputEvent) -> bool:
	if Controls.source(e) != _device:
		return false
	# Fighter routes the release here before finish(). A final jump can
	# cancel the preview, never select a sector that was not highlighted.
	if _tabs and e is InputEventScreenTouch and not e.pressed:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		_cancel_release = e.canceled or (visible and Tabs.sector(size,point,_rows.size()) != selected)
	return true


func accepts(e: InputEvent) -> bool:
	if _tabs:
		if e is InputEventScreenDrag or e is InputEventScreenTouch:
			return e.device == _device.y and e.index == _device.z
		if e is InputEventMouse:
			return false
	return not Controls.pad_event(e) or (_pad and _device.y == e.device)


func _stick(right: bool) -> Vector2:
	if _tabs:
		return Vector2.ZERO
	if _pad:
		var sticks = _walker.sticks
		return sticks.calibrate(sticks.axes(_device.y,right),right,.20 if right else sticks.INNER)
	if right:
		return Vector2.ZERO
	return Input.get_vector("walk_key_left","walk_key_right","walk_key_forward","walk_key_back")


func begin(h, e: InputEvent, at: String, rack: int, controls: Controls, only := "") -> bool:
	if opened() or h.walker.gear_open or h.walker.pad_overlay:
		return false
	_kit = h.day.pilot.gear
	_ticket = _kit.wheel_open()
	if not _ticket:
		_kit = null
		return false
	_device = Controls.source(e)
	_pad = Controls.pad_event(e)
	_walker = h.walker
	_session = _kit.session()
	_revision = _kit.generation()
	_slots = _kit.slots()
	_at = at
	_only = only
	_pages = range(Drill.RACKS.size()) if at in ["ring","range"] else [0]
	_tabs = Tabs.new() if e is InputEventScreenTouch and _pages.size() > 1 else null
	_cancel_release = false
	_trial_reason = ""
	# Page IDs are loan identities. A missing comparison never renumbers
	# the personal rack or makes an old comparison request select it.
	if at in ["ring","range"] and h.day.pilot.course.graduated:
		if at == "range":
			var world = h.day.pilot.get("world")
			if Comparison.Duty.rank(world) >= 0:
				_pages.append(Drill.RACKS.size())
				_trial_reason = Comparison.Duty.why(world, Comparison.KEY)
		_pages.append(Drill.PERSONAL)
	_age = 0.
	_axis = Vector2.ZERO
	_keys = false
	_dial.begin(_stick(false),_stick(true))
	_hint = L.t("Centre to cancel","school-range")
	if _tabs:
		_hint = L.t("Slide to a tab, then to a sector","wheel-tabs")+"   ·   "+_hint
	elif at != "":
		var turn := controls.glyph(h.prompts,"side" if _pad else "previous")+" / " \
				+controls.glyph(h.prompts,"dodge" if _pad else "next")
		_hint = turn+"  "+L.t("Change rack","school-range")+"   ·   "+_hint
	_make_rows(rack if rack in _pages else 0)
	return true


func _make_rows(rack: int) -> void:
	page = rack
	var trial := page == Drill.RACKS.size()
	selected = -1
	_axis = Vector2.ZERO
	_rows.clear()
	var models: Array = []
	if _at.is_empty():
		_title = L.t("Gear","field-tools") if _only.is_empty() else Catalog.card(_only).name
	elif page == Drill.PERSONAL:
		models = _kit.practice_rack()
		_title = L.t("Practice copy","wheel-tabs")
	elif trial:
		models = Comparison.RACK
		_title = Comparison.t("B · Paired trials")
	else:
		models = Drill.RACKS[page]
		_title = L.t("Loan rack","school-range")+(" %d/%d" % [page+1,_pages.size()])
	for i in _slots.size():
		var sku: String = models[i] if _at != "" else _kit.item(_slots[i]).get("sku","")
		if sku == "":
			_rows.append({"label":"—","icon":"modules","reason":L.t("Empty slot","school-range")})
			continue
		var icon: String = {"melee":"shield","ranged":"focus","tool":"scan"}[Catalog.profile(sku).family]
		if sku in ["pulse","prism","wand","ion","beam","plasma","rail"]:
			icon = "charge"
		var row := {"label":Catalog.card(sku).name,"icon":icon,"sku":sku}
		if not _only.is_empty() and sku != _only:
			row.reason = _title
		if trial:
			row.label = Comparison.side(i) + " · " + Comparison.t(Comparison.SHORT[sku])
			row.reason = _trial_reason
			row.icon = "modules" if i % 2 else "focus"
		_rows.append(row)
	_update_detail()
	queue_redraw()


func _update_detail() -> void:
	if page == Drill.RACKS.size():
		_detail = Comparison.t("Hits · Peak heat") if selected < 0 else \
				Comparison.t("Balance + cooling" if selected % 2 else "Stock model")
	elif selected >= 0 and _rows[selected].has("sku"):
		_detail = Catalog.card(_rows[selected].sku).maker
	elif page == Drill.PERSONAL:
		_detail = L.t("My gear","wheel-tabs")
	else:
		_detail = Catalog.card(_kit.current().sku).name


func _highlight(index: int) -> void:
	if index != selected:
		selected = index
		_update_detail()
		queue_redraw()


func _point(axis: Vector2) -> void:
	_highlight(Ring.sector(axis,_rows.size(),selected))


func tick(dt: float) -> void:
	_age += dt
	if _age < HOLD:
		return
	if not visible:
		_walker.gear_open = true
		_walker.pad_overlay = true
		show()
	if _tabs:
		return
	var axis := _dial.aim(_stick(false),_stick(true))
	if _dial.source >= 0 or _pad:
		_keys = not _pad
		_point(axis)
	elif _keys:
		_keys = false
		_axis = Vector2.ZERO
		_point(Vector2.ZERO)
	else:
		_point(_axis)


func turn(direction: int) -> void:
	if opened() and _pages.size() > 1 and not _tabs:
		var next := posmod(_pages.find(page)+direction,_pages.size())
		_make_rows(_pages[next])


func motion(e: InputEvent) -> void:
	if not visible or _pad:
		return
	if _tabs:
		if not e is InputEventScreenDrag or not accepts(e):
			return
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		var rack := _tabs.drag(size,_pages,point)
		if rack >= 0 and rack != page:
			_make_rows(rack)
		else:
			_highlight(Tabs.sector(size,point,_rows.size()))
		return
	if e is InputEventMouseMotion:
		_axis = (_axis+e.screen_relative/94.).limit_length()
	elif e is InputEventScreenDrag and e.index == _device.z and _device.x == 5:
		_axis = (e.position-size*.5)/145.
	else:
		return
	_keys = false
	_point(_axis)


func valid(gear: Drill.Loadout, at: String) -> bool:
	return opened() and _kit == gear and _at == at and _kit.session() == _session \
			and _kit.generation() == _revision and _slots == _kit.slots()


func finish(cancelled: bool, select_personal := false) -> Dictionary:
	if not opened():
		return {}
	cancelled = cancelled or _cancel_release
	var tap := _age < HOLD
	if not tap and _dial.source >= 0 and Ring.sector(_stick(_dial.source == 1),_rows.size(),selected) < 0:
		cancelled = true
	var slot := -1 if cancelled or tap else selected
	if slot >= 0 and _rows[slot].get("reason", "") != "":
		slot = -1
	if visible and is_instance_valid(_walker):
		_walker.gear_open = false
		_walker.pad_overlay = false
		if _pad:
			_walker.require_neutral = true
			_walker.sticks.clear_history()
	hide()
	var ok := _kit.wheel_close(_ticket,slot if select_personal and _at.is_empty() else -1)
	_ticket = 0
	_kit = null
	_tabs = null
	_walker = null
	_device = Vector3i.ZERO
	return {"tap":tap and not cancelled,"index":slot,"page":page,"changed":ok}


func _draw() -> void:
	Ring.paint(self,_rows,selected,_title,_detail,_hint,true)
	if _tabs:
		Tabs.paint(self,_pages,page)
	if page == Drill.PERSONAL:
		Tabs.copy_note(self)
