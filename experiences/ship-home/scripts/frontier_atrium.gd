# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Interior only. The existing field visit owns admission, input, interaction,
## camera, time, saves, landing pad and teardown. All points are room-local.
# FieldLanding coordinates. The centreline at x=112 crosses the sounding
# mast and the prism beacon at this depth. Clear their full swept volume,
# including the panoramic rear wall, and stay inside the field leash.
const OFFSET := Vector3(85,-112,0)
const Fitout = preload("atrium/fitout.gd")
const Deck = preload("atrium/deck.gd")
const Shift = preload("atrium/shift.gd")
const Ports = preload("anchorages/port.gd")

var spawn := Vector3(0,.08,3.82)
var yaw := .0
var gate := Vector3(0,0,6.58)
var desk := Vector3(0,.79,-3.28)
var approach := Vector3(0,0,-2.45)
var waypoints := PackedVector3Array()
var family: String
var _kit: Fitout
var _shift: Shift
var _clock := .0


func build(entry: Dictionary, walk_layer: int, art: ShipInterior) -> void:
	if _kit:
		return
	name = "FrontierAtrium"
	family = Ports.distant_style(entry)
	waypoints = PackedVector3Array([spawn, Vector3(0,0,1.88), Vector3.ZERO, approach])
	_kit = Fitout.new(entry, family)
	_kit.install(self, art)
	var deck := Deck.new()
	add_child(deck)
	deck.fit(walk_layer, _kit.cart)
	_shift = Shift.new()
	add_child(_shift)
	_shift.install(entry, _kit)
	tick(0., spawn)


func tick(dt: float, walker_position: Vector3) -> void:
	if not _kit:
		return
	_clock += dt
	var lever := smoothstep(-.6,.72,sin(_clock*1.43 + _kit.phase))
	_kit.move(_clock, lever)
	_shift.pose(_clock, walker_position, lever)


func train() -> Vector3:
	return _kit.car.position if _kit else Vector3.INF


func machine() -> Vector3:
	return _kit.instrument.position if _kit else Vector3.INF
