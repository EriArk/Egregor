# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read-only projection of the scheduled feeder. It has no catalogue
## contact, cargo authority, world clock or coordinates of its own.
const Hull = preload("relay_hull.gd")
const Relay = preload("relay.gd")
const Route = Relay.Route
const FAR := 1850.0
const NEAR := 1640.0
const MOOR := Vector3(42, -24, -31)
var craft: Hull
var speed := 0.0
var _tick := -1
var _book: Dictionary = {}
var _leg: Dictionary = {}


func clear() -> void:
	_tick = -1
	_book = {}
	_leg = {}
	speed = 0.0
	if is_instance_valid(craft):
		craft.hide()
		craft.queue_free()
	craft = null


func _hide() -> void:
	speed = 0.0
	if is_instance_valid(craft) and craft.visible:
		craft.hide()
		craft.present(0, -1, 0.0, "idle", 0.0)


func servicing() -> bool:
	return is_instance_valid(craft) and craft.visible and not _leg.is_empty() \
			and _leg.phase in ["loading", "unloading"]


func berth() -> int:
	return _leg.site if servicing() else -1


func arrival() -> int:
	return _leg.start if servicing() else -1


func audible() -> bool:
	return speed > 0.2 and is_instance_valid(craft) and craft.is_visible_in_tree()


func refresh(nav, dt: float) -> void:
	var w = nav.world
	var home: Dictionary = w.ports[str(Route.HUB)]
	var sector: int = nav.sector
	if not home.has("relay") or (sector != w.R.CONTACTS[Route.HUB].sector \
			and sector != w.R.CONTACTS[Route.GARDEN].sector and sector != w.R.CONTACTS[Route.PASTURE].sector):
		if craft or _tick >= 0:
			clear()
		return
	var flight = nav.f
	# No local duplicates beside host traffic. A guest also stays hidden
	# while waiting for the first host sample or a replacement host.
	if nav.transit > 0.0 or flight.remote_helm or flight.traffic.native_fleet or flight.expedition.away() \
			or (nav.sky and (nav.sky.networked() or nav.sky.current() or nav.sky.region.ship.crew.bridge.guest)):
		_hide()
		return
	# New legs, crates and gates are committed on whole seconds. A load
	# or refused-save rollback can replace the book within the same tick.
	var at: float = w.now + w.fraction
	if _tick != w.now or not is_same(_book, home.relay):
		_book = home.relay
		_tick = w.now
		_leg = Relay.sample(w)
	if _leg.is_empty() or not _leg.visible or sector != _leg.sector:
		_hide()
		return
	var phase: String = _leg.phase
	var service := phase == "loading" or phase == "unloading"
	var pose := _leg
	if service or phase == "flight":
		pose = Route._pose(w, phase, _leg.site, _leg.to, _leg.start, _leg.until, at)
	var pos: Vector3 = pose.position
	var seen := is_instance_valid(craft) and craft.visible
	var radius := FAR if seen else NEAR
	if pos.distance_squared_to(flight.location) > radius * radius:
		_hide()
		return
	if not is_instance_valid(craft):
		craft = Hull.new()
		flight.add_child(craft)
		craft.build(flight.art)
	var duration: int = _leg.until - _leg.start
	var progress := clampf((at - _leg.start) / duration, 0.0, 1.0) if duration > 0 else 0.0
	speed = pose.speed
	# Back clear of the berth without an about-face. A fresh observer
	# can also join at the exact instant of departure or zero velocity.
	var direction: Vector3 = pose.velocity
	if service:
		direction = MOOR.slide(Vector3.UP)
	elif phase == "flight" and speed < 0.01:
		direction = Route._hold(w, _leg.to) - Route._hold(w, _leg.site)
	elif speed < 0.01:
		direction = -craft.basis.z if seen else MOOR
	var heading := direction.normalized()
	var up := Vector3.UP if absf(heading.y) < 0.995 else Vector3.RIGHT
	var target := Basis.looking_at(heading, up)
	var docked := service and progress >= .36 and progress <= .64
	var face := craft.basis.slerp(target, 1.0 - exp(-4.2 * dt)) if seen and dt > 0.0 and not docked else target
	craft.transform = Transform3D(face.orthonormalized(), pos)
	craft.present(int(_leg.units), int(_leg.get("source", -1)), speed, phase, progress)
	if not seen:
		craft.reset_physics_interpolation()
		craft.show()
