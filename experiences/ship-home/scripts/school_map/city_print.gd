# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A plan view in the book's own oblique projection. Only the surveyed floors
## and static addresses are needed. Never mount an island to open the map.
const Plan = preload("../nearshore/plan.gd")
const Site = Plan.Site
const District = Site.District
const Houses = preload("../nearshore_arch/atelier.gd")
const North = preload("../city_north/residence.gd")
const College = preload("../campus_arch/campus.gd")
const Park = preload("../city_gardens/green.gd")
const Power = preload("../city_power/park.gd")
const Stores = preload("../city_freight/lane.gd")
const Hall = preload("../city_works/hall.gd")
const Sport = preload("../practice_art/layout.gd")
const CLAY := Color("bb6952")
const OCHRE := Color("ce8e49")
const BRASS := Color("e5ae56")
const LINEN := Color("fff3d4")
const BLUE := Color("477789")
const JADE := Color("33847e")
const LEAF := Color("73ab6d")
const LAWN := Color("a2c884")
const WATER := Color("76c8c0")
const STONE := Color("c9b895")
const WOOD := Color("ac754c")
const ROAD := Color("fff2ce")
var sheet: ArrayMesh
var streets := PackedVector2Array()
var stairs := PackedVector2Array()
var _plan: Plan
var _floor := 0.0
var _vertices := PackedVector2Array()
var _dyes := PackedColorArray()
var _index := PackedInt32Array()


func prepare(plan: Plan) -> void:
	if sheet:
		return
	_plan = plan
	_north()
	_college()
	_power()
	_works()
	_depot()
	_park()
	_pitches()
	_public_roads()
	_houses()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _vertices
	data[Mesh.ARRAY_COLOR] = _dyes
	data[Mesh.ARRAY_INDEX] = _index
	sheet = ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	_vertices = PackedVector2Array()
	_dyes = PackedColorArray()
	_index = PackedInt32Array()
	_plan = null


static func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _point(p: Vector2) -> Vector2:
	return _plan.project(Vector3(p.x, _floor, p.y))


# All shapes below are convex or a strip of quads. Heights are the walking
# datum, never the height of a tower's crown above an occupied street.
func _fill(points: PackedVector2Array, dye: Color) -> void:
	var first := _vertices.size()
	_vertices.append_array(points)
	for i: int in points.size():
		_dyes.append(dye)
		if i >= 2:
			_index.append(first)
			_index.append(first + i - 1)
			_index.append(first + i)


func _box(p: Vector2, extent: Vector2, dye: Color, yaw := 0., cut := 0.) -> void:
	var x := Vector2.RIGHT.rotated(-yaw)
	var z := Vector2.DOWN.rotated(-yaw)
	var a := x * extent.x * .5
	var b := z * extent.y * .5
	if cut <= 0.:
		_fill(PackedVector2Array([_point(p-a-b), _point(p+a-b), _point(p+a+b), _point(p-a+b)]), dye)
		return
	var u := x * cut
	var v := z * cut
	_fill(PackedVector2Array([_point(p-a-b+u), _point(p+a-b-u), _point(p+a-b+v),
		_point(p+a+b-v), _point(p+a+b-u), _point(p-a+b+u), _point(p-a+b-v), _point(p-a-b+v)]), dye)


func _bar(a: Vector2, b: Vector2, width: float, dye: Color) -> void:
	var n := a.direction_to(b).orthogonal() * width * .5
	_fill(PackedVector2Array([_point(a+n),_point(b+n),_point(b-n),_point(a-n)]), dye)


func _oval(p: Vector2, radii: Vector2, dye: Color, steps := 16) -> void:
	var shape := PackedVector2Array()
	for i: int in steps:
		shape.append(_point(p + radii * Vector2.from_angle(TAU * i / steps)))
	_fill(shape, dye)


func _roof(p: Vector2, size: Vector2, dye: Color, yaw := 0.) -> void:
	var cut := minf(2.4, minf(size.x, size.y) * .19)
	_box(p + Vector2(.54, .79), size, Color("928a70"), yaw, cut)
	_box(p, size, dye.darkened(.16), yaw, cut)
	_box(p, size - Vector2.ONE * 1.18, dye.lerp(LINEN, .43), yaw, cut * .8)
	var ridge := Vector2.RIGHT * (size.x - 3.) if size.x > size.y else Vector2.DOWN * (size.y - 3.)
	ridge = ridge.rotated(-yaw) * .5
	_bar(p - ridge, p + ridge, .77, LINEN)


