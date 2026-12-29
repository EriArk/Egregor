# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Manufacture the walking surface using the same stops as the Atlas. The
## traveller walks on continuous colliders. Mitres, tiles, brass strips and
## ventilation cuts are rendered together without adding collision edges.
const K = preload("../nearshore_arch/joinery.gd")
const Atelier = preload("../nearshore_arch/atelier.gd")
const Site = preload("site.gd")
const Slip = preload("../slipway_art/works.gd")
const DIAL := preload("../atlas_coast.gd").DIAL
const Plan = preload("plan.gd")
const GRANITE := Color("776862")
const LIMESTONE := Color("cda879")
const PIER := Color("a96844")
const EDGE := Color("e3b067")
const TAR := Color("443b3d")
const PINE := Color("c98754")
const LOW := Color("307477")
const SEA := Color("54aaa0")
const Coast = preload("../island_coast.gd")
var survey := Coast.new(true)
var layer: int
var k: K
var grid := preload("shore_power.gd").new()

var walk := preload("concourse.gd").new()
var _patches: Dictionary[Vector2i,K] = {}

func _sector(p: Vector3) -> void:
	# Culling and the carving cut-off work on a mesh's bounds. Keep
	# distant street markings out of the cache of a pedestrian downtown.
	var cell := Vector2i(floori((p.x+25.)/51.),floori((p.z+17.)/43.))
	if not _patches.has(cell):
		var name := "lane_%d_%d" % [cell.x+5,cell.y+5]
		_patches[cell] = K.new(name, Transform3D.IDENTITY, layer,
			["166d72", "eea947", "ecd39d", "ffdc88", .44])
	k = _patches[cell]
	k.use(K.FRAME)
	k.place()
	grid.k = k
	walk.k = k

func mount(parent: Node3D, plan: Plan, ground_layer: int) -> Node3D:
	layer = ground_layer
	var node := Node3D.new()
	node.name = "NearshoreStairsAndPaving"
	parent.add_child(node)
	preload("../city_verge/footing.gd").new().mount(node, survey)
	for room: String in Site.BUILDINGS:
		_sector(Site.at(room))
		_floor(room)
	for terrace: Array in [
			[Vector3(-14,6,4.8), Vector2(9.2,9.7), "gate"],
			[Vector3(-50,.4,14), Vector2(10.8,10.5), "capsules"],
			Site.SHIPYARD, Site.FERRY,
			[Site.Channel.PIER, Vector2(3.74,2.86), "alder"],
			[Vector3(31.25,6,7.75), Vector2(26.1,20.), "court"],
			[Vector3(24.5,3,27.75), Vector2(15.4,10.), "ring"],
			[Vector3(38.5,3,40.5), Vector2(47.4,11.4), "range"]]:
		_sector(terrace[0])
		_platform(terrace[0], terrace[1], terrace[2])
	_gangway()
	k.place()
	var joints: Dictionary[Vector3,float] = {}
	for lane: Dictionary in plan.lanes:
		if lane.paved:
			continue
		_sector((lane.a+lane.b)*.5)
		_span(lane.a, lane.b, lane.width, lane.room_a, lane.room_b)
		for p: Vector3 in [lane.a, lane.b]:
			if _open(p):
				joints[p] = maxf(joints.get(p,0.),lane.width)
	k.place()
	for p: Vector3 in joints:
		_sector(p)
		_joint(p, joints[p])
	for zone: K in _patches.values():
		zone.install(node)
	_patches.clear()
	walk.k = null
	grid.k = null
	k = null
	return node

static func _open(p: Vector3) -> bool:
	for kind: String in Site.BUILDINGS:
		if Site.at(kind).distance_squared_to(p) < 1.:
			return false
	return not (p in Site.OUTDOORS.values())

