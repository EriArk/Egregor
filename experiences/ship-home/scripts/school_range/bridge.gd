# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A maintenance socket accepts an energy bridge, never damage. The viewer and
## the muzzle sample the same finite, two-sided glyph in the local deck frame.
const Machine = preload("../relic_machine.gd")
const Socket = preload("../relic_socket.gd")
const Belt = preload("../armory/loadout.gd")
const APPROACH := 24.


static func equipped(gear: Belt) -> String:
	if gear.in_range():
		return ""
	# first() favours belt order, then loose inventory. Never draw from a locker.
	var id := gear.first("ion")
	return id if not id.is_empty() and id in gear.slots() else ""


static func nearby(h, m: Machine) -> bool:
	if not h.day.pilot.course.graduated or h.riding or h.crew.bridge.guest or h.flight.remote_helm \
			or not is_instance_valid(m.frame) or not m.frame.is_visible_in_tree() \
			or m not in h.flight.machines or h.island_trail() != m:
		return false
	var p := m.frame.to_local(h.walker.global_position)
	if not p.is_finite():
		return false
	for i in m.circuit:
		var delta: Vector3 = m.nodes[i].p-p
		if absf(delta.y) < 1.6 and delta.length_squared() < APPROACH*APPROACH:
			return not equipped(h.day.pilot.gear).is_empty()
	return false


static func permitted(h, m: Machine) -> bool:
	if m.complete() or not h.walker.is_on_floor():
		return false
	var feet := m.frame.to_local(h.walker.global_position)
	var d: Vector3 = m.nodes[m.circuit[m.power]].p-feet
	return absf(d.y) < 1.6 and d.length_squared() < APPROACH*APPROACH


static func first(m: Machine, a: Vector3, b: Vector3) -> Dictionary:
	var origin := m.frame.to_local(a)
	var path := m.frame.to_local(b)-origin
	if not path.is_finite() or path.length_squared() < .000001:
		return {}
	var direction := path.normalized()
	var length := path.length()
	var contact := -1
	for i in m.circuit:
		var entry := Socket.hit(m,i,origin,direction,length)
		if entry >= 0. and entry <= length:
			contact = i
			length = entry
	if contact < 0:
		return {}
	var point := m.frame.to_global(origin+direction*length)
	return {"kind":"object","clear":true,"allowed":not m.complete() and contact == m.circuit[m.power],
		"tag":"circuit","material":"metal","id":m.key+"/"+m.nodes[contact].kind,"index":contact,
		"position":point,"distance":a.distance_to(point),"angle":0.,"height":0.}
