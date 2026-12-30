# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One physical installation per building. Access derives from the present
## pilot, never from a printed number or the proximity of a passer-by.
const Lock = preload("../nearshore_arch/entry_lock.gd")
const Tray = preload("../nearshore_arch/intake_tray.gd")
const ACCESS := {"dorm":"key_claim","academy":"settle","lab":"touchdown","smith":"handoff"}
var locks := {}
var tray := Tray.new()
var _plate := ""
var _contents: Array[String] = []
var _allot := false
var _delay := 0.
var _keys := {}


func bind(isle) -> void:
	_delay = 0.
	locks.clear()
	for house: String in ACCESS:
		var lock := Lock.new()
		if lock.bind(isle,house):
			locks[house] = lock
	tray.bind(isle)


func refresh(p) -> void:
	_plate = p.room() if p != null and p.course.completed("allot") else ""
	_allot = p != null and p.course.completed("allot")
	_contents.clear()
	if _allot:
		_contents = p.remaining()
	for id: String in ACCESS:
		_keys[id] = p != null and (p.has_key(_plate) if id == "dorm" else p.course.completed(ACCESS[id]))


func granted(id: String) -> bool:
	return _keys.get(id,false)


# Both the route and the lesson change only after the same capsule clears
# either door. A centre point just across the sill still straddles it.
func entered(id: String, feet: Vector3) -> bool:
	return granted(id) and locks.has(id) and locks[id].inside(feet)


func step(day, isle, dt: float, feet: Vector3, reduced: bool) -> void:
	var local := feet.is_finite()
	# The same visible hatch opens as the visitor reaches the counter,
	# even if the first interaction will pause the island immediately.
	tray.step(dt,_allot,_contents,local and day.fixtures.nearest_tray(feet),reduced)
	for id: String in locks:
		var lock: Lock = locks[id]
		lock.step(dt,feet,granted(id),_plate if id == "dorm" else "",reduced)
	_delay = maxf(0.,_delay-dt)
	if not local or _delay > 0. or not entered("dorm",feet):
		return
	var p = day.pilot
	var h = day.h
	if p.course.completed("settle") or not p.course.completed("badge") or h.paused or h.riding \
			or isle.tram.riding() or h.walker.seated or h.speech.visible or day.opening.busy() \
			or not h.walker.is_on_floor() or not p.has_key(_plate):
		return
	if p.settle(_plate):
		day.refresh_guide()
	else:
		_delay = 3.
