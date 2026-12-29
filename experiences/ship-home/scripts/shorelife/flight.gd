# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A continuous slope-limited flight around a thermal. Work out the climb
## once on landing, so even in dense forests there are no per-bird traces.
const Survey := preload("terrain.gd")
const SAMPLES := 40
const SCOUTS := 16
const UP := Vector3.UP
var center: Vector2
var radii: Vector2
var profile := PackedFloat32Array()
var rate: float
var start: float
var spacing: float
var scale: float
var frequency: float
var period: float
var ray := false
var members: Array[MeshInstance3D] = []

func _init(land: Survey, offshore := false) -> void:
	var seed_phase := (land.seed_id % 311) / 311.
	var floor_y := 4.55
	scale = 1.32
	rate = .274
	frequency = 2.56
	period = 6.4
	match land.biome:
		"reed":
			scale = 1.19
			floor_y = 3.45
		"autumn":
			scale = 1.08
			rate = .34
			frequency = 4.1
			period = 3.67
		"steppe":
			scale = 1.87
			floor_y = 7.6
			rate = .217
			frequency = 1.73
			period = 10.9
		"prism":
			ray = true
			scale = 1.64
			floor_y = 4.36
			rate = .154
	if offshore:
		# The outer circuit runs over the open water on the opposite
		# side of the pad, well above the incoming launch.
		center = Vector2(-.64, 35.)
		radii = Vector2(12.2, 16.1)
		rate *= 1.57
		floor_y = 16.25 + 1.4 * seed_phase
		start = PI + .57 - rate * 3.3
		spacing = .39
	else:
		_choose_pass(land, seed_phase)
		# Leave room for a follower's nose as the long, flexible tail
		# sweeps across the inside of the turn.
		spacing = (6.42 if ray else 4.36) / radii.x
		rate *= 20. / (radii.x + 2.)
		start = .42 + (seed_phase - .5) * .35 - rate * 5.6
	# The flock is staggered along the track. The clearance envelope
	# covers both lanes, extended wingtips and half a sample of travel.
	var step := TAU / SAMPLES
	for i in SAMPLES:
		var p := horizontal(step * i)
		var summit := land.canopy(p, 3.1 + .065 * maxf(radii.x,radii.y))
		# Check the centre and both edges of the flight corridor.
		var across := ((p-center) / (radii*radii)).normalized() * 2.46
		summit = maxf(summit, land.ground(p))
		summit = maxf(summit, maxf(land.ground(p-across),land.ground(p+across)))
		profile.append(maxf(floor_y, summit + 3.16))
	# Propagate required height back along both sides of each ridge.
	# Two laps take care of the seam. Then round the crests.
	for direction: int in [-1, 1]:
		for j in 2 * SAMPLES:
			var i := posmod(j * direction, SAMPLES)
			var d := horizontal(step * i).distance_to(horizontal(step * (i - direction)))
			profile[i] = maxf(profile[i], profile[posmod(i - direction, SAMPLES)] - .46 * d)
	# Average across a similar physical distance on the short tracks
	# so that the pitch changes gradually, even over a sharp peak.
	for pass_index in clampi(roundi(27. / radii.x), 1, 5):
		var raw := profile.duplicate()
		for i in SAMPLES:
			profile[i] = .25 * (raw[i - 1] + raw[(i + 1) % SAMPLES]) + .50 * raw[i]

