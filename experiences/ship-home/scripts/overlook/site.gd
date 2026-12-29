# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## All coordinates here are metres from the landing mat, including the
## height of its walking surface. The apron lowers only the *visible* land.
const Coast := preload("../atlas_coast.gd")
const Seed := preload("../region_generator.gd")
const CENTRE := -Coast.PAD_FROM_CENTER
const AXIS := CENTRE / sqrt(CENTRE.x*CENTRE.x + CENTRE.y*CENTRE.y)
const ACROSS := Vector2(-AXIS.y, AXIS.x)
const INLAND := Vector3(AXIS.x, 0., AXIS.y)
const RIGHT := Vector3(ACROSS.x, 0., ACROSS.y)
const FLOOR_LIMIT := Coast.SEA_Y + .52
const WATCH := 4.1
# The existing low central fumarole in shorelife/terrain.gd. Leave the
# vent completely alone, including the 29 cm scatter of its first siting.
const VENT := Vector2(11.4,-17.4)
const EYE := {
	"orchard": 2.32, "autumn": 2.03, "fen": 2.0, "reed": 2.07,
	"prism": 2.01, "steppe": 1.94, "ember": 1.91
}
var coast := Coast.new(true)
var land: Dictionary
var key: String
var biome: String

# Called by grass/ground scatter. The capsule is in FIELD space, unlike
# BiomeLandscape.reserved(), which receives island-space coordinates.
static func reserved(p: Vector2, margin := 0.) -> bool:
	var nearest := AXIS * clampf(p.dot(AXIS), 13., 57.)
	return p.distance_squared_to(nearest) < (4. + margin) * (4. + margin)

func _init(entry: Dictionary) -> void:
	if entry.get("kind") != "island":
		return
	land = entry.land
	key = entry.key + "/overlook/v1"
	biome = entry.habitat.biome

func height(p: Vector2) -> float:
	return coast.shore_height(p + Coast.PAD_FROM_CENTER, land.radius, land.angle, land.form)

func point(d: float, w := 0.) -> Vector3:
	var p := AXIS*d + ACROSS*w
	return Vector3(p.x, height(p), p.y)

# Stop at the first unsuitable reach, even if there's a fine beach on
# the other side. Weather and district progress never move a discovery.
func _limit(end: float) -> float:
	var last := point(14.).y
	var d := 15.
	while d <= end:
		var y := point(d).y
		if y < FLOOR_LIMIT or absf(y-last) > .41:
			break
		for w: float in [-.67, .67]:
			if absf(y-point(d,w).y) > .255:
				return d - 1.
		last = y
		d += 1.
	return d - 1.

func _supported(at: Vector3) -> bool:
	if at.y < FLOOR_LIMIT:
		return false
	# Include the outer skirt of the stone or root. A low island can
	# have a perfectly dry path with a flooded shoulder on one side.
	var p := Vector2(at.x, at.z)
	# On a rift the steepest spoke often points exactly inland, between
	# two compass octants. Include that axis and both flanks of the cut.
	for i in 16:
		var y := height(p + AXIS.rotated(i*TAU/16.)*1.04)
		if y < Coast.SEA_Y + .24 or absf(y-at.y) > .235:
			return false
	return true

func _route(stand: Vector3) -> PackedVector3Array:
	# Same first turn as the district, then pass west of the eastern
	# instrument at *all* thirteen offsets. Clear the future bridge too.
	var route := PackedVector3Array([Vector3(7.38,0.,0.), Vector3(6.6,0.,-3.4),
			Vector3(5.09,0.,-6.42), Vector3(4.28,0.,-9.14), Vector3(5.72,0.,-11.78),
			point(15.)])
	if biome=="ember" and stand.dot(INLAND)>VENT.dot(AXIS):
		route.append(point(18.6,-1.88))
		route.append(point(22.7,-1.88))
	route.append(stand)
	return route

func survey() -> Dictionary:
	if biome not in EYE:
		return {}
	var span := 2.76 if biome=="ember" else 2.32 + .19*Seed.sample(key+"/span")
	var stagger := (Seed.sample(key+"/depth")-.5)*.96
	var d := _limit(41.+14.*Seed.sample(key+"/view")) - Seed.sample(key+"/lip")*.75
	# Work back from the best view until *both* banks have roots.
	while d >= 19.45:
		if biome=="ember":
			# Frame the live steam between the outcrops on short shores.
			# A longer walk passes to its west instead.
			if absf(d-WATCH-VENT.dot(AXIS)) < 3.06:
				d = VENT.dot(AXIS)+WATCH-3.06
		var stand := point(d - WATCH)
		var left := point(d + stagger, -span)
		var right := point(d - stagger, span)
		if (absf(stand.y-left.y) < .86 and absf(stand.y-right.y) < .86
				and _supported(left) and _supported(right)):
			var centre := (left + right)*.5
			return {"destination": stand, "waypoints": _route(stand), "forward": INLAND,
					"focus": centre + Vector3.UP*float(EYE[biome]), "distance": d,
					"banks": PackedVector3Array([left, right])}
		if d == 19.45:
			break
		d = maxf(19.45, d-.84)
	return {}
