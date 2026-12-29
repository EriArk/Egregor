# SPDX-License-Identifier: GPL-3.0-or-later
extends "../island_trail.gd"
## Keep the walkable graph alive across scenery eviction. Internal bends and
## intersections are navigation points, never destinations in the field book.
const Site = preload("site.gd")
const District = Site.District
const Lang = preload("../game_language.gd")
const Guide = preload("../academy_day/guide.gd")
const HANDS = {
	"portal": Vector3(1.56, 0, .62), "yard": Vector3(-1.45, 0, 0),
	"quay": Vector3(1.48, 0, -.5), "court": Vector3(0, 0, -1.45),
	"ring": Vector3(0, 0, -1.45), "range": Vector3(0, 0, -1.45)
}
var corners: Dictionary[String, int] = {}
var lanes: Array[Dictionary] = []

func _init() -> void:
	key = Site.KEY
	seed_key = "nearshore/v1/" + key
	title = "Threshold Isle"
	for id: String in Site.OUTDOORS:
		stop(id)
	for id: String in Site.BUILDINGS:
		stop(id)
	for id: String in District.ENTRIES:
		var place := Lang.t(District.PLACES[id],"school-map")
		add_node(place, Site.stop(id), 1.93, id)
		places[id] = place
	for id: String in Site.CORNERS.keys() + District.JUNCTIONS.keys():
		corners[id] = guide.get_available_point_id()
		guide.add_point(corners[id], Site.at(id))
	# The rehearsal and public landing run down to different aprons.
	street("deck launch", 2.35, {"launch": [Vector3(-22.4, 0, 60.65), Vector3(-19, 0, 54)]})
	street("launch quay low fountain promenade portal", 4.62)
	street("alder quay", 2.34)
	street("deck gantry", 2., {"gantry": [Vector3(-36, 0, 60.65), Vector3(-39.4, 0, 54)]})
	street("gantry yard", 1.84)
	street("yard ways", 2., {"ways": [Vector3(-43, 0, 36)]})
	street("ways capsules winch", 1.85, {"capsules": [Vector3(-42, 0, 32),Vector3(-50, .4, 30)]})
	street("winch west", 1.86, {"west": [Vector3(-41, 6, -16)]})
	street("west almanac plane almond", 1.94)
	street("archive almanac", 2.02)
	street("almond dorm", 2.05)
	street("almond courtway table", 1.96, {"courtway": [Vector3(-7, 6, -4)]})
	street("cafe table prism lab", 2.18)
	street("prism magic", 2., {"magic": [Vector3(14, 6, -2)]})
	street("prism nave drill", 2.42)
	street("drill court", 2.05)
	street("steps awnings promenade bell academy", 3.65)
	street("clinic steps", 2.43)
	street("reception awnings", 2.42)
	street("reception portal", 1.95, {"portal": [Vector3(-18, 6, 4)]})
	street("bell courtway", 2.)
	street("steps switch loans fountain lamp shop canvas smith", 2., {"switch": [Vector3(-36, 6, 14.6)]})
	street("council loans", 2.18)
	street("smith tempering ring", 2.04)
	street("tempering corner range", 1.92)
	street("canvas corner", 1.97, {"corner": [Vector3(8, 3, 40)]})
	street("academy lamp", 2.25, {"lamp": [Vector3(0, 6, 16)]})
	street("drill tempering", 1.84, {"tempering": [Vector3(17.8, 6, 16.4), Vector3(14.5, 6, 16.4)]})
	street("portal courtway", 1.97, {"courtway": [Vector3(-9, 6, 5)]})

	street("ways locks forge", 4.4, {"forge":[Vector3(-60,0,40)]})
	street("utility winch northwest residential boulevard", 4.26)
	street("plane residential residence", 4.66)
	street("boulevard faculty lens nave", 4.08, {"nave":[Vector3(18,6,-5)]})
	street("faculty college colonnade", 5.12)
	# Follow the existing paved avenue through the arch. Turning before
	# the broad crossing would send a walker into its north pier.
	street("colonnade studios", 3.5, {"studios":[Vector3(59,6,-18),Vector3(59,6,-40.62)]},true)
	street("court arcade campus", 3.88, {"campus":[Vector3(51,6,20),Vector3(56,6,17)]})
	street("campus athletics green", 4.)
	street("alder embankment sorter depot", 4.64)
	street("green parkwalk trampark descent", 4., {}, true)
	street("descent freight", 4.)
	street("freight loading depot", 4., {}, true)

func stop(id: String) -> void:
	var label: String = Guide.LANDMARKS.get(id, "Alder · 06" if id == "alder" else "Clinic · ring of lights")
	add_node(Guide.text(label), Site.stop(id), 1.55, id)
	places[id] = Guide.text(label)

func staff(id: String) -> Vector3:
	return Site.frame(id) * HANDS.get(id, Vector3(1.5, 0, -1.4))

