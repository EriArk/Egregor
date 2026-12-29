# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/lumi/form.gd"
## Offline lofts. UV2 stores emissive sap / mineral content and flexibility.
## UV stores the radial and height deltas of a flower's second pose.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var bud := PackedVector2Array()
var source := Vector3.ZERO
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 270126

func mesh() -> ArrayMesh:
	bud.resize(pos.size())
	var arrays := bake().surface_get_arrays(0)
	arrays[Mesh.ARRAY_TEX_UV] = bud
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if source != Vector3.ZERO:
		shape.set_meta(&"source", source)
	return shape

func radial(angle: float) -> Vector3:
	return X*cos(angle) + Z*sin(angle)

func rand(a: float, b: float) -> float:
	return rng.randf_range(a,b)

# Tapered profiles follow each joint without changing the winding at a bend.
func stem(line: PackedVector3Array, widths: Array, base: Color, tip: Color,
		n := 7, bend := 0., light := 0.) -> void:
	var east := Vector3.ZERO
	for i in line.size():
		var t := float(i)/(line.size()-1)
		var axis := (line[mini(i+1,line.size()-1)] - line[maxi(0,i-1)]).normalized()
		east = east.slide(axis).normalized()
		if east.is_zero_approx():
			east = axis.cross(Z if absf(axis.z)<.85 else X).normalized()
		ring(line[i], east*widths[i], east.cross(axis)*widths[i],
				base.lerp(tip,t), n, light*t, bend*t)
		if i: join(n)

# Cupped, two-faced lancet. A light midrib separates the two halves.
func leaf(a: Vector3, b: Vector3, c: Vector3, across: Vector3,
		base: Color, tip: Color, light := 0., bend := .7) -> void:
	var ridge := across.cross(c-a).normalized()*across.length()*.34
	var start := pos.size()
	for j in 4:
		var u: float = [0.,.37,.72,1.][j]
		var p := a.lerp(b,u).lerp(b.lerp(c,u),u)
		var r: float = [.025,1.,.69,.01][j]
		var dye := base.lerp(tip,u)
		vertex(p-across*r, dye, light*u, bend)
		vertex(p+ridge*r, dye.lightened(.13), light*(.24+.76*u), bend)
		vertex(p+across*r, dye.darkened(.08), light*u, bend)
		if j: join(3,false)
	# Match joint flexibility along the midrib. Only the tip flutters freely.
	for i in range(start,pos.size()):
		effects[i].y *= .52+.48*float(i-start)/11.

# Faceted, closed stone, from a broken base up to a sharpened tip.
# Duplicate the side seams so the prism planes remain sharp in raking light.
func shard(base: Vector3, top: Vector3, radius: float, sides: int, dark: Color,
		colour: Color, light: float, flare := .76, phase := .0) -> void:
	var axis := top-base
	var x := axis.cross(Z if absf(axis.normalized().z)<.85 else X).normalized()
	var z := x.cross(axis).normalized()
	for i in sides:
		var a := phase+TAU*i/sides
		var b := phase+TAU*(i+1)/sides
		var shine := colour.lerp(dark, rand(.06,.57))
		var h := rand(.92,1.08)
		for j in 4:
			var u: float = [0., .16, flare, 1.][j]
			var w: float = [.77, 1., .84, .012][j]
			var dye := dark.lerp(shine,minf(1.,u*1.47))
			if j == 3: dye = colour.lightened(.25)
			for angle: float in [a,b]:
				var p := base+axis*u+(x*sin(angle)+z*cos(angle))*radius*w
				vertex(p,dye,light*u*u*h,0.)
			if j: join(2,false)
