# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Static architecture only. The caller owns the floor, actors, working devices
## and flight registration. Front is +Z, service gallery exits along +X.
const Joinery = preload("joinery.gd")
const Rooms = preload("rooms.gd")
const Walls = preload("walls.gd")
const Roofs = preload("rooflines.gd")
const Signs = preload("landmarks.gd")
# Centre of the cable seat. The street line leaves along local +Z.
const STREET_SOCKET := Walls.STREET_SOCKET

# Trade enamel, secondary trim, liner, lamp glass, patina.
const TRADES := {
	"reception": ["bb513a","ffbb57","ffe5b9","ffe0a1",.45],
	"clinic":    ["279c9d","b6f3da","eef6dc","75ffdf",.09],
	"dorm":      ["c5623c","f4c75b","ffdfa0","ffd59b",.67],
	"cafe":      ["b33e42","ffdc93","ffcb90","ffb65a",.58],
	"archive":   ["46506a","ac7040","ecc897","ffbb6b",.97],
	"academy":   ["0c979f","ffc353","ffe4ad","92f4f6",.23],
	"lab":       ["376bb1","79dbeb","d9e6e5","78eaff",.12],
	"magic":     ["69418e","5ad7c9","e5c9bf","94fff2",.41],
	"smith":     ["404656","de5233","ca916d","ff9b49",.83],
	"council":   ["284c77","e1a445","fce4bd","ffd97d",.37]
}

func mount(parent: Node3D, art, layer: int, kind: String, at: Vector3, yaw: float) -> Dictionary:
	if not TRADES.has(kind) or not is_instance_valid(parent) or not is_instance_valid(art):
		push_error("A Nearshore house needs a known trade, a parent and ShipInterior: "+kind)
		return {}
	if not at.is_finite() or not is_finite(yaw) or layer <= 0:
		push_error("Invalid Nearshore house placement: "+kind)
		return {}
	var kit := Joinery.new(kind,Transform3D(Basis(Vector3.UP,yaw),at),layer,TRADES[kind])
	Rooms.new().build(kit)
	Walls.new().build(kit)
	Roofs.new().build(kit)
	Signs.new().build(kit)
	return kit.install(parent)
