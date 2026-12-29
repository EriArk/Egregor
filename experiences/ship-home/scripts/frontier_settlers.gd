# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## First landfall. Host owns the successful expedition, clock, lens switch,
## sound, skip and deployment. Everything here leaves with this one subtree.
const Launch := preload("settlers/launch.gd")
const Passenger := preload("settlers/passenger.gd")
const U := Vector3.UP
var duration: float = 11.6
var elapsed: float = .0
var launch: Launch
var crew: Array[Passenger] = []

func build(field, charter: bool) -> void:
	var entry: Dictionary = field.entry
	var livery: Array = Launch.Kit.LIVERY.get(entry.habitat.biome, Launch.Kit.LIVERY.orchard)
	launch = Launch.new()
	launch.name = "Launch"
	add_child(launch)
	launch.build(charter, Color(field.climate.recipe.ground), entry.land)
	for i in 3:
		var traveller := Passenger.new()
		add_child(traveller)
		traveller.join(launch, entry.key, i, Color(livery[0]))
		crew.append(traveller)

func _shot(lens: Camera3D, eye: Vector3, aim: Vector3, angle: float) -> void:
	lens.transform = Transform3D(Basis.looking_at(aim-eye, U), eye)
	# Keep the same blocking on narrower windows without changing the
	# camera's projection mode or its aspect policy.
	var size := lens.get_viewport().get_visible_rect().size if lens.is_inside_tree() else Vector2.ZERO
	if size.x > 0. and size.y > 0.:
		var scale_y := maxf(1., 1.60 * size.y / size.x)
		if lens.keep_aspect == Camera3D.KEEP_WIDTH:
			scale_y *= size.x / size.y
		angle = rad_to_deg(2. * atan(tan(deg_to_rad(angle*.5)) * scale_y))
	lens.fov = angle

func step(dt: float, lens: Camera3D) -> void:
	elapsed = minf(duration, elapsed + maxf(0., dt))
	var t := elapsed
	var dusk := 0.
	if lens.environment:
		dusk = 1. - smoothstep(.48, .574, lens.environment.ambient_light_energy)
	launch.pose(t, dusk)
	for traveller in crew:
		traveller.pose(t)
	if t < 2.84:
		# Follow the bank, then let the ship settle into the frame.
		var dock := smoothstep(-.56, 3.21, t)
		var center := launch.hull.transform * (Launch.PIVOT + U*.136 + Vector3.BACK*.53)
		var eye := Vector3(-7.015, 1.68 if launch.charter else .92, 5.97).lerp(Vector3(-7.29,2.38,4.48), dock)
		_shot(lens, eye, center, lerpf(56. if launch.charter else 67., 46., dock))
	elif t < 4.78:
		# A cut on the lock release. The boarding ramp swings toward us.
		var walk := smoothstep(2.43, 5.16, t)
		_shot(lens, Vector3(-10.93,.637,3.09).lerp(Vector3(-9.68,.94,2.865), walk),
			Vector3(-9.18,1.224,-.16).lerp(Vector3(-9.175,.907,.029), walk), lerpf(43., 45., walk))
	elif t < 7.46:
		# Dolly alongside the leading boots as they leave the warm cabin.
		var pace := (t - 4.78) / 2.68
		var at := crew[0].position
		_shot(lens, Vector3(-7.87,.855,1.86).lerp(Vector3(-7.42,.458,3.62), pace),
			Vector3(-9.177, .976, at.z-.123).lerp(Vector3(-9.24,.518,at.z-.355), pace),
			lerpf(38., 41.7, pace))
	else:
		# The other passengers fan out. Hold the greeting in a three-shot.
		var reveal := smoothstep(7.28, 10.12, t)
		var arc := smoothstep(6.96, 11.485, t)
		var eye := Vector3(lerpf(-10.98, -8.435, arc), lerpf(1.22, .989, arc), lerpf(5.43, 5.993, reveal))
		var aim := Vector3(-9.18, .751, 1.76).lerp(Vector3(-9.056, .545, 3.65), reveal)
		_shot(lens, eye, aim, lerpf(36., 48.2, reveal) - 2.6 * smoothstep(10.28, 12.01, t))
