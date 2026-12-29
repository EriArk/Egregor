# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The dim fen carries broad-winged moths. Fast, four-winged skimmers
## patrol the reed beds and hold briefly above the shallows between darts.
const MODELS := "res://assets/shorelife/"
const Y := Vector3.UP
var skimmer: bool
var phase: float
var homes := PackedVector3Array()
var members: Array[MeshInstance3D] = []

func _init(parent: Node3D, reed: bool, seed_id: int, sites: PackedVector3Array) -> void:
	skimmer = reed
	phase = (seed_id % 3571) / 3571. * TAU
	homes = sites
	var shape := load(MODELS + ("skimmer.res" if skimmer else "moth.res")) as ArrayMesh
	for i in sites.size():
		var node := MeshInstance3D.new()
		node.name = ("Skimmer" if skimmer else "Moon moth") + str(i)
		# A distant pool may be culled on the first tick. Keep the mesh
		# at that pool even before its first pose.
		node.position = sites[i]
		node.mesh = shape
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/shorelife_flutter.gdshader")
		paint.set_shader_parameter("skimmer", skimmer)
		node.material_override = paint
		node.extra_cull_margin = .63
		node.visibility_range_end = 58.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
		members.append(node)

func pose(t: float, wind: Vector2, night: float, rain: float, eye: Vector3) -> void:
	for i in members.size():
		var node := members[i]
		var origin := homes[i]
		if origin.distance_squared_to(eye) > 65. * 65.: continue
		var angle := phase + 2.4 * i
		var size := 1. - .17 * sin(angle)
		var pace := t * (1. + .09 * sin(angle * 2.)) + angle
		var flutter := pace * TAU * (10.6 if skimmer else 3.46)
		var direction: Vector3
		var bank: float
		var p: Vector3
		if skimmer:
			# The body turns ahead of a dart, then pitches up to brake.
			var u := pace * .56
			var step := floorf(u)
			var f := fposmod(u, 1.)
			var a := _perch(step)
			var b := _perch(step+1.)
			var dash := smoothstep(.39, .82, f)
			p = a.lerp(b, dash) + Y * (.13*sin(PI*dash)+.043*cos(5.*pace))
			var turn := (step + smoothstep(.05, .43, f)) * 2.4
			direction = Vector3(-sin(turn-1.2), .09 - .27*sin(dash*TAU), cos(turn-1.2))
			bank = .23 * sin(dash*PI)
			size *= .76
		else:
			var a := .87 * pace
			p = Vector3(.96*sin(a), 2.31 + .38*sin(2.1*a) + .12*cos(3.4*a), .62*sin(2.*a))
			direction = Vector3(.96*cos(a), .34*cos(2.1*a), 1.24*cos(2.*a))
			bank = .26 * sin(a)
		p.y += .032 * sin(flutter-.64) - rain * .38
		p += Vector3(wind.x,0.,wind.y) * (.22+.091*sin(pace))
		var attitude := Basis.looking_at(direction, Y) * Basis(Vector3.FORWARD,bank)
		node.transform = Transform3D(attitude.scaled(Vector3.ONE*size),origin+p)
		var skin := node.material_override as ShaderMaterial
		skin.set_shader_parameter("stroke", Vector2(sin(flutter),cos(flutter)))
		skin.set_shader_parameter("night", night)

static func _perch(step: float) -> Vector3:
	return Vector3(cos(step*2.4),1.51 + .31*sin(step*1.65),sin(step*2.4)) * .88
