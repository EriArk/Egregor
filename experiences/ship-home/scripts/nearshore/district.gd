# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The city and the surveyor use the same deed boundaries. XZ in metres,
## then the finished floor datum. A sliver of soil remains under the paving.
## This class has no scene dependencies so it is also safe in the Atlas.
const LOTS := {
	"forge":[Rect2(-154,9,92,68),0.],
	"utility":[Rect2(-138,-54,74,52),6.],
	"residence":[Rect2(-58,-101,87,76),6.],
	"college":[Rect2(32,-75,91,68),6.],
	"campus":[Rect2(45,-7,47,24),6.],
	"green":[Rect2(72,22,56,34),3.],
	"depot":[Rect2(6,72,86,47),0.],
	"promenade":[Rect2(-7,46,13,54),0.]
}
const DATUM := .171
const ENTRIES := {
	"forge":Vector3(-62,0,40), "utility":Vector3(-64,6,-16),
	"residence":Vector3(-21,6,-25), "college":Vector3(32,6,-18),
	"campus":Vector3(59,6,17), "green":Vector3(72,3,32),
	"depot":Vector3(6,0,80), "embankment":Vector3(-2,0,56),
	"studios":Vector3(49.32,6,-40.62)
}

# Public stairways and avenues enter the same graph as the first day route.
# The axes are deliberately independent of the outer terrain tessellation.
const JUNCTIONS := {
	"locks":Vector3(-60,0,35), "northwest":Vector3(-50,6,-22),
	"residential":Vector3(-21,6,-22), "boulevard":Vector3(24,6,-22),
	"faculty":Vector3(24,6,-18), "colonnade":Vector3(40,6,-18), "lens":Vector3(24,6,-5),
	"nave":Vector3(18,6,2), "arcade":Vector3(24,6,20),
	"athletics":Vector3(59,3,32), "sorter":Vector3(-2,0,80),
	"parkwalk":Vector3(87,3,32), "trampark":Vector3(87,3,54),
	"descent":Vector3(87,3,56), "freight":Vector3(87,0,72), "loading":Vector3(87,0,80)
}
const PLACES := {
	"forge":"Assembly works", "utility":"Power gardens", "residence":"North terraces",
	"college":"Academy halls", "campus":"Practice wing", "green":"Tidal park",
	"depot":"Freight depot", "embankment":"South embankment", "studios":"Simulator hall"
}
# Corners of the gardens and the street bed that continue beyond lot edges.
# The last two values are height at the north and south ends.
const GRADES := [
	[Rect2(-57,-26,91,6.5),6.,6.],
	[Rect2(-27,-24,11,17),6.,6.],
	# Keep the top bench away from the capsule incline. The polar
	# triangles at X=-50 interpolate across the corner of this street.
	[Rect2(-55,-14.9,10,23.8),5.94,.18],
	[Rect2(-66,-21,21,6),6.,6.],
	[Rect2(19,-25,17,23),6.,6.],
	[Rect2(42,14,23,4.5),6.,6.],
	[Rect2(54,17.6,10,11.2),6.,2.95],
	[Rect2(54,28.5,22,6.5),3.,3.],
	[Rect2(72,20.2,28,4.1),3.,3.],
	[Rect2(-67,31.7,25,9.4),0.,0.],
	[Rect2(-17,50,16,10),0.,0.],
	[Rect2(81,56,12,12.6),3.,-.08],
	[Rect2(81,68.5,12,5),0.,0.]
]

# Keep the northbound stop on the boulevard. The finished surface, its
# walk contacts and the retaining course must agree about the recess.
static func college_slabs(lots: Dictionary) -> Array[Rect2]:
	var plot: Rect2 = lots.college[0]
	return [
		Rect2(40.,plot.position.y,plot.end.x-40.,plot.size.y),
		Rect2(plot.position.x,plot.position.y,40.-plot.position.x,-46.-plot.position.y),
		Rect2(plot.position.x,-14.,40.-plot.position.x,plot.end.y+14.),
	]

static func _fill(p: Vector2, level: float) -> float:
	for row: Array in GRADES:
		var surface: Rect2 = row[0]
		var extent := _margin(p,surface).length_squared()
		if extent > 36.:
			continue
		var fraction := clampf((p.y-surface.position.y)/surface.size.y,0.,1.)
		var target := lerpf(row[1],row[2],fraction)-.282
		if extent <= .08:
			return target
		level = lerpf(level,target,1.-smoothstep(0.,6.,sqrt(extent)))
	return level

static func _margin(p: Vector2, plot: Rect2) -> Vector2:
	return Vector2(maxf(0.,maxf(plot.position.x-p.x,p.x-plot.end.x)),
		maxf(0.,maxf(plot.position.y-p.y,p.y-plot.end.y)))

static func lot_at(p: Vector2, gap := 0.) -> String:
	for key: String in LOTS:
		var bounds: Rect2 = LOTS[key][0]
		if bounds.grow(gap).has_point(p):
			return key
	return ""

static func pad_height(p: Vector2, height: float) -> float:
	# The nearest two skirts meet without fighting over which side of
	# the gap owns a survey point. Inside a deed, its own datum always wins.
	var sum := 0.
	var weight := 0.
	var edge := 0.
	for key: String in LOTS:
		var lot: Array = LOTS[key]
		var delta := _margin(p,lot[0])
		var d2 := delta.length_squared()
		if d2 > 15.*15.:
			continue
		var level: float = lot[1]-DATUM
		if d2 < .01:
			return level
		var d := sqrt(d2)
		var w := 1.-smoothstep(1.,15.,d)
		edge = maxf(edge,w)
		var force := w*w/maxf(.0001,d2*d2)
		sum += level*force
		weight += force
	if weight <= 0.:
		return _fill(p,height)
	return _fill(p,lerpf(height,sum/weight,edge))