# When the shoulder of the ridge rises behind the survey line the flock
# turns inside it. Favour open, broad sweeps over tight circles.
func _choose_pass(land: Survey, phase: float) -> void:
	var best := INF
	for option: Vector3 in [Vector3(3.,21.,13.), Vector3(4.,16.,8.7),
			Vector3(3.,13.,6.2), Vector3(9.,10.,5.), Vector3(0.,9.,5.),
			Vector3(13.,7.,4.25), Vector3(-5.,7.8,4.6),
			Vector3(15.,6.,3.05), Vector3(8.,6.65,3.1), Vector3(13.,5.7,2.96),
			Vector3(7.,6.,3.05), Vector3(17.,6.,3.05)]:
		var span := Vector2(option.y, option.z)
		var focus := Vector2(option.x + phase - .5, -16.52 - span.y)
		var score := (21. - span.x) * .62 + .22 * absf(focus.x-8.)
		var peak := .0
		# Rank candidates from the next uphill contour. Only the
		# selected one needs a full three-lane elevation profile.
		for j in SCOUTS:
			var a := TAU * j / SCOUTS
			var p := focus + Vector2(sin(a), cos(a)) * span
			# The tall, narrow rocks can fall between scouts on wide turns.
			var h := maxf(land.canopy(p, minf(3.15 + .096 * span.x, Survey.MARGIN)),
					land.ground(p + Vector2.UP * 2.46))
			peak = maxf(peak, h - .46 * p.distance_to(focus + Vector2.DOWN * span.y) - 2.)
			score += maxf(0., h - 3.) * .61 / SCOUTS
			if score + 1.32*peak >= best: break
		score += 1.32 * peak
		if score < best:
			best = score
			center = focus
			radii = span
		if best < 1.: break

func horizontal(a: float) -> Vector2:
	return center + Vector2(sin(a), cos(a)) * radii

func position_at(t: float, i: int) -> Vector3:
	var orbit := t * rate + start - i * spacing
	# Spend less time in the tight ends and glide along the straights.
	var a := orbit - .087 * sin(2. * orbit)
	var drift := t * .69 + i * 2.07
	var side := sin(i * 2.4) * .91 + .24 * cos(drift)
	var p := horizontal(a) + Vector2(sin(a), cos(a)) * side
	var u := fposmod(a / TAU, 1.) * SAMPLES
	var k := floori(u) % SAMPLES
	var y := cubic_interpolate(profile[k], profile[(k+1)%SAMPLES], profile[k-1],
			profile[(k+2)%SAMPLES], u - floorf(u))
	y += .69 * (i % 2) + .46 * sin(drift * .76) + .24 * sin(.39 * t + 1.8 * i)
	return Vector3(p.x, y, p.y)

func pose(t: float, wind: Vector2, night: float) -> void:
	for i in members.size():
		var flyer := members[i]
		var p := position_at(t, i)
		var before := position_at(t - .15, i)
		var after := position_at(t + .15, i)
		var heading := Basis.looking_at(after - before, UP)
		var acceleration := (before + after - 2. * p) / (.15 * .15)
		var bank := atan2(heading.x.dot(acceleration), 9.81)
		var size := scale * (1. if i == 0 else .91 if i % 2 else .76)
		var material := flyer.material_override as ShaderMaterial
		if ray:
			var tide := t * (2.05 + .12 * i) + i * 2.3
			p.y += sin(tide - .91) * .076
			material.set_shader_parameter("tide", tide)
			material.set_shader_parameter("night", night)
		else:
			# Glide between bouts of powered flight. The windward climb
			# lengthens a bout. The wrist and primaries trail the arm.
			var gust := clampf(Vector2(heading.z.x, heading.z.z).dot(wind), 0., 1.)
			var beat := fposmod(t + i * 2.02 + .67, period + .6 * sin(i * 1.3))
			var end := 1.24 + .56 * gust + .19 * i
			var lift := smoothstep(0., .29, beat) * (1. - smoothstep(end - .34, end, beat))
			var phase := beat * TAU * (frequency + .085 * i)
			var swing := lift * sin(phase)
			var flex := lift * cos(phase)
			var stroke := Vector3(.78 * swing - .081 * lift + .05 * sin(t * 1.4 + i),
					-.33 * flex - .28 * maxf(flex, 0.) + .04 * cos(t * 1.71 + i),
					.39 * flex - .08 * swing)
			material.set_shader_parameter("stroke", stroke)
			p.y -= .033 * swing
			heading *= Basis(Vector3.RIGHT, .025 * flex)
		heading *= Basis(Vector3.FORWARD, bank + .05 * sin(1.47 * t + i))
		flyer.transform = Transform3D(heading.scaled(Vector3.ONE * size), p)
