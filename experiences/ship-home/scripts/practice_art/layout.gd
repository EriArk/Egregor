# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Metres from the Nearshore beach origin. The three approaches come from -X.
const Site = preload("res://scripts/nearshore/site.gd")
const BOUNDS := {
	"court": AABB(Vector3(18.5,6,-2),Vector3(25.5,10,19.5)),
	"ring": AABB(Vector3(17,3,23),Vector3(15,6,9.5)),
	"range": AABB(Vector3(15,3,35),Vector3(47,8,11)),
}
const POINTS := {
	"court": Site.OUTDOORS["court"],
	"start": Vector3(26,6,13),
	"anchor": Vector3(33,10.8,13),
	"boots": Vector3(35,6,13),
	"reverse": Vector3(35,10.5,13),
	"landing": Vector3(36,8,4.5),
	"ramp_foot": Vector3(23.8,6,4.5),
	"catch_mat": Vector3(34,6,8.5),
	"ring": Site.OUTDOORS["ring"],
	"guard": Vector3(26.5,3,28),
	"dummy": Vector3(28,4,28),
	"range": Site.OUTDOORS["range"],
	"line_near": Vector3(23,3,37),
	"line_mid": Vector3(23,3,40),
	"line_far": Vector3(23,3,43),
	# Just beyond the open booth, below the right shoulder's view of
	# the 8 m plate. The first cut travels down and towards +Z.
	"pivot": Vector3(23.94,3.69,37.82),
	"plate_near": Vector3(31,4.15,37),
	"plate_mid": Vector3(41,4.15,40),
	"plate_far": Vector3(55,4.15,43),
}
const LANES := ["near","mid","far"]
# Front face of each fixed anvil. Moving vanes sit outside the strike surface.
const TARGETS := {
	"dummy": {"radius":.48, "material":"cloth", "armor":0., "shield":0.},
	"pivot": {"radius":.38, "material":"cloth", "armor":0., "shield":0.},
	"plate_near": {"radius":.76, "material":"wood", "armor":0., "shield":0.},
	"plate_mid": {"radius":.91, "material":"metal", "armor":32., "shield":0.},
	"plate_far": {"radius":1.02, "material":"metal", "armor":12., "shield":9.},
}
const THICKNESS := .18
const HALF_WIDTH := 2.
const RADIUS := 2.25
const CENTER := Vector3(38.75,8.25,13)
# A metre of extra lip carries the winch beyond the last boot position.
const RUN := 4.75
const ARC := PI*RADIUS
const LENGTH := 2.*RUN+ARC
const PANELS := 16
const LAND_HALF := 1.8

# The strip is open at both sides. Right along the entire U is beach +Z.
static func boot_frame(distance: float, z := 13.) -> Transform3D:
	var s := clampf(distance,0.,LENGTH)
	var angle := clampf((s-RUN)/RADIUS,0.,PI)
	var forward := Vector3(cos(angle),sin(angle),0)
	var up := Vector3(-forward.y,forward.x,0)
	var feet := CENTER-up*RADIUS
	feet.x -= maxf(0.,maxf(RUN-s,s-RUN-ARC))
	feet.z = clampf(z,CENTER.z-1.6,CENTER.z+1.6)
	return Transform3D(Basis(Vector3.BACK,up,-forward),feet)


static func boot_distance(feet: Vector3) -> float:
	var d := feet-CENTER
	if d.x > 0.:
		return RUN+atan2(d.x,-d.y)*RADIUS
	var x := clampf(-d.x,0.,RUN)
	return RUN-x if d.y <= 0. else RUN+ARC+x


static func support(feet: Vector3, up: Vector3) -> String:
	if not feet.is_finite() or not up.is_finite() or up.is_zero_approx():
		return ""
	var normal := up.normalized()
	if normal.y > .94:
		for id: String in ["start","landing"]:
			var offset: Vector3 = feet-POINTS[id]
			var margin := 1.12 if id == "start" else LAND_HALF-.3
			if absf(offset.y) <= .09 and Vector2(offset.x,offset.z).length() <= margin:
				return id
	var s := boot_distance(feet)
	var pose := boot_frame(s,feet.z)
	# The metal is faceted. At the middle of a chord the skin is 11 mm
	# inside the nominal radius. Do not count a nearby wall as the ceiling.
	if pose.origin.distance_to(feet) > .085 or normal.dot(pose.basis.y) < .96:
		return ""
	return "reverse" if s >= RUN+ARC+.25 else "boots"


static func respawn(feet: Vector3) -> Vector3:
	var best: Vector3 = POINTS.start
	for id: String in ["boots","catch_mat","ramp_foot"]:
		var p: Vector3 = POINTS[id]
		if p.distance_squared_to(feet) < best.distance_squared_to(feet):
			best = p
	return best
