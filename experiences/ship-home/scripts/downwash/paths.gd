# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A few metres of loose ground in front of each gravity socket. The only
## terrain reads are here, while the confirmed island index is still live.
const Coast := preload("../atlas_coast.gd")
const Skids := preload("../frontier_skids.gd")
const PER_FOOT := 20
const SIDE := .45
const DRY := Coast.SEA_Y + .12
const GRADE := .46


static func scatter(ground, gear: Skids, tile: int, mesh: Mesh, density: float) -> MultiMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = tile ^ hash(gear.position.snapped(Vector3.ONE * .25))
	var starts := PackedFloat32Array()
	for i in 4:
		starts.append(rng.randf_range(-PI, PI))
	var poses: Array[Transform3D] = []
	var data := PackedColorArray()
	# Interleave the jets so even the smallest prefix covers all four.
	var rows := clampi(roundi(PER_FOOT * density), 1, PER_FOOT)
	for layer in rows:
		for i in 4:
			var foot := gear.legs[i]
			var source := Vector2(foot.contact.x, foot.contact.z)
			var angle := starts[i] + layer * 2.399963 + rng.randf_range(-.63, .63)
			var dir := Vector2.from_angle(angle)
			var out := dir.dot(source.normalized())
			var slope := -dir.dot(Vector2(foot.normal.x, foot.normal.z)) / foot.normal.y
			# Opposing flows meet under the keel. More loose material escapes
			# outside the hull, with longer runs on the downhill side.
			var reach := lerpf(2.75, 5.75, smoothstep(-.88, .24, out))
			reach *= rng.randf_range(.66, 1.12) * clampf(1. - slope, .8, 1.15)
			var start := source + dir * rng.randf_range(.46, 1.23)
			var phase := rng.randf_range(.01, .99)
			var path := _sample(ground, gear.transform, start, dir, reach, i + phase)
			if not path.is_empty():
				poses.append(path[0])
				data.append(path[1])
	# The terrain index is about to be released. If quality increases
	# afterwards, let a second or third clump travel on an already
	# verified path with independent timing. At the original setting the
	# visible prefix includes each sampled track exactly once.
	var measured := poses.size()
	var capacity := floori(float(measured * PER_FOOT) / rows)
	for i in range(measured, capacity):
		var old := i % measured
		var knots := data[old]
		knots.a = floorf(knots.a) + rng.randf_range(.01, .99)
		poses.append(poses[old])
		data.append(knots)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i, poses[i])
		batch.set_instance_custom_data(i, data[i])
	return batch


static func _sample(ground, frame: Transform3D, start: Vector2, dir: Vector2,
		run: float, phase: float) -> Array:
	var side := Vector2(-dir.y, dir.x)
	var at := frame * Vector3(start.x, 0., start.y)
	var line := frame.basis * Vector3(dir.x, 0., dir.y)
	var along := Vector2(line.x, line.z)
	var origin := Vector2(at.x, at.z)
	var y := PackedFloat32Array()
	y.resize(9)
	# Sample between the knots too. A crest, cliff or inlet in the middle
	# of a path is sufficient to reject it. Never span to the far bank.
	for j in 9:
		var h: float = ground.height(origin + along * (run * .125 * j))
		if not is_finite(h) or h <= DRY:
			return []
		if j > 0 and absf(h - y[j-1]) > GRADE * run * .125:
			return []
		y[j] = h
	for j in [1, 3, 5, 7]:
		if absf(.5 * (y[j-1] + y[j+1]) - y[j]) > .037:
			return []
	var mid := origin + along * (run * .5)
	var across := Vector2(-along.y, along.x) * SIDE
	var a: float = ground.height(mid - across)
	var b: float = ground.height(mid + across)
	if not is_finite(a) or not is_finite(b) or minf(a, b) <= DRY:
		return []
	var bank := (b - a) / (2. * SIDE)
	if absf(bank) > GRADE or absf((b + a) * .5 - y[4]) > .055:
		return []
	# Local X runs 0..1 along the chord, local Z is one metre across.
	# At each quarter the shader adds back the measured residual height.
	var chord := Vector3(dir.x * run, y[8] - y[0], dir.y * run)
	var tangent := Basis(chord, Vector3.UP, Vector3(side.x, bank, side.y))
	var point := Vector3(start.x, y[0] - frame.origin.y - Coast.GAP, start.y)
	var knots := Color(y[2] - lerpf(y[0], y[8], .25), y[4] - lerpf(y[0], y[8], .5),
			y[6] - lerpf(y[0], y[8], .75), phase)
	return [Transform3D(tangent, point), knots]