func _floor(room: String) -> void:
	k.frame = Site.frame(room)
	k.use(K.FRAME)
	var deep := _foundation(Vector2(8.94,8.94),.52)
	k.box(Vector3(0,-deep*.5-.027,0), Vector3(8.94,deep,8.94),GRANITE,K.STONE)
	k.solid(Vector3(0,-deep*.5,0), Vector3(8.94,deep,8.94))
	k.box(Vector3(0,-.096,0),Vector3(9.03,.115,9.03),grid.TEAL,K.ENAMEL)
	grid.branch(Atelier.STREET_SOCKET, Color(Atelier.TRADES[room][0]))
	var tile := room in ["clinic","magic","lab","reception"]
	var boards := 8 if tile else 13
	var tone := Color(Atelier.TRADES[room][0])
	var face := Color("ded3b8").lerp(tone,.12) if tile else PINE.lerp(K.HONEY,.28)
	var span := 8.94/boards
	for i in boards:
		var tint := face.darkened(.043*(i*7%5))
		var x := span*(i+.5)-4.47
		if tile:
			for j in 8:
				var c := face.lerp(tint,.4) if (i+j)%2 else face
				k.box(Vector3(x,-.017,span*(j+.5)-4.47),Vector3(span-.013,.034,span-.013),c,K.TILE)
		else:
			var join := (-1.6 + .71*float(i*3%5))
			for side: float in K.SIDES:
				k.box(Vector3(x,-.017,(join+side*4.47)*.5),
					Vector3(span-.009,.034,4.46-side*join),tint if side>0 else tint.darkened(.07))
	k.use(K.CARVING)
	# Different trade dyes return at the threshold and on the woven mat.
	for i in 2:
		var bearing := Basis(Vector3.UP,i*PI/2.)
		k.box(bearing*Vector3(0,.003,4.16),Vector3(2.58,.013,.14),tone,K.ENAMEL,bearing)
		k.box(bearing*Vector3(0,.005,4.25),Vector3(2.71,.012,.025),EDGE,K.METAL,bearing)
	if room in ["cafe","archive","dorm","council","reception"]:
		k.pad(Vector3(-.32,.009,.42),Vector3(2.38,.017,3.56),.21,tone.darkened(.22),K.CLOTH)
		for side: float in K.SIDES:
			for z: float in [1.45,1.53]:
				k.box(Vector3(-.32,.019,.42+side*z),Vector3(2.26,.006,.035),K.BONE,K.CLOTH)
		k.hoop(Vector3(-.32,.017,.42),Vector3.UP,.76,.052,.007,EDGE,K.CLOTH,8)
		k.hoop(Vector3(-.32,.017,.42),Vector3.UP,.51,.02,.007,EDGE,K.CLOTH,8)
	k.use(K.FRAME)

func _ground(p: Vector3) -> float:
	# Use the same triangles as the live walk surface, not an analytic
	# estimate. Measure in each structure's own horizontal frame.
	var here := k.frame*p
	return survey.shore_height(Vector2(here.x,here.z),Site.RADIUS,Site.ANGLE,"ridge")

func _foundation(size: Vector2, nominal: float) -> float:
	var depth := nominal
	var perimeter := PackedVector3Array()
	var rise := PackedFloat32Array()
	for axis in 4:
		var side := float(1 if axis < 2 else -1)
		var crosswise := axis%2 == 1
		var span := size.x if crosswise else size.y
		var panels := ceili(span/2.35)
		for j in panels:
			var f := (float(j)/panels-.5)*side
			var p := Vector3(-side*size.x*.5,0.,f*size.y)
			if crosswise: p = Vector3(f*size.x,0.,side*size.y*.5)
			var h := k.frame.origin.y-_ground(p)+.23
			depth = maxf(depth,h)
			perimeter.append(p)
			rise.append(h)
	grid.footing(size,depth,rise,perimeter,k.frame.origin.y-Coast.SEA_Y)
	return depth

# The edge of the landing disc is a chord, not a straight front. Extend
# both pedestrian shoulders underneath it as well as the end of the ramp.
# Recess all fittings below the disc and street skins to keep both legible.
func _gangway() -> void:
	var half_width := absf(Slip.WALK_IN.x - Site.LAST_FLOOR.x) + 1.6
	var chord := sqrt(DIAL*DIAL - half_width*half_width)
	var inner := Site.LAST_FLOOR.z + chord - .72
	var outer := Site.WALK_IN.z - .54
	var middle := Vector3(Site.LAST_FLOOR.x,-.036,(inner+outer)*.5)
	_sector(middle)
	_platform(middle,Vector2(half_width*2.,outer-inner),"gangway")

func _platform(p: Vector3, size: Vector2, trade: String) -> void:
	k.place(p)
	var beam := trade in ["wharf","alder"]
	var apron := beam or trade in ["yard","gate","capsules","gangway"]
	var cold := trade in ["range","court","ring"]
	var deep := _foundation(size,.52)
	var bulk := Vector3(size.x,deep,size.y)
	k.solid(Vector3.DOWN*deep*.5,bulk)
	k.box(Vector3.DOWN*(deep*.5+.048),bulk,GRANITE,K.STONE)
	k.box(Vector3.DOWN*.09,Vector3(size.x+.05,.093,size.y+.05),TAR,K.METAL)
	var seams := ceili(size.y/(.88 if beam else 2.15))
	var stride := size.y/seams
	var wide := ceili(size.x/(4.9 if beam else 3.4))
	var w := size.x/wide
	var base := PIER if beam else (Color("bca993") if cold else Color("9ea9a6"))
	for j in seams:
		for i in wide:
			var center := Vector3((i+.5)*w-size.x*.5,-.023,(j+.5)*stride-size.y*.5)
			var tone := base.darkened(float((i*7+j*11)%5)*.025)
			k.box(center,Vector3(w-.015,.046,stride-.015),tone,K.WOOD if beam else (K.ENAMEL if apron else K.STONE))
	if apron:
		grid.apron(size,trade)
		k.place()
		return
	for side: float in K.SIDES:
		k.box(Vector3(0,.003,side*(size.y*.5-.14)),Vector3(size.x-.28,.009,.09),LOW if cold else EDGE,K.TILE)
		k.box(Vector3(side*(size.x*.5-.14),.003,0),Vector3(.09,.009,size.y-.28),LOW if cold else EDGE,K.TILE)
	k.place()

