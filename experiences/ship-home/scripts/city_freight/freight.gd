# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Resident freight district. Nothing here can place an order, debit stores,
## confirm a delivery for a pilot, or keep a world alive after eviction.
const Bench = preload("../slipway_art/bench.gd")
const Lane = preload("lane.gd")
const Apron = preload("apron.gd")
const Halls = preload("halls.gd")
const Tools = preload("machines.gd")
const Sorter = preload("sorter.gd")
const Terminal = preload("terminal.gd")
const Bill = preload("waybill.gd")
const PREFIX := "freight/"
static var _lines: Array[Lane] = []
var _root: Node3D
var _rows: Array[Sorter] = []
var _panels: Array[Terminal] = []
var _bill := Bill.new()
var _actor := ""
var _world := 0
var _book := 0
var _tick := -1
var _locale := ""
var _refresh := true
var _ready := false
var _ashore := false
var _selected := -1

static func stops() -> Array[Dictionary]:
	return Lane.stops()

static func _paths() -> Array[Lane]:
	if _lines.is_empty():
		_lines.assign([Lane.new(0),Lane.new(1)])
	return _lines

static func route(i := 0) -> PackedVector3Array:
	if i not in [0,1]:
		return PackedVector3Array()
	return _paths()[i].circuit()

# The lead may spread these five cuts across the island assembly queue.
# Read the shared hulls array after the last cut, before naval registration.
func prepare(parent: Node3D, layer: int) -> Dictionary:
	if is_instance_valid(_root) or not is_instance_valid(parent) or layer <= 0:
		return {}
	var kit := Bench.new(layer)
	_root = kit.root
	_root.name = "CityFreight"
	kit.body.name = "FreightFootings"
	parent.add_child(_root)
	var cuts: Array[Callable] = [_street.bind(kit)]
	for i in 3:
		cuts.append(_hall.bind(kit,i))
	cuts.append(_forge.bind(kit))
	return {"root":_root, "steps":cuts, "hulls":kit.hulls,
		"reserved":[Apron.District.LOTS.depot[0], Rect2(-82.5,63.5,9,9)]}

func mount(parent: Node3D, layer: int) -> Dictionary:
	var result := prepare(parent,layer)
	if result.is_empty():
		return {}
	for cut: Callable in result.steps:
		cut.call()
	result.erase("steps")
	return result

func _street(kit: Bench) -> void:
	if kit.root == _root and is_instance_valid(_root):
		Apron.new().street(kit,_paths())
		kit.district("Boulevard")

func _hall(kit: Bench, i: int) -> void:
	if kit.root != _root or not is_instance_valid(_root):
		return
	Halls.new().build(kit,i)
	Apron.new().loading(kit,i)
	kit.district("Gate0%d"%[i+1])
	var tools := Tools.new()
	tools.setup(kit,i)
	var sorter := Sorter.new()
	sorter.build(tools,i,_paths()[i] if i<2 else null)
	_rows.append(sorter)
	_panel(i)

func _panel(i: int) -> void:
	var device := Terminal.new()
	device.build(_root,i)
	_panels.append(device)

func _forge(kit: Bench) -> void:
	if kit.root != _root or not is_instance_valid(_root):
		return
	Apron.new().receiver(kit)
	kit.district("WestWorks")
	_panel(3)
	_ready = true
	_update_text()

func _clear() -> void:
	_actor = ""
	_world = 0
	_book = 0
	_tick = -1
	_ashore = false
	_selected = -1
	_refresh = true
	_bill = Bill.new()
	for row in _rows:
		row.reset()
	for panel in _panels:
		panel.detail = false

func unmount() -> void:
	_ready = false
	_panels.clear()
	_rows.clear()
	_clear()
	if is_instance_valid(_root) and not _root.is_queued_for_deletion():
		_root.queue_free()
	_root = null

func _update_text() -> void:
	for panel in _panels:
		panel.refresh(_bill,_rows)
	_locale = Terminal.Lang.current()
	_refresh = false

func _close_detail() -> void:
	if _selected >= 0:
		_panels[_selected].detail = false
		_selected = -1
		_refresh = true

func step(world, actor: String, dt: float, here: Vector3, reduced: bool) -> void:
	if not _ready or not is_instance_valid(_root) or _root.is_queued_for_deletion():
		return
	var uid: int = world.get_instance_id() if world else 0
	var book: int = world.keel.get_instance_id() if world and world.keel else 0
	var tick: int = world.now if world else -1
	if uid != _world or actor != _actor or tick < _tick:
		_clear()
		_world = uid
		_actor = actor
	_ashore = here.is_finite()
	if _tick != tick or _book != book or _refresh or _bill.changed(world):
		_tick = tick
		_book = book
		_bill.read(world,actor)
		_refresh = true
	if _selected >= 0 and (not _bill.known or not _ashore \
			or here.distance_squared_to(Lane.panel(_selected))>14.):
		_close_detail()
	var delta := maxf(0.,dt) if is_finite(dt) else 0.
	var clock: float = tick+world.fraction if world else 0.
	for row in _rows:
		var last := row.mode
		row.step(_bill,clock,delta,here,reduced)
		_refresh = _refresh or last != row.mode
	if _refresh or _locale != Terminal.Lang.current():
		_update_text()

func airborne() -> int:
	var count := 0
	for row in _rows:
		if row.mode in [Sorter.OUTBOUND, Sorter.UNLOAD, Sorter.RETURNING]:
			count += 1
	return count

func _live() -> bool:
	return _ready and _ashore and _bill.known and is_instance_valid(_root) \
		and _root.is_inside_tree() and _root.is_visible_in_tree() and not _root.is_queued_for_deletion()

func nearby(walker) -> String:
	if not _live() or not is_instance_valid(walker) or not walker.is_inside_tree() \
			or walker.is_queued_for_deletion() or not walker.can_explore():
		return ""
	var p := _root.to_local(walker.global_position)
	if not p.is_finite() or absf(p.y)>.55:
		return ""
	for i in Lane.IDS.size():
		var v := p-Lane.panel(i)
		if v.z < -.14 and absf(v.x)<1.31 and v.x*v.x+v.z*v.z<3.82:
			return Lane.IDS[i]
	return ""

func target(id: String) -> Variant:
	var i := Lane.IDS.find(id)
	return _root.to_global(Lane.panel(i)-Vector3.UP*.55) if i>=0 and _live() else null

func caption(id: String) -> String:
	var i := Lane.IDS.find(id)
	if i<0 or not _live():
		return ""
	return _panels[i].caption(_bill,_rows[i] if i<3 else null)

func use(id: String, walker) -> bool:
	var i := Lane.IDS.find(id)
	if i<0 or id != nearby(walker):
		return false
	var expand := _selected != i
	_close_detail()
	if expand:
		_selected = i
		_panels[i].detail = true
		if i<3 and (i==2 or not _bill.active) and _bill.available[i]>0:
			_rows[i].inspect()
	_update_text()
	return true
