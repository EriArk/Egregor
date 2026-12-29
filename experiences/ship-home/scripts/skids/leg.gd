# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Kinematic chain from a gravity socket down to a surveyed triangle.
## All poses in the ship's flat landing frame, including during extraction.
const Kit := preload("hardware.gd")
const Coast := preload("res://scripts/atlas_coast.gd")
const SOCKET := 5.35 - 1.49
const STOW := 2.45
const BARREL := 1.19
const BALL := .272
const PIN := Vector3(0., .126, .155)
const ARM := .246
const OPEN := .454
var contact: Vector3
var normal: Vector3
var mount: Vector3
var facing: Basis
var take_up: float
var pressure := 0.
var slide := 0.
var socket: Transform3D
var sleeve: Transform3D
var guide: Transform3D
var damper: Transform3D
var ankle: Transform3D
var lower: Transform3D
var upper: Transform3D
var shoe: Transform3D


func _init(point: Vector3, up: Vector3) -> void:
	contact = point
	normal = up
	mount = Vector3(point.x, SOCKET, point.z)
	facing = Basis.looking_at(-Vector3(point.x, 0., point.z))
	# Higher shoes meet their surface first, before the valves equalise.
	take_up = .156 + .028 * point.y


func solve(rise: float, deploy: float) -> void:
	# The flight body remains horizontal. Free travel stops at the measured
	# height; only the short shock and its torque links fold under load.
	var extraction := smoothstep(.14, .46, deploy)
	var reach := smoothstep(.45, .81, deploy)
	var start := mount + Vector3.UP * (rise + STOW * (1. - extraction))
	var spare := maxf(0., rise - take_up)
	pressure = clampf(1. - rise / take_up, 0., 1.) * smoothstep(.81, .95, deploy)
	var sole := contact + Vector3.UP * (spare - Coast.GAP)
	# Look up the slope before the final sleeve leaves the receiver. This
	# also clears the uphill tread if the ship retracts before ascending.
	var level := Vector3.UP.lerp(normal, smoothstep(.27, .53, deploy)).normalized()
	shoe = Transform3D(Basis.looking_at(-facing.z.slide(level), level),
			(start - Vector3.UP * STOW).lerp(sole, reach))

	# A tilted plate moves the centre of its ball sideways. Aim at that
	# centre, keeping each barrel rigid and each pin in the bore of its mate.
	var ball := shoe.origin + shoe.basis.y * BALL
	var axis := (start - ball).normalized()
	var frame := Basis.looking_at(-facing.z.slide(axis), axis)
	var separation := OPEN - take_up * pressure
	slide = (start.distance_to(ball) - PIN.y - separation - BARREL) / 3.
	socket = Transform3D(frame, start)
	sleeve = Transform3D(frame, start - axis * (BARREL + slide))
	guide = Transform3D(frame, sleeve.origin - axis * slide)
	damper = Transform3D(frame, guide.origin - axis * slide)
	ankle = Transform3D(frame, ball)
	var angle := acos(separation / (2. * ARM))
	lower = Transform3D(frame * Basis(Vector3.RIGHT, angle), ankle * PIN)
	upper = Transform3D(frame * Basis(Vector3.RIGHT, -angle), lower * (Vector3.UP * ARM))


func draw(kit: Kit, i: int) -> void:
	kit.pose(&"socket", i, socket, pressure)
	kit.pose(&"sleeve", i, sleeve, pressure)
	kit.pose(&"guide", i, guide, pressure)
	kit.pose(&"damper", i, damper, pressure)
	kit.pose(&"ankle", i, ankle, pressure)
	kit.pose(&"link", 2*i, lower, pressure)
	kit.pose(&"link", 2*i+1, upper, pressure)
	kit.pose(&"shoe", i, shoe, pressure)
	# Even the distant silhouette sits flush on the same triangle.
	var column := Basis(shoe.basis.x, socket.origin - shoe.origin, shoe.basis.z)
	kit.pose(&"distant", i, Transform3D(column, shoe.origin), pressure)


func collision(kit: Kit, i: int) -> void:
	# Walking uses the actual collision mesh; the terrain renderer sits
	# Coast.GAP lower. The skirt reaches that lower plane, not an air gap.
	solve(0., 1.)
	var foot := Transform3D(shoe.basis, contact + normal * .091)
	kit.drum("Sole%d" % i, foot, .47, .182)
	var stem := Transform3D(ankle.basis, mount.lerp(ankle.origin, .5))
	kit.drum("Leg%d" % i, stem, .283, ankle.origin.distance_to(mount) + .19)
