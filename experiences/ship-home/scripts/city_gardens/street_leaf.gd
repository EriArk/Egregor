# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Brush = preload("botany_mesh.gd")


# Rounded shoulders, convex midrib and a turned tip. A negative roll
# gives the hollow inner surface of a petal cradling the pool light.
static func draw(brush: Brush, p: Vector3, reach: Vector3, width: float,
		bow: float, roll: float, base: Color, young: Color) -> void:
	var side := Vector3.UP.cross(reach).normalized()
	var up := reach.cross(side).normalized()
	var a := p + reach * .33 + up * (bow * .83)
	var b := p + reach * .77 + up * (bow * .71)
	var w := side * width
	var dip := up * roll
	var left := up - side * .54 * signf(roll)
	var right := up + side * .54 * signf(roll)
	var shade := base.lerp(young, .44)
	var vein := brush.vertex(p + reach * .54 + up * bow, up, base.lerp(young, .78))
	var start := brush.vertex(p, up - reach.normalized() * .29, base)
	brush.vertex(a - w - dip, left, shade)
	brush.vertex(b - w * .82 - dip * .72, left, young.lerp(base, .29))
	brush.vertex(p + reach, up + reach.normalized() * .48, young)
	brush.vertex(b + w * .71 - dip, right, young.lerp(base, .18))
	brush.vertex(a + w * .91 - dip * .73, right, shade)
	for j in 6:
		brush.tri(vein, start + j, start + (j + 1) % 6)
