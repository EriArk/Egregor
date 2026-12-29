# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A port is described once, in island metres. Relief, the public chart,
## service doors, street reservations and the walking graph use the same cuts.
const Channel = preload("channel.gd")
const District = preload("district.gd")
const RADIUS := Channel.RADIUS
const ANGLE := Channel.ANGLE
const KEY = "threshold-isle"
const LAST_FLOOR = Vector3(-30, .002, 48)
# The ship, cranes and corridors need the whole manoeuvring envelope.
# The low ground cover follows the actual slabs and circular landing pad.
const SERVICE_AREA := Rect2(-56, 35, 53, 21)
const SHIPYARD := [Vector3(-47.4,0,42), Vector2(16.2,12.8), "yard"]
const FERRY := [Vector3(-11.5,0,48), Vector2(15.,10.3), "wharf"]
# The wayfinding mark belongs at the foot of the bay, beyond the moving
# carriage. The landing pad centre itself is under the occupied hull.
const WALK_IN = Vector3(-30, 0, 60.65)
const LANDING = Vector3(-14, 6, 5)
const BUILDINGS = {
	# Centre of the room and the bearing of its front porch. The service
	# gallery opens 90 degrees clockwise from it in the floor plan.
	"reception": [Vector3(-24, 6, 4), 0.],
	"clinic": [Vector3(-36, 6, 4), 0.],
	"archive": [Vector3(-32, 6, -15), 0.],
	"dorm": [Vector3(-11, 6, -14), 0.],
	"cafe": [Vector3(1, 6, -6), 0.],
	"magic": [Vector3(14, 6, -12), 0.],
	"academy": [Vector3(0, 6, 10), -PI/2.],
	"lab": [Vector3(12, 6, 10), PI],
	"council": [Vector3(-32, 3, 28), PI/2.],
	"smith": [Vector3(8, 3, 28), 0.]
}
const OUTDOORS = {
	"portal": LANDING, "court": Vector3(24, 6, 13), "ring": Vector3(22, 3, 28),
	"range": Vector3(20, 3, 40), "yard": Vector3(-43, 0, 40), "quay": Vector3(-14, 0, 48),
	"alder": Channel.PIER, "capsules": Vector3(-50, .4, 14), "deck": LAST_FLOOR
}
const WALK = [
	"deck", "quay", "low", "fountain", "promenade", "portal", "bell", "academy"
]
const CORNERS = {
	"low": Vector3(-14, 0, 43), "fountain": Vector3(-14, 3, 28),
	"promenade": Vector3(-14, 6, 11), "bell": Vector3(-7, 6, 10),
	"awnings": Vector3(-24, 6, 11), "steps": Vector3(-36, 6, 11),
	"almanac": Vector3(-32, 6, -4), "plane": Vector3(-21, 6, -4),
	"almond": Vector3(-11, 6, -4), "table": Vector3(1, 6, 2),
	"prism": Vector3(12, 6, 2), "drill": Vector3(18, 6, 13),
	"winch": Vector3(-50, 6, -16), "west": Vector3(-41, 6, -4),
	"loans": Vector3(-23, 3, 28), "tempering": Vector3(15, 3, 28),
	"canvas": Vector3(8, 3, 35), "corner": Vector3(14, 3, 40),
	"ways": Vector3(-42, 0, 35), "gantry": Vector3(-39, 0, 44),
	"courtway": Vector3(-7, 6, 2), "lamp": Vector3(-2, 3, 28), "shop": Vector3(-2, 3, 35),
	"switch": Vector3(-23, 3, 21), "launch": Vector3(-19, 0, 48)
}
# The depot, landmarks and road are packed into the same catalog as every
# other named settlement. Auxiliary walkways are supplied by the route graph.
static func at(id: String) -> Vector3:
	if BUILDINGS.has(id):
		return BUILDINGS[id][0]
	if OUTDOORS.has(id):
		return OUTDOORS[id]
	if District.ENTRIES.has(id):
		return District.ENTRIES[id]
	if District.JUNCTIONS.has(id):
		return District.JUNCTIONS[id]
	return CORNERS[id]

static func frame(id: String) -> Transform3D:
	var yaw: float = BUILDINGS[id][1] if BUILDINGS.has(id) else 0.
	return Transform3D(Basis(Vector3.UP, yaw), at(id))

static func stop(id: String) -> Vector3:
	return WALK_IN if id == "deck" else at(id)

static func coordinates(p: Vector3) -> Array:
	return [p.x, p.y, p.z]