func _lot(key: String, tone: Color) -> void:
	var plot: Rect2 = District.LOTS[key][0]
	_floor = District.LOTS[key][1]
	_box(plot.get_center(), plot.size, tone.darkened(.15), 0., 3.)
	_box(plot.get_center(), plot.size - Vector2.ONE * 1.55, tone, 0., 2.45)


func _grove(p: Vector2, r: float) -> void:
	_oval(p + Vector2(.24,.34)*r, Vector2.ONE*r, Color("548665"), 9)
	_oval(p, Vector2.ONE*.94*r, LEAF, 9)
	_oval(p - Vector2(.18,.22)*r, Vector2.ONE*.66*r, Color("abcd6c"), 8)


func _north() -> void:
	_lot("residence", Color("d9deb2"))
	for row: Array in North.GLADES.values():
		var size := Vector2(row[2],row[3])*2.
		_box(row[0], size, LEAF, row[1], 2.)
		_box(row[0], size - Vector2.ONE*1.2, LAWN, row[1], 1.6)
	for row: Array in North.HOMES.values():
		_roof(row[0], Vector2(row[2],row[3])*2., Color(row[5][0]), row[1])
	# The three resident walks pass through the open foyers. Include
	# the rise of the belvedere, without inventing new Atlas stops.
	for way: PackedVector3Array in North.routes().values():
		for j: int in range(1,way.size()):
			var a := _plan.project(way[j-1])
			var b := _plan.project(way[j])
			var n := a.direction_to(b).orthogonal() * 1.14
			_fill(PackedVector2Array([a+n,b+n,b-n,a-n]), LINEN)
	_floor = North.ENTRY.y + North.Belvedere.HEIGHT
	_roof(Vector2(North.Belvedere.CENTRE, North.Belvedere.AXIS), Vector2(16.,6.), JADE)


func _college() -> void:
	# The deed begins at X 32. The actual paved plaza starts at X 40,
	# leaving a notch for the arrival street between the two wings.
	var site: Rect2 = District.LOTS.college[0]
	var colonnade := _xz(Site.at("colonnade"))
	_floor = District.ENTRIES.college.y
	var edge := colonnade.x
	for slab: Rect2 in [Rect2(edge,site.position.y,site.end.x-edge,site.size.y),
			Rect2(site.position.x,site.position.y,edge-site.position.x,-46.-site.position.y),
			Rect2(site.position.x,-14.,edge-site.position.x,site.end.y+14.)]:
		_box(slab.get_center(),slab.size,Color("ebdbb8"))
	_lot("campus", Color("ebdbb8"))
	# Faculty gate, studios, reading balcony, and the two bearings of
	# Meridian. The gap on the west belongs to the colonnade at X 40.
	_roof(Vector2(47.432,-40.62), Vector2(12.7,31.5), JADE)
	_roof(Vector2(46.198,-72.427), Vector2(10.7,4.2), BLUE)
	for side: float in [-1.,1.]:
		_box(Vector2(46.09,-18.+6.146*side),Vector2(9.60,1.39),JADE,0.,.44)
		_box(Vector2(40.99,-18.+6.18*side),Vector2(.62,1.31),BRASS)
		var pier: Vector2 = _xz(College.Meridian.BASE) + Vector2(side*11.514,0).rotated(-College.Meridian.AZIMUTH)
		_roof(pier, Vector2(11.67,17.84), BLUE, College.Meridian.AZIMUTH)
	# The library is a crescent, not a rectangle over the facing gardens.
	var hub := Vector2(74.5,-45.25)
	var last := Vector2.UP.rotated(College.Theatre.START)
	for i: int in range(1, College.Theatre.BAYS+1):
		var v := Vector2.UP.rotated(College.Theatre.START + College.Theatre.SWEEP*i/College.Theatre.BAYS)
		for band: Array in [[17.,26.4,JADE],[18.,25.3,Color("8fbfba")],[21.,22.,LINEN],[12.,14.,STONE]]:
			_fill(PackedVector2Array([_point(hub+last*band[0]),_point(hub+v*band[0]),
				_point(hub+v*band[1]),_point(hub+last*band[1])]),band[2])
		last = v
	for bed: Rect2 in College.GARDENS:
		_box(bed.get_center(),bed.size,LEAF,0.,1.)
		_grove(bed.get_center(),minf(bed.size.x,bed.size.y)*.36)
	for p: Vector2 in [Vector2(97.74,-16.9),Vector2(43.1,-65.6)]:
		_oval(p,Vector2.ONE*4.8,JADE)
		_oval(p,Vector2.ONE*4.1,WATER)
	_roof(Vector2(49.6,3.3),Vector2(7.1,18.4),BLUE)
	_roof(Vector2(85.371,4.873),Vector2(9.4,21.5),JADE)
	_bar(colonnade,Vector2(92,-18),8.38,LINEN)
	_bar(_xz(District.ENTRIES.campus),Vector2(59,-52.6),5.82,LINEN)
	_bar(Vector2(54,-35.5),Vector2(94,-35.5),4.84,LINEN)
	_bar(Vector2(74.5,-21.9),Vector2(74.5,-47.9),4.72,LINEN)
	_bar(Vector2(89.7,-21.9),Vector2(89.7,-50.8),4.29,LINEN)
	_oval(Vector2(59,-18),Vector2.ONE*4.1,JADE)
	_oval(Vector2(59,-18),Vector2.ONE*2.9,LINEN)


