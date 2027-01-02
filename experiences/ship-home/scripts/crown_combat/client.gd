# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Capture before the local clock can return a quick blade, transmit a
## release only AFTER Hand.settle committed the expense and the real pose.
const Wire = preload("wire.gd")
var _room
var _swing := -1
var _draw := []
var _round := 0
var _motion := {}
var _traits := {}
var _edge := {}
var _actor := ""
var _gear_id := 0
var _version := -1
var _quick := false


func clear() -> void:
	_room = null
	_swing = -1
	_draw = []
	_edge = {}
	_round = 0
	_actor = ""
	_gear_id = 0
	_version = -1
	_quick = false


static func journal(h):
	var r = h.echoes
	if r.on_crown(): return h.region_session.garden
	if r.shared(): return r.link().rift
	return null


static func peer(h) -> String:
	return h.region_session.actor if h.echoes.on_crown() else h.echoes.link().me


func prepare(h, motor, state: Dictionary, context: Dictionary) -> bool:
	var room = journal(h)
	if room == null:
		clear()
		return true
	var pilot = h.day.pilot
	if not pilot or not pilot.active() or pilot.gear != motor._kit or h.store.pilot != pilot or pilot.profile != h.profile:
		return false
	if _room != room or _actor != peer(h):
		clear()
		_room = room
		_actor = peer(h)
	if _actor.is_empty(): return false
	# Ownership comes from the personal pilot. Never borrow the captain's
	# hand, a decorative visitor pose or a name from a packet.
	var net = h.region_session.get("link") if h.echoes.on_crown() else h.echoes.link().get("net")
	if _actor != "solo" and net != null and net.get("visit") == _actor and net.account != pilot.actor: return false
	if state.move.is_empty() or state.move.mode in Wire.Catalog.DEFENSE: return true
	# Back-pressure before advance, never drop a round which was paid for.
	if room.pending.size() > Wire.LIMIT - 6: return false
	if state.swing != _swing or pilot.gear.get_instance_id() != _gear_id or pilot.gear.profile_revision() != _version:
		var row := Wire.draw(room.sequence+1, pilot.gear, pilot.actor, state)
		if row.is_empty(): return false
		_gear_id = pilot.gear.get_instance_id()
		_version = pilot.gear.profile_revision()
		_quick = state.quick
		_swing = state.swing
		_draw = row
		_edge = {}
		_round = 0
		room.sequence += 1
		room.pending.append(row)
	_motion = context
	_traits = motor._ground
	return true


func _send(h, event: Dictionary, frame: Transform3D, covered: bool) -> void:
	if event.swing != _swing or event.round <= _round or event.id != Wire.instance(_draw[Wire.D.ITEM]): return
	if event.sku != Wire.Catalog.IDS[_draw[Wire.D.SKU]] or event.zone != "field": return
	# The host anchors this offset to this actor's live, verified pose.
	var offset := Transform3D.IDENTITY
	offset.origin = Vector3.UP
	if frame.is_finite():
		var local: Basis = h.echoes.global_transform.basis.orthonormalized().inverse()
		offset = Transform3D(local * frame.basis, local * (frame.origin - h.walker.global_position))
	var cmd := Wire.release(_room.sequence+1, _draw[0], event, _motion, _traits, offset, covered)
	if cmd.is_empty():
		cmd = Wire.release(_room.sequence+1, _draw[0], event, _motion, _traits, Transform3D.IDENTITY, true)
	if cmd.is_empty(): return
	_round = event.round
	_room.sequence += 1
	_room.pending.append(cmd)


func settled(h, pose, events: Array, obscured: Callable) -> void:
	if _room == null or _room != journal(h) or _actor != peer(h) or _draw.is_empty(): return
	if events.is_empty(): return
	var pilot = h.day.pilot
	if not pilot or not pilot.active() or pilot != h.store.pilot or pilot.profile != h.profile \
			or pilot.gear.get_instance_id() != _gear_id or pilot.gear.profile_revision() != _version \
			or pilot.actor != pilot.gear._owner or not Wire.still_bound(pilot.gear,_draw,_quick):
		clear()
		return
	var actual: Dictionary = pose.actual()
	for e: Dictionary in events:
		if e.swing != _swing: continue
		match e.kind:
			"reload": _send(h,e,Transform3D.IDENTITY,false)
			"release": _edge = e
			"shot", "sweep":
				if _edge.is_empty() or e.kind == "shot" and e.pellet != 0: continue
				var frame: Transform3D = pose.frame(e)
				var blocked: bool = not frame.is_finite() or actual.is_empty() or obscured.call(
					h,frame.origin,actual.grip.origin,h.walker.camera.get_camera_transform())
				_send(h,_edge,frame,blocked)
				_edge = {}
