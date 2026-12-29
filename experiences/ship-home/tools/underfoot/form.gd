# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Original miniature models in metres. Surfaces are thin, two-sided folds
## or closed lofts. Store sRGB paint, luminous inlay and glaze separately.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const SAME := Color(-1., -1., -1., 0.)
var points := PackedVector3Array()
var paint := PackedColorArray()
var gloss := PackedFloat32Array()
var glaze := .0

static func ink(hex: String, heat := .0) -> Color:
	return Color(Color(hex), heat)

static func ray(angle: float) -> Vector3:
	return X*cos(angle) + Z*sin(angle)

func tri(a: Vector3, b: Vector3, c: Vector3, first: Color, second := SAME, third := SAME) -> void:
	points.append(a)
	points.append(b)
	points.append(c)
	paint.append(first)
	paint.append(first if second == SAME else second)
	paint.append(first if third == SAME else third)
	for i in 3:
		gloss.append(glaze)

func strip(a: Vector3, b: Vector3, c: Vector3, d: Vector3, low: Color, high: Color) -> void:
	tri(a, b, c, low, low, high)
	tri(c, d, a, high, high, low)

# Profiles progress from a buried heel to the rim. A reversed radius
# creates an actual open mouth. Heights and tints can change per ring.
func loft(at: Vector3, axis: Vector3, n: int, radii: Array, heights: Array,
		colours: Array, phase := .0, squash := 1.) -> void:
	var east := (Z if absf(axis.z) < .8 else X).cross(axis).normalized()
	var north := axis.cross(east)*squash
	for i in n:
		var a := TAU*i/n + phase
		var b := TAU*(i+1)/n + phase
		var u := east*cos(a) + north*sin(a)
		var v := east*cos(b) + north*sin(b)
		var value := .077*(1. + sin(i*3.6+phase))
		for j in radii.size()-1:
			var p: Vector3 = at + axis*heights[j]
			var q: Vector3 = at + axis*heights[j+1]
			var low: Color = colours[j].darkened(value)
			var high: Color = colours[j+1].darkened(value)
			if radii[j+1] == .0:
				tri(p+u*radii[j],p+v*radii[j],q,low,low,high)
			elif radii[j] == .0:
				tri(p,q+v*radii[j+1],q+u*radii[j+1],low,high,high)
			else:
				strip(p+u*radii[j],p+v*radii[j],q+v*radii[j+1],q+u*radii[j+1],low,high)

func tube(a: Vector3, b: Vector3, r: float, s: float, base: Color, tip: Color, n := 3) -> void:
	var d := a.distance_to(b)
	loft(a,(b-a).normalized(),n,[r,s,.0],[.0,d-.002,d],[base,tip,tip])

# A fold along the full spine divides the two colours of a blade.
func blade(a: Vector3, b: Vector3, c: Vector3, across: Vector3, ridge: Vector3,
		dark: Color, tip: Color, lip := .0) -> void:
	var spine := b + ridge
	var mid := dark.lerp(tip,.72)
	var left := b - across
	var right := b + across
	tri(a, left, spine, dark, mid, mid.lightened(.26))
	tri(a, spine, right, dark, mid.lightened(.2), mid.darkened(.24))
	if lip > .0:
		strip(left, spine, c, c-across*lip, mid, tip)
		strip(spine, right, c+across*lip, c, mid.darkened(.14), tip)
	else:
		tri(left, c, spine, mid, tip, mid.lightened(.26))
		tri(spine, c, right, mid.lightened(.2), tip, mid.darkened(.24))

# Low angular pieces. The top facet is offset relative to the buried rim.
func chip(at: Vector3, along: Vector3, width: float, rise: float, shale: Color, face: Color) -> void:
	var across := along.normalized().cross(Y)*width
	var peak := at + along*.16 + across*.11 + Y*rise
	var base := [
		at-along*.86-across*.49,at-along*.34-across,at+along*.88-across*.52,
		at+along+across*.49,at-along*.81+across*.94]
	for i in base.size():
		var a: Vector3 = base[i]
		var b: Vector3 = base[(i+1)%base.size()]
		var p := a.lerp(peak,.37) + Y*rise*.31
		var q := b.lerp(peak,.37) + Y*rise*.31
		var top := face.darkened([.09,.24,.0,.16,.08][i])
		strip(a,b,q,p,shale,top.darkened(.3))
		tri(p,q,peak,top,top,face.lightened(.09))
		if at.y > .0:
			tri(a,b,at-Y*rise*.36,shale.darkened(.28))
