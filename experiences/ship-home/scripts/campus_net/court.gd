# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Presentation in island metres. The local walker always owns the main mat.
## A visitor has no body, station, training target or interaction in our world.
const Layout = preload("../practice_art/layout.gd")
const Gate = preload("../arrival_art/gate.gd")
const Site = Layout.Site
enum { WALK, FALL, MAT, RISE, SUIT, BOOTS, LAB, RING, RANGE }
const PLACES := ["", "portal", "portal", "portal", "court", "court", "lab", "ring", "range"]
# A world has up to four visits. If both centres are occupied, use the flat
# ends of the quilts. Keep the centre of each .50 m footprint off the piping.
const ENDS := [0., 0., .72, -.72, .64, -.64]
var _slots := {}
var _air := {}


func clear() -> void:
	_slots.clear()
	_air.clear()


static func activity(h, feet: Vector3) -> int:
	var opening = h.day.opening
	if opening.mode == opening.CHUTE: return FALL
	if opening.mode == opening.BENCH: return MAT
	if opening.mode == opening.RISE: return RISE
	if opening.busy() or h.paused:
		return WALK
	if h.day.suit.track.locked:
		return BOOTS
	if h.day.suit.guided() or h.day.suit.coaching():
		return SUIT
	if h.get("study") and h.kit.slot == 1 and h.kit.held and h.study.active("lab"):
		return LAB
	if h.get("weapons") and h.weapons.active():
		if Layout.BOUNDS.ring.has_point(feet): return RING
		if Layout.BOUNDS.range.has_point(feet): return RANGE
	return WALK


static func _throw(portal: Dictionary, feet: Vector3) -> float:
	# Use the measured flight of the feet, including a skip. Never start a
	# second timer to manufacture a landing for a late joiner.
	var t := clampf(inverse_lerp(portal.release.z, portal.landing.z, feet.z), 0., 1.)
	var expected: Vector3 = portal.release.lerp(portal.landing, t) + Vector3.UP * 1.32 * t * (1. - t)
	return t if feet.distance_to(expected) < .14 else -1.


static func _seat(portal: Dictionary, slot: int) -> Vector3:
	var at: Vector3 = portal.guest if slot in [1,4,5] else portal.landing
	return at + Vector3.BACK * ENDS[slot]


func _reserve(portal: Dictionary, actor: String, me: Vector3, local_mat: bool, npc: bool) -> int:
	if _slots.has(actor):
		var prior: int = _slots[actor]
		if not (prior == 1 and npc or prior == 0 and local_mat) and me.distance_to(_seat(portal,prior)) >= .55:
			return prior
		_slots.erase(actor)
		_air.erase(actor)
	for slot in ENDS.size():
		if slot in _slots.values() or (slot == 0 and local_mat) or (slot == 1 and npc):
			continue
		if me.distance_to(_seat(portal,slot)) < .62:
			continue
		_slots[actor] = slot
		return slot
	return -1


func _arrive(isle, peer: String, frame: Dictionary, me: Vector3, local_mat: bool, npc: bool) -> void:
	var portal: Dictionary = isle.portal
	var p: Vector3 = frame.feet
	var t := _throw(portal,p) if frame.act == FALL else 1.
	if t < 0. or (frame.act != FALL and p.distance_to(portal.landing) > .2):
		frame.act = WALK
		return
	var slot := _reserve(portal,peer,me,local_mat,npc)
	if slot < 0:
		frame.act = WALK
		return
	var spare := slot in [1,4,5]
	var offset: Vector3 = portal.guest_release - portal.release if spare else Vector3.ZERO
	if slot > 1:
		offset += Vector3.BACK * ENDS[slot] if ENDS[slot] > 0. else Vector3.RIGHT * .76
	var target: Vector3 = _seat(portal,slot) - portal.landing
	frame.feet = p + offset.lerp(target,t)
	frame.sit = 4 if frame.act != RISE else 0
	if slot > 1 or me.distance_squared_to(portal.landing) > 35.*35.:
		return
	if frame.act == FALL and t < .999 and not _air.has(peer):
		_air[peer] = true
		isle.gate.pulse(spare, maxf(.01, Gate.FALL_SECONDS * (1. - t)))
	elif frame.act != FALL and _air.erase(peer):
		isle.gate.touchdown(spare)


func project(isle, me: Vector3, local_mat: bool, frames: Dictionary) -> void:
	var portal: Dictionary = isle.portal
	var npc := false
	for id in _slots.keys():
		if not frames.has(id):
			_slots.erase(id)
			_air.erase(id)
	# The background shift uses the spare mat too. Never turn its residents
	# into visits or fire their gate effect from a network sample.
	if me.distance_squared_to(portal.landing) < 36.*36. \
			and frames.values().any(func(row): return row.act in [FALL,MAT,RISE]):
		for row: Dictionary in isle.company.points():
			if row.role == "newcomer" and row.action in ["fall","steady","thank"]:
				npc = true
				break
	var ids := frames.keys()
	ids.sort()
	for peer: String in ids:
		var frame: Dictionary = frames[peer]
		var p: Vector3 = frame.feet
		match frame.act:
			FALL, MAT, RISE:
				_arrive(isle,peer,frame,me,local_mat,npc)
			BOOTS:
				# Same unfolded basis as school_suit/traverse._align. The
				# transmitted yaw belongs to the visual child of this root.
				var support := Layout.boot_frame(Layout.boot_distance(p),p.z)
				if p.distance_to(support.origin) < .12:
					var axes: Basis = isle.origin.global_basis
					var flat := Basis.looking_at(axes.x.slide(Vector3.UP).normalized(),Vector3.UP)
					frame.tilt = (axes * support.basis * flat.inverse()).orthonormalized()
				else:
					frame.act = WALK
			SUIT, RING, RANGE:
				var box: AABB = Layout.BOUNDS[PLACES[frame.act]]
				if not box.grow(.35).has_point(p):
					frame.act = WALK
			LAB:
				var room := Site.frame("lab").affine_inverse() * p
				if absf(room.y) >= .76 or maxf(absf(room.x),absf(room.z)) >= 4.24:
					frame.act = WALK
		if frame.act not in [FALL, MAT, RISE]:
			_air.erase(peer)
			if _slots.has(peer):
				var delta: Vector3 = p - portal.landing
				if delta.length() < 1.5:
					frame.feet = p + (_seat(portal,_slots[peer]) - portal.landing) * (1. - smoothstep(.15,1.5,delta.length()))
				else:
					_slots.erase(peer)
		frame.place = PLACES[frame.act]
		# Relative correction keeps normal pose interpolation live between shore frames.
		frame.shift = isle.origin.global_basis * (frame.feet - p)