static func harbour(geo: Dictionary) -> Dictionary:
	var road: Array = []
	for name: String in WALK:
		road.append(coordinates(at(name)))
	var lots: Array = []
	for id: String in BUILDINGS:
		var center := at(id)
		var lane := 0
		for i in WALK.size():
			if center.distance_squared_to(at(WALK[i])) < center.distance_squared_to(at(WALK[lane])):
				lane = i
		lots.append({"id": KEY + "/" + id, "kind": id, "center": coordinates(center),
			"width": 8.5, "depth": 8.5, "radius": 6.05, "yaw": BUILDINGS[id][1],
			"road_node": lane, "footing": .22})
	return {"revision": 1, "terrain": geo, "road": road, "plots": lots}

static func covers(radius: float, angle: float, form: String) -> bool:
	return radius == RADIUS and is_equal_approx(angle, ANGLE) and form == "ridge"

# The central swale falls towards two berths. Keep high slopes and the
# original beach outside the occupied terraces. Hide the coarse backing
# below the cambers, including both breaks in grade on either ramp.
static func terrace(p: Vector2, land: float) -> float:
	return District.pad_height(p,_inner(p,land))

static func _inner(p: Vector2, land: float) -> float:
	var z := p.y
	var x := p.x
	var top := Vector2(maxf(absf(x) - 45., 0.), maxf(absf(z + 1.) - 22., 0.)).length()
	var yard := Vector2(maxf(absf(x + 28.) - 28., 0.), maxf(absf(z - 40.) - 22., 0.)).length()
	var range_cut := Vector2(maxf(absf(x - 32.) - 32., 0.), maxf(absf(z - 32.) - 16., 0.)).length()
	var west := Vector2(maxf(absf(x + 50.) - 10., 0.), maxf(absf(z - 10.) - 32., 0.)).length()
	var influence := minf(minf(top, yard), minf(range_cut, west))
	if influence > 16.:
		return land
	var t := clampf((z - 11.) / 17., 0., 1.)
	var terrace_y := 6. - 3. * t
	var bench := smoothstep(-12., -3., x) * smoothstep(15., 23., z)
	terrace_y = lerpf(terrace_y, 3., bench)
	var second := 3. * clampf((z - 28.) / 15., 0., 1.)
	terrace_y -= second * (1. - smoothstep(-12., 4., x))
	var plateau := 1. - smoothstep(11., 17., absf(x + 32.))
	terrace_y = lerpf(terrace_y, 3., plateau * smoothstep(9., 18., z) * (1. - smoothstep(31., 36., z)))
	var ramp := .4 + 5.6 * clampf((9. - z) / 25., 0., 1.)
	terrace_y = lerpf(terrace_y, ramp, 1. - smoothstep(-42.5, -40., x))
	# The airstrip, approach and freight terrace have their own tidal datum.
	var quay := (1. - smoothstep(-20., -17., x)) * smoothstep(27., 32., z)
	terrace_y = lerpf(terrace_y, 0., quay)
	terrace_y = lerpf(terrace_y, 0., smoothstep(39., 44., z) * (1. - smoothstep(-1., 5., x)))
	if x > 5.:
		terrace_y = lerpf(terrace_y, 6., smoothstep(5., 13., x) * (1. - smoothstep(16., 21., z)))
	var soften := .16 + .27 * (1. - smoothstep(0., 3.8, absf(z - 28.))) + .32 * (1. - smoothstep(0., 3.8, absf(z - 43.)))
	soften += .32 * (1. - smoothstep(0., 4., absf(z - 9.))) * (1. - smoothstep(-42.5, -40., x))
	# The two main civic ramps have a level run-in on either side.
	soften += .095 * (1. - smoothstep(2., 5., absf(x + 14.))) * smoothstep(14.,19.,z) * (1. - smoothstep(42.,46.,z))
	var ground := lerpf(terrace_y - soften, land, smoothstep(1., 15., influence))
	# Road cut beside the west clinic. Set the high side back from the
	# inside of the bend, wide enough for the actual polar triangles.
	if x < -37. and z > 21.:
		var verge := (1. - smoothstep(-41., -37., x)) * smoothstep(21., 27., z)
		ground = lerpf(ground, minf(ground, -.17), verge)
	if x > 11. and x < 20. and z > 12. and z < 28.:
		var access := clampf((z - 15.) / 13., 0., 1.)
		ground = minf(ground, 5.58 - 3. * access)
	return ground
