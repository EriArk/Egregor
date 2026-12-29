# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A side pool fed from the right wall. Everything wet stays beside the
## centre of the dry passage. One surface for the water and moving spray.
const Bed := preload("formation.gd")
const SOURCE := Vector3(1.22, 1.28, 1.44)
const POOL := Vector3(1.01, .054, 1.73)
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
var water := Bed.Surface.new()
var rng: RandomNumberGenerator

func _init(bed: Bed) -> void:
	rng = bed.rng
	bed.block(SOURCE - UP * .28 - Z * .14, Vector3(.33, .27, .29),
			Vector2(-.016, .06), Bed.ROCK, true)
	_basin(bed)
	_stream(0.)
	_stream(.14)
	for i in 19:
		_drop(POOL + UP * .012, 2., rng.randf_range(.008, .021), i / 19.)
	for i in 27:
		var a := TAU * i / 27.
		var crown := bed.summit + Vector3(cos(a), -.22, sin(a)) * .86
		_drop(crown, 3., rng.randf_range(.013, .044), i / 27.)
	for i in 13:
		var p := Vector3(rng.randf_range(.90, 1.09), rng.randf_range(1.54, 1.91),
				rng.randf_range(1.48, 1.67))
		_drop(p, 4., rng.randf_range(.009, .02), rng.randf())

func _basin(bed: Bed) -> void:
	var n := 24
	var hub := water.vertex(POOL, Vector2.ZERO, Vector2.ZERO)
	for i in n:
		var v := Vector2.from_angle(TAU * i / n)
		var rim := v * Vector2(.425, .45) * rng.randf_range(.92, 1.10)
		var p := Bed.fit(POOL + Vector3(rim.x, 0., rim.y))
		var height := rng.randf_range(.14, .205)
		bed.block(p - UP * .054, Vector3(.119, height, .112), v * .026,
				Bed.ROCK, false, .65, 5)
		water.vertex(p, Vector2(0., 1.), rim)
	for i in n:
		water.triangle(hub, hub + 1 + i, hub + 1 + (i + 1) % n, false)

func _stream(branch: float) -> void:
	var start := water.points.size()
	for j in 13:
		var u := j / 12.
		# Arc over a lip with a vertical acceleration, not a scrolling plane.
		var p := SOURCE + Vector3(branch - .27 * u, .035 + .054 * u - 1.33 * u*u,
				.48 * u - .08 * u*u)
		for i in 5:
			var s := i * .5 - 1.
			water.vertex(p + Z * (.028 * (1. - s*s)), Vector2(1., u), Vector2(s, branch))
	for j in 12:
		for i in 4:
			var a := start + j * 5 + i
			water.quad(a, a + 1, a + 6, a + 5, false)

# Six vertices share one ballistic path. The shader offsets the whole
# droplet as a unit, keeping its silhouette from different camera heights.
func _drop(p: Vector3, kind: float, size: float, phase: float) -> void:
	var first := water.points.size()
	var axis := Vector2(phase, rng.randf())
	var tag := Vector2(kind, size)
	for v: Vector3 in [X, Z, -X, -Z, UP * 1.57, -UP * 1.57]:
		water.vertex(p + v * size, tag, axis)
	for i in 4:
		var j := (i + 1) % 4
		water.triangle(first + i, first + j, first + 4, false)
		water.triangle(first + j, first + i, first + 5, false)
