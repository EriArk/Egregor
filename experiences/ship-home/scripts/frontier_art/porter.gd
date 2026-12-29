# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A closed, visual freight circuit. Three cases are exchanged on two
## turntables. No item is spawned at a stop, even if frames are skipped.
const Kit := preload("kit.gd")
const AXIS := 8.99
const RADIUS := .628
const LINE := AXIS + RADIUS
const STOP := 2.885
const TRAVEL := 2.045
const TABLE := .85
const LEG := 9.0
# Cases return after six legs. Each tray has then made three half turns,
# so solve twelve legs before wrapping its actual orientation.
const CYCLE := 12.0 * LEG
var motor: MeshInstance3D
var ropes: MeshInstance3D
var spreader: MeshInstance3D
var trays: Array[MeshInstance3D] = []
var loads: Array[MeshInstance3D] = []

func _init(parent: Node3D, kit: Kit) -> void:
	kit.mount(parent, "rail")
	for side in [-1., 1.]:
		var tray := kit.mount(parent, "turntable", Vector3(AXIS, 0, STOP * side))
		tray.name = "NorthTray" if side < 0. else "SouthTray"
		trays.append(tray)
	motor = kit.mount(parent, "carriage")
	ropes = kit.mount(parent, "reeving")
	spreader = kit.mount(parent, "clamp")
	for colour in ["ff6636", "26c0ac", "f9bc45"]:
		var load_case := kit.mount(parent, "parcel", Vector3.ZERO, colour)
		load_case.name = "Case%d" % loads.size()
		loads.append(load_case)

func pose(clock: float) -> void:
	# Solve a whole pose rather than advancing a sequence of tweens. Returning
	# from a distant viewpoint, hiding the shore and rebuilding are stateless.
	var index := floori(fposmod(clock, CYCLE) / LEG)
	var phase := fposmod(clock, LEG)
	var south := index % 2 == 0
	var side := 1.0 if south else -1.0
	var roll := smoothstep(0., 3.82, phase)
	var lower := smoothstep(3.86, 4.95, phase)
	var lift := smoothstep(7.72, 8.94, phase)
	var open := smoothstep(4.98, 5.32, phase) - smoothstep(7.29, 7.63, phase)
	var swivel := smoothstep(5.39, 7.23, phase) * PI * side
	var z := side * STOP * (2. * roll - 1.)
	var height := lerpf(TRAVEL, TABLE, lower - lift)
	motor.position = Vector3(LINE, 3.55, z)
	spreader.position = Vector3(LINE, height + .744 + open * .197, z)
	ropes.position = spreader.position + Vector3.UP * .133
	ropes.scale.y = 3.125 - ropes.position.y

	var hub := Vector3(AXIS, TABLE, side * STOP)
	var spoke := Vector3.RIGHT.rotated(Vector3.UP, swivel) * RADIUS
	var incoming := index % 3
	var outgoing := (incoming + 1) % 3
	var resting := (incoming + 2) % 3
	var held := Vector3(LINE, height, z)
	loads[incoming].position = held if phase < 5.39 else hub + spoke
	loads[outgoing].position = hub - spoke if phase < 7.23 else held
	loads[resting].position = Vector3(AXIS - RADIUS, TABLE, -side * STOP)
	# Each of the three cases turns twice per three exchanges.
	loads[incoming].rotation.y = swivel + (0. if incoming == 0 else PI)
	loads[outgoing].rotation.y = swivel + (PI if incoming == 2 else 0.)
	loads[resting].rotation.y = PI if incoming == 1 else 0.
	trays[0].rotation.y = -PI * floorf(index * .5) + (0. if south else swivel)
	trays[1].rotation.y = PI * floorf((index + 1) * .5) + (swivel if south else 0.)