func _power() -> void:
	_lot("utility",Color("d4dcb0"))
	var door := _xz(Power.ENTRY)
	_bar(door,Vector2(-124.16,door.y),5.8,LINEN)
	_bar(Vector2(-124.16,-33.07),Vector2(-72.07,-33.07),3.44,LINEN)
	for x: float in [-124.16,-101.74,-72.07]:
		_bar(Vector2(x,-34.67),Vector2(x,-3.13 if x < -80. else door.y),3.2,LINEN)
	for z: float in [-12.236,-3.414]:
		_bar(Vector2(-123.8,z),Vector2(-67.8,z),2.,LINEN)
	for bed: Array in Power.Terrace.ISLANDS:
		_box(_xz(bed[0]),bed[1],LEAF,0.,.85)
	_roof(_xz(Power.Waterworks.RACK),Vector2(15.25,7.72),JADE)
	_oval(_xz(Power.Waterworks.STILL),Vector2.ONE*3.86,BLUE)
	_box(_xz(Power.Waterworks.RACE),Vector2(10.74,6.48),WATER,0.,1.)
	for bank: Vector3 in Power.Reserve.BANKS:
		_roof(_xz(bank),Vector2(7.2,5.6),OCHRE)
	_box(_xz(Power.PANEL_FACE),Vector2(4.8,1.4),BLUE)
	for mirror: Vector3 in Power.Renewables.MIRRORS:
		_box(_xz(mirror),Vector2(6.5,4.2),BLUE,.16,.55)
		_box(_xz(mirror),Vector2(5.6,.72),WATER,.16)
	_oval(_xz(Power.Renewables.COLLECTOR),Vector2.ONE*2.,BRASS)
	for mast: Array in Power.Renewables.MASTS:
		var p := _xz(mast[0])
		_oval(p,Vector2.ONE*4.3,JADE)
		for j in 3:
			var blade := Vector2.from_angle(mast[3]+j*TAU/3.)
			_bar(p,p+blade*6.5,1.38,LINEN)
		_oval(p,Vector2.ONE*1.19,BRASS,8)


func _works() -> void:
	_lot("forge",Color("dfc7ab"))
	var mouth := _xz(Hall.MOUTH)
	_roof(mouth-Vector2(26.7,0.),Vector2(53.5,Hall.WIDTH*2.),JADE)
	for i in 5:
		for side: float in [-1.,1.]:
			var p := mouth + Vector2(-6.27-i*10.23,6.97*side)
			_box(p,Vector2(7.66,4.75),BLUE,0.,.75)
			_box(p,Vector2(7.03,1.13),WATER)
	# Forming bay and rail dock, both long axes point into the west.
	_roof(Vector2(-119.34,16.55),Vector2(61.28,14.17),CLAY)
	_roof(Vector2(-119.76,66.05),Vector2(57.55,13.94),WOOD)
	for z: float in [62.,70.]:
		_bar(Vector2(-145,z),Vector2(-93,z),.97,LINEN)
	_bar(_xz(District.ENTRIES.forge),Vector2(-81.8,40),4.4,LINEN)
	_bar(Vector2(-72.42,15.84),Vector2(-72.42,54.58),4.26,LINEN)
	_bar(Vector2(-77.28,22.45),Vector2(-77.28,62.7),3.34,LINEN)
	_box(Vector2(-79.4,39.84),Vector2(2.,4.),BLUE)
	_box(_xz(Stores.PRESS),Vector2.ONE*9.,Stores.ENAMEL[3],0.,1.)
	_oval(_xz(Stores.PRESS),Vector2.ONE*3.,BRASS)


