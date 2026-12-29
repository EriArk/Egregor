# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One uninterrupted walk between the two ends of the actual bridge. The
## counters, not the intermediate footprints, are the durable checkpoints.
const Identity = preload("../pilot_deeds/identity.gd")
const Watch = preload("watch.gd")
const POSTS := [0.22, 0.78]
var passed := 0
var outward := true
var _session := []
var _order := {}
var _ledger := 0
var _start := Vector3.ZERO
var _span := Vector3.ZERO


func begin(v) -> bool:
	var book = v.ship.store.frontier
	var order: Dictionary = book.council.pending
	if order.is_empty() or order.step == 0 or Watch.goal(order) != v.id:
		return false
	var path: PackedVector3Array = v.shore.town.plan.route
	if path.size() < 2 or path[1].x - path[0].x < 8.0:
		return false
	_start = path[0]
	_span = path[1] - path[0]
	_order = order.duplicate(true)
	outward = Watch.contact(order) == "town"
	_session = Identity.local(v.ship)
	_ledger = book.council.get_instance_id()
	return not _session.is_empty()


func matches(v) -> bool:
	var book = v.ship.store.frontier
	return not _order.is_empty() and _ledger == book.council.get_instance_id() \
			and _order == book.council.pending and v.id == Watch.goal(_order) \
			and v.ship.frontier == v and book.available(v.ship) and Identity.local(v.ship) == _session


func done() -> bool:
	return passed == POSTS.size()


func post(index: int) -> Vector3:
	return _start + _span * POSTS[index if outward else 1 - index]


func direction(at: Vector3) -> String:
	if done():
		return "town" if outward else "desk"
	# The quay desk projects onto the middle of the bridge in X. Follow
	# the bends of the apron to the bridge before comparing the two posts.
	if at.x < _start.x + _span.x and absf(at.z - _start.z) > 1.4:
		return "town"
	# On re-entry the pilot may be on the wrong bank for a return leg.
	return "town" if at.x < post(passed).x else "desk"


func observe(v) -> bool:
	if done() or not v.active or not v.visiting or v.ship.paused or v.ship.get("suspended_for_focus") or not v.menu.is_empty() \
			or not v.ship.walker.walking or not v.ship.walker.is_on_floor():
		return false
	var at: Vector3 = v.local()
	if not at.is_finite():
		return false
	var target := post(passed)
	var deck := _start + _span * ((at.x - _start.x) / _span.x)
	if absf(at.x - target.x) > 1.3 or absf(at.z - deck.z) > 0.94 or absf(at.y - deck.y) > 0.65:
		return false
	if not matches(v):
		return false
	passed += 1
	return true