func _joint(p: Vector3, width: float) -> void:
	# A continuous circular landing closes the mitres, including three-way forks.
	var radius := Plan.curb(width)
	k.use(K.FRAME)
	k.drum(p - Vector3.UP*.306,radius,.586,GRANITE,K.STONE,-1.,12)
	grid.crossing(p,radius,p.y < 1.)
	var shape := CylinderShape3D.new()
	shape.radius = minf(radius, Plan.sill(p))
	shape.height = .34
	var bed := CollisionShape3D.new()
	bed.position = p - Vector3.UP*.17
	bed.shape = shape
	k.body.add_child(bed)

func _end(id: String, p: Vector3, width: float, slanted: bool) -> float:
	if slanted:
		return Plan.sill(p)
	if id in Site.BUILDINGS:
		return 4.45
	if id == "deck":
		return .67
	if _open(p):
		# The plate is wider than its bearing at boulevard junctions. Seal
		# against the actual sill, including closely spaced crossings.
		return minf(Plan.sill(p)-.14,width*.36)
	if id == "portal":
		return 2.35
	return 0.

func _span(a: Vector3, b: Vector3, width: float, u: String, v: String) -> void:
	var across := b-a
	across.y = 0.
	var length := across.length()
	if length < .001:
		return
	var dir := across/length
	var slanted := not is_equal_approx(a.y,b.y)
	var left := _end(u,a,width,slanted)
	var right := _end(v,b,width,slanted)
	if length < left+right+.06:
		# Very short, flat links are filled by their apron landings.
		if absf(a.y-b.y) < .02:
			return
		left = 0.
		right = 0.
	var start := a+dir*left
	var end := b-dir*right
	if slanted:
		# Squared tongue below each ramp seals the two outside corners of
		# the circular landing without leaving a raised lip on the incline.
		var angle := Basis.looking_at(dir)
		for cut: Vector3 in [start,end]:
			var foot := cut + dir*(.33 if cut == end else -.33)
			k.place(foot)
			k.solid(Vector3.DOWN*.13,Vector3(width,.26,.662),angle)
			k.box(Vector3.DOWN*.144,Vector3(width,.286,.66),grid.JADE,K.ENAMEL,angle)
	var z := (end-start).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	var distance := start.distance_to(end)
	var midpoint := (start+end)*.5
	k.frame = Transform3D(Basis(x,y,z),midpoint)
	var urban := width >= 3.3 and not slanted
	var timber := not urban and midpoint.z >= 42. and midpoint.x < -6. and midpoint.y < 1.
	var thickness := .39 if timber or slanted else .48
	# The visible stone runs under the medallion. Carry the bearing out
	# to the full width of each flat entrance, including its outside corners.
	var toe_a := left if not slanted and _open(a) else 0.
	var toe_b := right if not slanted and _open(b) else 0.
	k.solid(Vector3(0,-thickness*.5,(toe_b-toe_a)*.5),
		Vector3(width,thickness,distance+toe_a+toe_b+.032))
	k.box(Vector3.DOWN*(thickness*.5+.022),Vector3(width,thickness,distance),TAR,K.STONE)
	if urban:
		walk.walk(width,distance,midpoint.y < 1.)
	else:
		var n := maxi(1,ceili(distance/(.76 if timber else 1.24)))
		var step := distance/n
		var base := PINE if timber else (grid.FOG if slanted else Color("cdb691"))
		var join := .017 if timber else .012
		for i in n:
			var c := base.lerp(K.BONE,.041*float(i*3%4)).darkened(.023*float(i*7%5))
			var center := Vector3(0,-.011,(i-n*.5+.5)*step)
			k.box(center, Vector3(width-.14,.038,step-join),c,K.WOOD if timber else (K.ENAMEL if slanted else K.TILE))
	for sign_x: float in K.SIDES:
		var edge := sign_x*(width*.5-.06)
		grid.trunk(edge,distance,slanted,timber)
		k.use(K.CARVING)
		k.box(Vector3(edge-sign_x*.092,.008,0),Vector3(.033,.008,distance),EDGE,K.METAL)
		# A lamp illuminates the approach to a ramp. The long runs have
		# their own support bents, with a clear usable width between them.
		if slanted and distance>5.:
			_parapet(sign_x,width,distance)
		k.use(K.FRAME)
	if distance > 3.:
		var piles := ceili(distance/3.8)
		for i in piles:
			var s := (i+.5)*distance/piles-distance*.5
			k.box(Vector3(0,-.277,s),Vector3(width+.19,.212,.206),grid.JADE,K.ENAMEL)
			for sign_x: float in K.SIDES:
				var p := Vector3(sign_x*(width*.5-.118),-.75,s)
				var top := k.frame * (p + Vector3.UP*.48)
				var down := maxf(.45,top.y-_ground(p+Vector3.UP*.48)+.22)
				grid.support(p.x,s,down,slanted)
	k.place()

func _parapet(sign_x: float, width: float, length: float) -> void:
	var x := sign_x*(width*.5-.05)
	walk.rail(Vector3(x,0,0),length-1.54,sign_x)
