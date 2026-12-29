# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A gravity-fed sheet and two narrower streamers. Horizontal travel is
## linear in flight time, vertical displacement quadratic. The same end
## point drives the spreading ripples, spray and reflected light.
const Shell = preload("shell.gd")
const Surface = Shell.Surface
var spray := Surface.new()


func _init(shell: Shell) -> void:
	var width := .51 if shell.cut.layout == "rift" else .74
	for strand: float in [0., -1., 1.]:
		_stream(shell.water, shell.lip, shell.fall, width, strand)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(shell.cut.sample("spray") * 268435456.)
	for i in 84:
		var phase := rng.randf()
		var r := rng.randf_range(.32, 1.94)
		var a := rng.randf() * TAU
		var size := rng.randf_range(.018, .078)
		var p := shell.fall + Vector3(cos(a) * r, rng.randf_range(.12, .92), sin(a) * r)
		var start := spray.points.size()
		for uv: Vector2 in [Vector2(-1., -1.), Vector2(1., -1.), Vector2(1., 1.), Vector2(-1., 1.)]:
			spray.vertex(p, uv, Vector2(phase, size))
		spray.quad(start, start + 1, start + 2, start + 3, false)


func _stream(mesh: Surface, top: Vector3, foot: Vector3, width: float, strand: float) -> void:
	var n := 12 if strand == 0. else 6
	var radius := width if strand == 0. else .09
	var start := mesh.points.size()
	for i in 13:
		var t := i / 12.
		var p := top.lerp(foot, t)
		p.y = top.y * (1. - t * t) - .072 * t
		p.x += strand * (width * .92 + .37 * t)
		p.z += .06 + strand * .17 * t
		var w := radius * (.78 + .22 * cos(t * 5.36))
		for j in n:
			var a := TAU * j / n
			var ripple := .05 * sin(t * 11. * j) * t
			var q := p + Vector3(cos(a) * w, 0., sin(a) * (.38 * radius + ripple))
			mesh.vertex(q, Vector2(1., 0.), Vector2(cos(a) + 1.22 * strand, t))
		if i:
			mesh.join(start + (i - 1) * n, start + i * n, n, false)
