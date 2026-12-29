# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The existing on-foot ring. A hold previews rows only. The ticket is
## returned to its issuing Loadout on every exit, including focus loss.
const Ring = preload("../action_ring.gd")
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
var _title := ""
var _detail := ""
var _hint := ""
var _at := ""
var _count := Drill.RACKS.size()
var _trial_reason := ""
var page := 0
var selected := -1


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func opened() -> bool:
	return _ticket != 0


func source_matches(e: InputEvent) -> bool:
	return Controls.source(e) == _device


func accepts(e: InputEvent) -> bool:
	return not Controls.pad_event(e) or (_pad and _device.y == e.device)


func _stick(right: bool) -> Vector2:
	var sticks = _walker.sticks
	if _pad:
		return sticks.calibrate(sticks.axes(_device.y,right),right,.20 if right else sticks.INNER)
	if right:
		return Vector2.ZERO
	return Input.get_vector("walk_key_left","walk_key_right","walk_key_forward","walk_key_back")


func begin(h, e: InputEvent, at: String, rack: int, controls: Controls) -> bool:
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
	_count = Drill.RACKS.size()
	_trial_reason = ""
	# Keep the course and the ring at five racks. A graduate can inspect
	# the pairings and the reason for a locked trial before releasing.
	if at == "range":
		var world = h.day.pilot.get("world")
		if Comparison.Duty.rank(world) >= 0 and h.day.pilot.course.graduated:
			_count += 1
			_trial_reason = Comparison.Duty.why(world, Comparison.KEY)
	_age = 0.
	_axis = Vector2.ZERO
	_keys = false
	_dial.begin(_stick(false),_stick(true))
	_hint = L.t("Centre to cancel","school-range")
	if at != "":
		var turn := controls.glyph(h.prompts,"side" if _pad else "previous")+" / " \
				+controls.glyph(h.prompts,"dodge" if _pad else "next")
		_hint = turn+"  "+L.t("Change rack","school-range")+"   ·   "+_hint
	_make_rows(rack)
	return true


func _make_rows(rack: int) -> void:
	page = posmod(rack,_count)
	var trial := page == Drill.RACKS.size()
	var models: Array = Comparison.RACK if trial else Drill.RACKS[page]
	selected = -1
	_axis = Vector2.ZERO
	_rows.clear()
	_title = L.t("Gear","field-tools") if _at.is_empty() else L.t("Loan rack","school-range")+(" %d/%d" % [page+1,_count])
	_detail = Catalog.card(_kit.current().sku).name
	if trial:
		_title = Comparison.t("B · Paired trials")
		_detail = Comparison.t("Hits · Peak heat")
	for i in _slots.size():
		var sku: String = models[i] if _at != "" else _kit.item(_slots[i]).get("sku","")
		if sku == "":
			_rows.append({"label":"—","icon":"modules","reason":L.t("Empty slot","school-range")})
			continue
		var icon: String = {"melee":"shield","ranged":"focus","tool":"scan"}[Catalog.profile(sku).family]
		if sku in ["pulse","prism","wand","ion","beam","plasma","rail"]:
			icon = "charge"
		var row := {"label":Catalog.card(sku).name,"icon":icon,"sku":sku}
		if trial:
			row.label = Comparison.side(i) + " · " + Comparison.t(Comparison.SHORT[sku])
			row.reason = _trial_reason
			row.icon = "modules" if i % 2 else "focus"
		_rows.append(row)
	queue_redraw()


func _point(axis: Vector2) -> void:
	var index := Ring.sector(axis,_rows.size(),selected)
	if index != selected:
		selected = index
		if page == Drill.RACKS.size():
			_detail = Comparison.t("Hits · Peak heat") if selected < 0 else \
					Comparison.t("Balance + cooling" if selected % 2 else "Stock model")
		elif selected >= 0 and _rows[selected].has("sku"):
			_detail = Catalog.card(_rows[selected].sku).maker
		else:
			_detail = Catalog.card(_kit.current().sku).name
		queue_redraw()


func tick(dt: float) -> void:
	_age += dt
	if _age < HOLD:
		return
	if not visible:
		_walker.gear_open = true
		_walker.pad_overlay = true
		show()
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
	if _at != "":
		_make_rows(page+direction)


func motion(e: InputEvent) -> void:
	if not visible or _pad:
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
	var ok := _kit.wheel_close(_ticket,slot if select_personal else -1)
	_ticket = 0
	_kit = null
	_walker = null
	_device = Vector3i.ZERO
	return {"tap":tap and not cancelled,"index":slot,"page":page,"changed":ok}


func _draw() -> void:
	Ring.paint(self,_rows,selected,_title,_detail,_hint,true)
