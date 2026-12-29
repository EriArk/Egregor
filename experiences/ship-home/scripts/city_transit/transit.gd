# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One instance per resident shore. No timers outside the owner's tick.
const Survey = preload("threshold.gd")
const Line = preload("line.gd")
const Passage = preload("passage.gd")
const Service = preload("service.gd")
const Lang = preload("../game_language.gd")
const PREFIX := "tram/"
const DOMAIN := "city-transit"
static var _chart := PackedVector3Array()
var line: Line
var passenger := Passage.new()
var service: Service
var _root: Node3D
var _walker_id := 0
var _actor := ""
var _waiting := -1
var _wait_visual := 0
var _blocked := -1
var _retry := 0.
var _layer := 0
var _pressed := 0.
var _paused := false

static func stops() -> Array[Dictionary]:
	return Survey.stops()

static func route() -> PackedVector3Array:
	if _chart.is_empty():
		_chart = Line.new(stops()).route()
	return _chart.duplicate()

func mount(parent: Node3D, layer: int, addresses: Array[Dictionary] = []) -> Dictionary:
	unmount()
	line = Line.new(stops() if addresses.is_empty() else addresses)
	_layer = layer
	service = Service.new()
	var site := service.mount(parent,layer,line)
	_root = site.root
	_root.tree_exiting.connect(cancel)
	_paused = false
	service.pose(line,passenger,-1,false)
	return site

func _live() -> bool:
	return is_instance_valid(_root) and _root.is_inside_tree() and not _root.is_queued_for_deletion() \
		and not _root.get_parent().is_queued_for_deletion() and _root.is_visible_in_tree()

func riding() -> bool:
	return passenger.mode != Passage.FREE

func safe_point() -> Vector3:
	return passenger.safe_point()

func _stopped() -> bool:
	# A paused scene may skip step entirely, including the first pause frame.
	return _paused or not _live() or _root.get_tree().paused

func look(amount: Vector2) -> void:
	if riding() and not _stopped():
		passenger.look(amount)

func cancel() -> void:
	passenger.release()
	_waiting = -1
	_blocked = -1
	_pressed = 0.
	_retry = 0.
	_walker_id = 0
	_actor = ""
	if service:
		service.release()

func unmount() -> void:
	cancel()
	if is_instance_valid(_root):
		if _root.tree_exiting.is_connected(cancel):
			_root.tree_exiting.disconnect(cancel)
		if _root.is_inside_tree():
			_root.queue_free()
		else:
			_root.free()
	_root = null
	service = null
	line = null

func _notification(what: int) -> void:
	# Also release a live body when its owner discards the controller
	# before detaching the island.
	if what == NOTIFICATION_PREDELETE and passenger and passenger.mode != Passage.FREE:
		passenger.release()

func _floor(w) -> int:
	if not is_instance_valid(w) or not w.is_inside_tree():
		return -1
	var foot := _root.to_local(w.global_position)
	for i in line.stops.size():
		if Passage.on_pad(foot,line.stops[i].point):
			return i if Passage.ready(w) else -1
	return -1

func _actionable(w) -> int:
	if _stopped() or _actor.is_empty() or not is_instance_valid(w) \
			or _walker_id != w.get_instance_id():
		return -1
	if not riding():
		return _floor(w)
	if passenger.mode != Passage.ABOARD or not passenger.owned(w,_actor):
		return -1
	var run := line.cars[passenger.car]
	return run.stop if run.moving else -1

func nearby(walker) -> String:
	var i := _actionable(walker)
	return PREFIX + line.stops[i].id if i >= 0 else ""

func _station(id: String) -> int:
	if line and id.begins_with(PREFIX):
		var key := id.trim_prefix(PREFIX)
		for i in line.stops.size():
			if line.stops[i].id == key:
				return i
	return -1

func target(id: String) -> Variant:
	var i := _station(id)
	if i < 0 or not _live():
		return null
	if riding():
		var lens := _root.get_viewport().get_camera_3d()
		if not lens or i != passenger.station:
			return null
		return lens.to_global(Vector3(0,-.89,-2.1))
	return _root.to_global(line.stops[i].lever + Vector3.UP*.94)

func _name(i: int) -> String:
	var row: Dictionary = line.stops[i%line.stops.size()]
	return Lang.t(row.title,row.domain)

func caption(id: String) -> String:
	var i := _station(id)
	if i < 0:
		return ""
	if riding():
		if passenger.through:
			return Lang.t("Get off at %s",DOMAIN) % _name(i+1)
		return Lang.t("Stay on to %s",DOMAIN) % _name(i+2)
	if _blocked == i:
		return Lang.t("Lift blocked · Retry",DOMAIN)
	var seconds := line.wait_seconds(i)
	if _waiting == i:
		return Lang.t("Cancel · %d s",DOMAIN) % seconds
	if seconds > 0:
		return Lang.t("Wait for tram · %d s",DOMAIN) % seconds
	return Lang.t("Board for %s",DOMAIN) % _name(i+1)

func _board(i: int, walker) -> bool:
	_waiting = -1
	if not passenger.begin(_root,_layer,line,i,walker,_actor):
		_blocked = i
		_retry = 2.
		return false
	_blocked = -1
	return true

func use(id: String, walker, actor: String) -> bool:
	if _pressed > 0. or actor != _actor:
		return false
	var i := _actionable(walker)
	if i < 0 or id != PREFIX + line.stops[i].id:
		return false
	_pressed = .34
	if riding():
		# One button toggles the next exit. Through travel never requires
		# re-boarding or hitting a prompt during a half-open hatch.
		passenger.through = not passenger.through
	elif _waiting == i:
		_waiting = -1
	elif line.docked(i) < 0:
		_waiting = i
		_wait_visual = walker.visual.get_instance_id()
		_blocked = -1
	elif not _board(i,walker):
		return false
	return true

func step(dt: float, walker, actor: String, paused := false, reduced := false, sound = null) -> void:
	if not _live() or not is_finite(dt) or dt < 0.:
		cancel()
		return
	var current: int = walker.get_instance_id() if is_instance_valid(walker) else 0
	var owner := actor if current != 0 else ""
	if current != _walker_id or owner != _actor or (riding() and not passenger.owned(walker,owner)):
		cancel()
		_walker_id = current
		_actor = owner
	_paused = paused or _root.get_tree().paused
	if _paused:
		service.hold()
		return
	# A background stall cannot fast-forward the lift through a passenger.
	var delta := minf(dt,.25)
	_pressed = maxf(0.,_pressed-delta)
	_retry = maxf(0.,_retry-delta)
	if _retry <= 0.:
		_blocked = -1
	line.advance(delta,reduced)
	if riding():
		passenger.advance(line,delta)
	elif _waiting >= 0:
		# An explicitly requested boarding lasts only on this ground plate.
		# Walking off, jumping, opening gear or leaving the island cancels the call.
		if _floor(walker) != _waiting or walker.visual.get_instance_id() != _wait_visual:
			_waiting = -1
		elif line.docked(_waiting) >= 0:
			_board(_waiting,walker)
	service.pose(line,passenger,_waiting,reduced,delta)
	service.listen(sound,walker,line,passenger,delta)