func project(p: Vector3) -> Vector2:
	return Vector2(p.x + .07 * p.z, p.z - p.y * .25)

# Flat landings end before the ramp. Geometry, wayfinding and the timetable
# all use the same breaks in grade, including the long clinic apron.
static func sill(p: Vector3) -> float:
	# At a descent leave the full crossing on level ground. The corner
	# radius is shared with paving, route height interpolation and walkers.
	if p == Site.OUTDOORS.capsules:
		return 5.22
	if p == Site.CORNERS.promenade or p == Site.CORNERS.fountain or p == Site.CORNERS.low:
		return curb(4.62)
	if p == Site.CORNERS.winch:
		return curb(4.26)
	if p == District.ENTRIES.campus or p == District.JUNCTIONS.athletics:
		return curb(4.)
	return 1.37

static func curb(width: float) -> float:
	return maxf(1.42,width*.5+.27)

static func ramp(a: Vector3, b: Vector3) -> PackedVector3Array:
	if is_equal_approx(a.y,b.y):
		return PackedVector3Array([a,b])
	var dir := (b-a).slide(Vector3.UP).normalized()
	if (b-a).dot(dir) < sill(a)+sill(b)+.15:
		return PackedVector3Array([a,b])
	return PackedVector3Array([a,a+dir*sill(a),b-dir*sill(b),b])

static func tread(a: Vector3, b: Vector3, t: float) -> Vector3:
	var line := ramp(a,b)
	var p := a.lerp(b,t)
	if line.size() == 4:
		var dir := (b-a).slide(Vector3.UP).normalized()
		p.y = lerpf(a.y,b.y,clampf((p-line[1]).dot(dir)/(line[2]-line[1]).dot(dir),0.,1.))
	return p

func street(order: String, width: float, via: Dictionary = {}, paved := false) -> void:
	var names := order.split(" ")
	for i in range(1, names.size()):
		var u: String = names[i-1]
		var v: String = names[i]
		var start: int = stops.get(u, corners.get(u, -1))
		var finish: int = stops.get(v, corners.get(v, -1))
		var pts := PackedVector3Array([Site.stop(u)])
		for p: Vector3 in via.get(v, []):
			pts.append(p)
		pts.append(Site.stop(v))
		var path := PackedVector3Array([pts[0]])
		for j in range(1, pts.size()):
			var a := pts[j-1]
			var b := pts[j]
			# Carry both sides of a broad doorway beyond the sill. Match the
			# frontage here so street paving and plant exclusion agree.
			var entrance := (j == 1 and Site.BUILDINGS.has(u)) or (j == pts.size()-1 and Site.BUILDINGS.has(v))
			var cross := maxf(2.90,width) if entrance else width
			lanes.append({"a": a, "b": b, "width": cross, "paved": paved, "room_a": u if j == 1 else "",
				"room_b": v if j == pts.size()-1 else ""})
			var line := ramp(a,b)
			for m in range(1,line.size()):
				var count := ceili(line[m-1].distance_to(line[m]) / 1.35)
				for k in range(1, count + 1):
					path.append(line[m-1].lerp(line[m], float(k)/count))
		link(start, finish, path, "walk" if is_equal_approx(pts[0].y, pts[-1].y) else "stair")

func shade() -> Dictionary:
	var buildings: Array[Rect2] = []
	for entry: Array in District.LOTS.values():
		buildings.append(entry[0])
	for id: String in Site.BUILDINGS:
		var point := Site.at(id)
		buildings.append(Rect2(point.x-4.47,point.z-4.47,8.94,8.94))
	var links := PackedVector4Array()
	var radii := PackedFloat32Array()
	for lane: Dictionary in lanes:
		if lane.paved or lane.a.distance_squared_to(lane.b)<.01:
			continue
		links.append(Vector4(lane.a.x,lane.a.z,lane.b.x,lane.b.z))
		radii.append(lane.width*.5)
	return {"buildings":buildings,"links":links,"radii":radii}

# Common exclusion geometry for the cover, grove, shrub and river systems.
# Reserve individual thresholds and roads, leaving the intervening gardens.
func gardens() -> Array:
	var out := [
		Rect2(-18.8, -.3, 9.6, 9.5), Rect2(-56, 7, 12, 14),
		Rect2(18, -3, 27, 21), Rect2(16, 22, 17, 11), Rect2(14, 34, 49, 13),
		Site.SERVICE_AREA, Rect2(-40, 53, 20, 20), Rect2(-19, 54, 17, 18)
	]
	for plot: Array in District.LOTS.values():
		out.append(plot[0])
	for id: String in Site.BUILDINGS:
		var c := Site.at(id)
		out.append(Rect2(c.x - 5.2, c.z - 5.2, 10.4, 10.4))
	for lane: Dictionary in lanes:
		var a: Vector3 = lane.a
		var b: Vector3 = lane.b
		var rect := Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z))
		out.append(rect.grow(lane.width * .5 + .21))
	return out