func _depot() -> void:
	_lot("depot",Color("e8d4ae"))
	for i in Stores.GATES.size():
		var x: float = Stores.GATES[i]
		var dye: Color = Stores.ENAMEL[i]
		var gate := Vector2(x,Stores.DOOR)
		# Two galleries and the continuous rear store frame an open aisle.
		_roof(gate+Vector2(0,15.74),Vector2(20.94,10.64),dye)
		for s: float in [-1.,1.]:
			_roof(gate+Vector2(s*7.02,4.98),Vector2(7.08,11.74),dye)
		_bar(Vector2(x+2.5,80),Vector2(x+2.5,103.5),1.58,LINEN)
		_oval(_xz(Stores.pad(i)),Vector2.ONE*2.57,dye)
		_oval(_xz(Stores.pad(i)),Vector2.ONE*1.62,LINEN)


func _park() -> void:
	_lot("green",LAWN)
	var avenue := Park.avenue()
	for strip: Rect2 in [Park.ENTRY,Park.RETURN,avenue]:
		_box(strip.get_center(),strip.size,LINEN)
	for delta: float in [Park.HALF_TRACK,-Park.HALF_TRACK]:
		_oval(Park.HUB,Park.AXES + Vector2.ONE*delta,LINEN if delta > 0. else LEAF,32)
	_oval(Park.HUB,Vector2.ONE*Park.RIM,Color("dbcc90"),24)
	_oval(Park.HUB,Vector2.ONE*4.1,LINEN)
	for tree: Array in Park.SPECIMENS:
		_grove(tree[0],clampf(tree[1]*.3,1.28,3.65))


func _pitches() -> void:
	for key: String in Sport.BOUNDS:
		var block: AABB = Sport.BOUNDS[key]
		_floor = block.position.y
		var p := _xz(block.get_center())
		var span := _xz(block.size)
		_box(p,span,Color("ccac7a"),0.,1.)
		_box(p,span-Vector2.ONE,Color("f3ddad"),0.,.74)
		if key == "ring":
			_oval(p,Vector2.ONE*3.77,CLAY)
			_oval(p,Vector2.ONE*3.12,LINEN)
		elif key == "range":
			for id: String in Sport.LANES:
				var rest := _xz(Sport.POINTS["line_"+id])
				var plate := _xz(Sport.POINTS["plate_"+id])
				_bar(rest,plate,.59,LINEN)
				_box(plate,Vector2(.9,2.25),WOOD)
		else:
			_box(_xz(Sport.CENTER),Vector2(9.,3.6),BLUE,0.,1.)
			_box(_xz(Sport.POINTS.landing),Vector2.ONE*3.6,JADE,0.,.6)
	_floor = Site.LAST_FLOOR.y
	_oval(_xz(Site.LAST_FLOOR),Vector2.ONE*9.,Color("93b2a6"),32)
	_oval(_xz(Site.LAST_FLOOR),Vector2.ONE*8.15,LINEN,32)
	_oval(_xz(Site.LAST_FLOOR),Vector2.ONE*7.58,Color("a8c4b5"),32)


func _public_roads() -> void:
	# Print the same widths, shoulders and mitres as Paving. Slopes use
	# both flat landings so no ruled line cuts through a stair bend.
	for lane: Dictionary in _plan.lanes:
		var way := Plan.ramp(lane.a,lane.b)
		var r: float = lane.width * .5
		for i in range(1,way.size()):
			var a := _plan.project(way[i-1])
			var b := _plan.project(way[i])
			if a.is_equal_approx(b):
				continue
			var n := a.direction_to(b).orthogonal()
			_fill(PackedVector2Array([a-n*r,b-n*r,b+n*r,a+n*r]),ROAD)
			streets.append(a)
			streets.append(b)
			if not is_equal_approx(way[i].y,way[i-1].y):
				var count := maxi(1,floori(a.distance_to(b)/2.35))
				for j in count:
					var p := a.lerp(b,(j+.5)/count)
					stairs.append(p-n*r)
					stairs.append(p+n*r)
		for end: Vector3 in [lane.a,lane.b]:
			_floor = end.y
			_oval(_xz(end),Vector2.ONE*r,ROAD,8)


func _houses() -> void:
	for key: String in Site.BUILDINGS:
		var house := Site.frame(key)
		_floor = house.origin.y
		var dye := Color(Houses.TRADES[key][0])
		_roof(_xz(house.origin),Vector2.ONE*8.5,dye,house.basis.get_euler().y)
		for door: Vector3 in [Vector3.BACK, Vector3.RIGHT]:
			var p := house * (door*4.25)
			var n := house.basis * door.cross(Vector3.UP) * 1.33
			_bar(_xz(p-n),_xz(p+n),.97,LINEN)
