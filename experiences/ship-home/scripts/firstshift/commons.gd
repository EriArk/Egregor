# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Street side of the three deliveries. The host supplies a complete set of
## Orders.offer snapshots, the same world second, and the district daylight.
## Mount at identity under FrontierDistrict. No process, clock or book here.
const Needs = preload("need.gd")
const Survey = Needs.Survey
const Baker = preload("../bakehouse/stall.gd")
const Soundings = preload("../chartroom/chart.gd")
const Vellum = preload("res://shaders/chartroom/vellum.gdshader")
const Nursery = preload("../glassgarden/stall.gd")
const LINEN := .140
const TRAY := Vector2(.204, .152)
const TUBE := "res://assets/frontier/chartroom/sounder_sealed.res"
const GOLD := Color("edb858")
const OAK := Color("8e4932")
const INK := Color("193747")
const CREAM := Color("ffe7b5")
const SIDES := [-1., 1.]
const ROLL := 2
const EMPTY := {}
const SOIL := .174
const HINGE := .631
const SHEET := Vector2(.975, .890)
var _plan: Survey
var _ink: ShaderMaterial
var _layer: int
var _cycle: float
var _keys := PackedStringArray()
var _fixtures: Array[MeshInstance3D] = [null, null, null]
var _shown := Vector3i.ZERO
var _chart: ShaderMaterial
var _leaves: ShaderMaterial
var _day := -1.
var _growth := -1.


func build(plan: Survey, ink: ShaderMaterial, draw_layer: int, cycle: float) -> void:
	drop()
	name = "StreetDeliveries"
	_plan = plan
	_ink = ink
	_layer = draw_layer
	_cycle = cycle
	for role: String in Needs.Roles:
		_keys.append(plan.key + "/first-shift/" + role)


func drop() -> void:
	for slot in _fixtures.size():
		_clear(slot)
	_plan = null
	_ink = null
	_keys.clear()


func _clear(slot: int) -> void:
	if _fixtures[slot]:
		_fixtures[slot].free()
		_fixtures[slot] = null
	_shown[slot] = 0
	if slot == Needs.CHART:
		_chart = null
	elif slot == Needs.PLANTS:
		_leaves = null
		_growth = -1.


# Count only what fits on public display. In particular, a full shelf at
# READY is not a delivery. archive_only is fixed at handoff, current isn't.
func _display(row: Dictionary, slot: int, clock: int) -> int:
	if row.get("key", "") != _keys[slot] or row.get("slot", -1) != slot:
		return 0
	var delivered: int = row.get("delivered_at", -1)
	if delivered < 0 or delivered > clock:
		return 0
	if not row.has("statement"):
		return 0
	var bill: Dictionary = row.statement
	var supplied: int = bill.get("supplied", 0)
	if supplied <= 0:
		return 0
	match slot:
		Needs.BREAD: return mini(2, supplied)
		Needs.CHART: return 1 if bill.get("current", false) else ROLL
		_: return mini(3, supplied) if _cycle > 0. else 0


func tick(clock: int, day: float, offers: Array) -> void:
	if not _plan:
		return
	day = clampf(day, 0., 1.)
	var light_changed := _day != day
	for slot in _fixtures.size():
		var row: Dictionary = offers[slot] if slot < offers.size() and offers[slot] is Dictionary else EMPTY
		var show_count := _display(row, slot, clock)
		if show_count != _shown[slot]:
			_clear(slot)
			if show_count == 0:
				continue
			match slot:
				Needs.BREAD: _basket(show_count)
				Needs.CHART: _notice(show_count == ROLL)
				Needs.PLANTS: _planter(show_count)
			_shown[slot] = show_count
			light_changed = true
		if slot == Needs.PLANTS and _leaves:
			# Grow in place over one local day. Returning, pausing and
			# skipping ahead use exactly the same rooted specimen.
			var age := (clock - int(row.delivered_at)) / _cycle
			var size := lerpf(.30, 1., smoothstep(0., 1., age))
			if size != _growth:
				_growth = size
				_leaves.set_shader_parameter(&"force", Vector4(0., 0., 0., size))
	if light_changed:
		_day = day
		if _chart:
			_chart.set_shader_parameter(&"shift", Vector4(5., day, 0., 0.))
		if _leaves:
			_leaves.set_shader_parameter(&"season", Vector4(0., day, 0., 0.))


func _fit(parent: Node3D, node: GeometryInstance3D, paint: ShaderMaterial) -> void:
	node.material_override = paint
	node.layers = _layer
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.visibility_range_end = 42.
	node.visibility_range_end_margin = 3.
	parent.add_child(node)


func _mount(slot: int, label: String, at: Transform3D, kit: Joinery) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.transform = at
	node.mesh = kit.finish()
	_fit(self, node, _ink)
	_fixtures[slot] = node
	return node


# A fitting and its contents must go out of range together, even viewed
# from above. Use the supplied poses instead of reading a GPU instance buffer.
func _pair(parent: MeshInstance3D, node: GeometryInstance3D, paint: ShaderMaterial, area: AABB) -> void:
	var bounds := parent.mesh.get_aabb().merge(node.transform * area).grow(.026)
	parent.custom_aabb = bounds
	node.custom_aabb = node.transform.affine_inverse() * bounds
	_fit(parent, node, paint)


func _batch(parent: MeshInstance3D, label: String, source: ArrayMesh, paint: ShaderMaterial,
		poses: Array[Transform3D]) -> void:
	var draw := MultiMeshInstance3D.new()
	draw.name = label
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = source
	batch.instance_count = poses.size()
	var item := batch.mesh.get_aabb()
	var area := poses[0] * item
	for i in poses.size():
		batch.set_instance_transform(i, poses[i])
		area = area.merge(poses[i] * item)
	draw.multimesh = batch
	_pair(parent, draw, paint, area)


# tools/districts/shelter.py: the right end of the slats, between the
# seated reader (-.275) and tea stand (.842, radius .271). +Z faces out.
static func basket_frame(plan: Survey) -> Transform3D:
	# The back brace passes through x=.368 and leans towards -Z.
	return plan.shelter.translated_local(Vector3(.298, .338, .102))


static func serving_poses(biome: String, count: int, item: AABB) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	if biome == "steppe":
		# Keep the scored faces towards the walkers and the heels down in the basket.
		var lean := Basis(Vector3(0., .8660254, -.5), Vector3(0., .5, .8660254), Vector3.RIGHT)
		for i in count:
			var side := 2. * i - (count - 1.)
			var axes := Basis(Vector3.BACK, -.095 * side) * lean
			poses.append(Transform3D(axes.scaled_local(Vector3(1.09, 1., .8)),
					Vector3(.097 * side, .209, -.029)))
	else:
		# Centre the actual bounds, including asymmetric leaves, with the base on the linen.
		var size := .160 / item.size.x
		var foot := item.get_center()
		foot.y = item.position.y
		for i in count:
			var x := .174 * (i - .5 * (count - 1))
			poses.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size),
					Vector3(x, LINEN, 0.) - foot * size))
	return poses


func _basket(count: int) -> void:
	var kit := Joinery.new()
	var dye: Color = Baker.COAST[_plan.biome][1]
	var straw := Color("e7a052")
	var tray := _plan.biome != "steppe"
	# Bellied bands with darker split-cane stakes. The cloth turns down
	# over the rim at the front only, leaving the foot and weave visible.
	kit.turn(Vector3.DOWN * .003, .081, Vector2(.174, .122), Vector2(.201, .145), OAK, 0)
	# For delicate dishes the solid insert and its cloth replace the hollow upper band.
	kit.turn(Vector3.UP * .072, .06, Vector2(.20, .144), Vector2(.219, .162), OAK, 0, false, 0. if tray else .007)
	if tray:
		kit.turn(Vector3.UP * .131, LINEN - .131, Vector2(.205, .153), TRAY, CREAM, 5)
	for i in 5:
		var r := Vector2(.186, .134) + Vector2(.009, .007) * i
		kit.turn(Vector3.UP * (.013 + i * .022), .020, r, r + Vector2(.006, .005),
				straw.darkened(.16 * (i % 2)), 7, false, .014)
	for i in 16:
		var a := i * TAU / 16.
		var dir := Vector3(cos(a), 0., sin(a))
		kit.rod(dir * Vector3(.181, 0., .125) + Vector3.UP * .015,
				dir * Vector3(.227, 0., .168) + Vector3.UP * .126, .008, Color("ac602f"), 0)
	kit.turn(Vector3.UP * .119, .017, Vector2(.23, .169), Vector2(.226, .165), straw, 7, false, .013)
	var edge := Vector3.ZERO
	for i in 13:
		var a := PI * i / 12.
		var point := Vector3(.218 * cos(a), .117 + .342 * sin(a), -.006 - .155 * sin(a))
		if i:
			kit.rod(edge, point, .014, OAK if i < 5 or i > 8 else dye, 0)
		edge = point
	for side: float in SIDES:
		kit.rod(Vector3(.201 * side, .114, -.006), Vector3(.24 * side, .114, -.006), .029, GOLD)
	var last := Vector3.ZERO
	for i in 11:
		var u := (i - 5.) / 5.
		var hem := Vector3(u * .125, .047 + .023 * u * u, .179 - .022 * u * u + .006 * cos(i * PI))
		if i:
			var tone := dye if i % 3 == 1 else CREAM
			var a := Vector3(last.x, .144, last.z - .001)
			var b := Vector3(hem.x, .144, hem.z - .001)
			kit.face(last, hem, b, a, tone, 5)
			var tuck := Vector3(0., -.005, -.058) if tray else Vector3(0., -.036, -.098)
			kit.face(a, b, b + tuck, a + tuck, tone, 5)
		last = hem
	var seat := _mount(Needs.BREAD, "PicnicBasket", basket_frame(_plan), kit)
	var bread := ShaderMaterial.new()
	bread.shader = preload("commons.gdshader")
	bread.set_shader_parameter(&"brush", ImageTexture.create_from_image(load(Baker.ART + "brush.res") as Image))
	var dish := load(Baker.ART + _plan.biome + ".res") as ArrayMesh
	_batch(seat, "Loaves", dish, bread, serving_poses(_plan.biome, count, dish.get_aabb()))


# Trestles._supports places the first festoon .37 m beyond the end of
# the ramp. Hang outboard, turned slightly back towards arriving pilots.
# Avoid the reading bay on a gallery and the mill on a straight street.
static func notice_side(plan: Survey) -> float:
	if plan.layout == "gallery":
		return 1.
	if plan.layout == "elbow":
		return -1.
	for lot in plan.plots:
		if lot.kind == "workshop":
			return 1. if cos(lot.yaw) > 0. else -1.
	return 1.


static func notice_frame(plan: Survey) -> Transform3D:
	var side := notice_side(plan)
	var post := plan.route[1] + Vector3(.37, 1.986, side * 1.118)
	var axes := Basis(Vector3.UP, -PI * .5 - side * .283)
	return Transform3D(axes, post + axes.x * side * HINGE)


# Both faces of the weatherproof sheet read north-up. The cloth itself
# spans the battens, so there is no coplanar backing or floating decal.
static func _sheet() -> ArrayMesh:
	var kit := Joinery.new()
	for side: float in SIDES:
		var x := Vector3.RIGHT * (.5 * SHEET.x * side)
		var y := Vector3.UP * (.5 * SHEET.y)
		var z := Vector3.BACK * (.008 * side)
		kit.face(z - x - y, z + x - y, z + x + y, z - x + y, Color.WHITE, 10, true)
	return kit.finish()


func _notice(rolled: bool) -> void:
	var kit := Joinery.new()
	var post := -notice_side(_plan) * HINGE
	var dye: Color = Baker.COAST[_plan.biome][0]
	var cap: Color = Baker.COAST[_plan.biome][1]
	kit.rod(Vector3(post, .484, 0.), Vector3(post, .842, 0.), .072, dye, 2)
	for y: float in [.511, .804]:
		kit.rod(Vector3(post, y, 0.), Vector3(post, y + .025, 0.), .079, GOLD)
	kit.rod(Vector3(post, .55, 0.), Vector3(-post, .55, 0.), .045, INK, 2)
	kit.rod(Vector3(post, .789, 0.), Vector3(-post * .49, .565, 0.), .024, GOLD)
	kit.rod(Vector3(-post * .924, .55, 0.), Vector3(-post * 1.027, .55, 0.), .063, GOLD)
	for side: float in SIDES:
		var x := .367 * side
		kit.rod(Vector3(x, .55, 0.), Vector3(x, .106 if rolled else .437, 0.), .023, OAK, 0)
		kit.rod(Vector3(x - .022, .55, 0.), Vector3(x + .022, .55, 0.), .056, GOLD)
		if rolled:
			# A lacquered case open at the middle exposes the real wax
			# seal and binding of the cartographer's stored roll.
			kit.rod(Vector3(.155 * side, .106, 0.), Vector3(.421 * side, .106, 0.), .079, dye, 2)
			for end: float in [.168, .36, .417]:
				kit.rod(Vector3((end - .012) * side, .106, 0.),
						Vector3((end + .012) * side, .106, 0.), .087, GOLD)
		else:
			var y := side * SHEET.y * .5
			kit.rod(Vector3(-.545, y, 0.), Vector3(.545, y, 0.), .031, OAK, 0)
			var binding := SHEET.x * .5 * side
			kit.rod(Vector3(binding, -.45, 0.), Vector3(binding, .45, 0.), .014, dye, 2)
			for end: float in SIDES:
				kit.rod(Vector3(end * .496, y, 0.), Vector3(end * .561, y, 0.), .042, GOLD)
	var bracket := _mount(Needs.CHART, "ChartBracket", notice_frame(_plan), kit)
	_chart = ShaderMaterial.new()
	_chart.shader = Vellum
	_chart.set_shader_parameter(&"silk", Vector3(cap.r, cap.g, cap.b))
	_chart.set_shader_parameter(&"hull", Vector3(dye.r, dye.g, dye.b))
	var piece := MeshInstance3D.new()
	if rolled:
		piece.name = "SealedRoll"
		piece.mesh = load(TUBE)
		piece.position.y = .106
	else:
		var coast := Soundings.new(_plan.land)
		var pigment: Vector3 = Nursery.TINT[_plan.biome]
		_chart.set_shader_parameter(&"soundings", coast.plate)
		_chart.set_shader_parameter(&"berth", coast.berth)
		_chart.set_shader_parameter(&"charted", not coast.edge.is_empty())
		_chart.set_shader_parameter(&"summit", pigment)
		_chart.set_shader_parameter(&"inks", Vector4(1., 1., 0., 0.))
		piece.name = "CoastalSheet"
		piece.mesh = _sheet()
	_pair(bracket, piece, _chart, piece.mesh.get_aabb())


# Village exchange(): the awning's transverse rail is y=1.966,
# z=front+.713 in the model's native span. Only the socket stretches.
# Clear the wind rose and leave the sill, ledger, hands and till untouched.
static func planter_frame(plan: Survey) -> Transform3D:
	for lot in plan.plots:
		if lot.kind != "depot":
			continue
		var house := load("res://assets/village/" + plan.style + "_depot.res") as ArrayMesh
		var span: Vector2 = house.get_meta(&"span")
		var axes := Basis(Vector3.UP, lot.yaw)
		var base := Vector3(lot.center[0], lot.center[1], lot.center[2])
		var socket := Vector3(lot.width * .319, 2.079, lot.depth * (.5 + .713 / span.y))
		return Transform3D(axes, base + axes * socket)
	return Transform3D(Basis.IDENTITY, Vector3.INF)


func _planter(count: int) -> void:
	var socket := planter_frame(_plan)
	if not socket.origin.is_finite():
		return
	var kit := Joinery.new()
	var dye: Color = Baker.COAST[_plan.biome][0]
	var style := _plan.style
	# Split staves on the marsh, a broad terracotta lip on the terraces,
	# a faceted, enamelled cistern in the basin.
	var base := Vector2(.456, .122) if style == "terrace" else Vector2(.512, .145)
	var lip := Vector2(.543, .177)
	var coat := Color("c2512b") if style == "terrace" else OAK if style == "estuary" else dye
	var trim := CREAM if style == "estuary" else GOLD
	for side: float in SIDES:
		var x := side * .337
		kit.rod(Vector3(x, -.119, 0.), Vector3(x, .015, 0.), .045, INK, 2)
		kit.rod(Vector3(x, -.026, -.133), Vector3(x, -.026, .14), .033, GOLD)
		kit.rod(Vector3(x, -.105, 0.), Vector3(x, -.022, .114), .019, GOLD)
	kit.turn(Vector3.ZERO, .161, base, lip, coat, 0 if style == "estuary" else 2, true)
	if style == "estuary":
		for i in range(-4, 5):
			var x := i * .105
			kit.rod(Vector3(x, .018, .149), Vector3(x, .154, .175), .014, Color("cc8550"), 0)
	else:
		for side: float in SIDES:
			kit.rod(Vector3(.355 * side, .014, .132), Vector3(.355 * side, .154, .185), .023, GOLD)
	kit.turn(Vector3.UP * .027, .023, base * 1.035, base * 1.052, trim, 1, true)
	kit.turn(Vector3.UP * .143, .039, lip * 1.02, lip * 1.035, dye, 2, true, .05)
	kit.turn(Vector3.UP * .17, .019, lip * 1.04, lip * 1.04, trim, 1, true, .056)
	kit.turn(Vector3.UP * .158, SOIL - .158, lip * .935, lip * .935, Color("512e2b"), 7, true)
	# Glazed watering flask, copper neck and wick returning to the soil.
	var flask := Vector3(.447, SOIL, .0)
	kit.rod(flask, flask + Vector3.UP * .115, .037, GOLD)
	kit.turn(flask + Vector3.UP * .071, .081, Vector2.ONE * .036, Vector2.ONE * .079, Color("188784"), 2)
	kit.turn(flask + Vector3.UP * .152, .111, Vector2.ONE * .079, Vector2.ONE * .066, Color("58cbc3"), 2)
	kit.turn(flask + Vector3.UP * .263, .033, Vector2.ONE * .066, Vector2.ONE * .036, GOLD, 1)
	kit.rod(flask + Vector3.UP * .117, flask + Vector3.UP * .134, .081, GOLD)
	kit.rod(flask + Vector3.UP * .051, Vector3(.339, .223, .075), .016, GOLD)
	kit.rod(Vector3(.339, .223, .075), Vector3(.321, .16, .091), .016, GOLD)
	var bed := _mount(Needs.PLANTS, "WickBox", socket, kit)
	var poses: Array[Transform3D] = []
	for i in count:
		var offset := i - .5 * (count - 1)
		var spread := .288 if count == 3 else .372
		var size := Vector3(.67, .96, .67) * (1. - .119 * absf(offset))
		var axes := Basis(Vector3.UP, .54 * offset).scaled_local(size)
		poses.append(Transform3D(axes, Vector3(-.09 + spread * offset, SOIL, .032 * offset)))
	_leaves = ShaderMaterial.new()
	_leaves.shader = Nursery.FINISH
	_leaves.set_shader_parameter(&"pigment", Nursery.TINT[_plan.biome])
	var graft := load(Nursery.PARTS + "parent_" + _plan.biome + ".res") as ArrayMesh
	_batch(bed, "Grafts", graft, _leaves, poses)


# Bake the load-bearing fittings into one opaque surface per delivery.
# UV2.x follows the district's patina selectors. Only the two printed
# faces use the chart room's alpha byte and centred paper coordinates.
class Joinery:
	var surface := SurfaceTool.new()
	var corners := 0

	func _init() -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	func _point(p: Vector3, uv: Vector2, paper: bool) -> void:
		surface.set_uv(uv if paper else Vector2(p.x + p.z, p.y - p.z))
		surface.add_vertex(p)
		corners += 1

	func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color,
			tag: int, paper := false) -> void:
		var start := corners
		if paper:
			color.a = tag / 255.
		surface.set_color(color)
		surface.set_uv2(Vector2(tag, .5))
		surface.set_normal((b - a).cross(c - a).normalized())
		_point(a, Vector2(-.5, -.5), paper)
		_point(b, Vector2(.5, -.5), paper)
		_point(c, Vector2(.5, .5), paper)
		_point(d, Vector2(-.5, .5), paper)
		for index in [0, 2, 1, 0, 3, 2]:
			surface.add_index(start + index)

	func _cap(ring: PackedVector3Array, normal: Vector3, top: bool) -> void:
		var start := corners
		surface.set_normal(normal)
		for point in ring:
			_point(point, Vector2.ZERO, false)
		for i in range(1, ring.size() - 1):
			surface.add_index(start)
			surface.add_index(start + (i if top else i + 1))
			surface.add_index(start + (i + 1 if top else i))

	func turn(at: Vector3, height: float, foot: Vector2, rim: Vector2, color: Color,
			tag: int, boxed := false, wall := 0., axes := Basis.IDENTITY, steps := 16) -> void:
		var low := PackedVector3Array()
		var high := PackedVector3Array()
		var inside := PackedVector3Array()
		var lining := PackedVector3Array()
		if boxed:
			steps = 8
		for i in steps:
			var p := Vector2.from_angle((i + .5) * TAU / steps)
			if boxed:
				p = p.sign() * .74 + p * .28
			low.append(at + axes * Vector3(p.x * foot.x, 0., p.y * foot.y))
			high.append(at + axes * Vector3(p.x * rim.x, height, p.y * rim.y))
			if wall > 0.:
				var inset := axes * Vector3(p.x * wall, 0., p.y * wall)
				inside.append(low[i] - inset)
				lining.append(high[i] - inset)
		for i in steps:
			var j := (i + 1) % steps
			face(low[i], high[i], high[j], low[j], color, tag)
			if wall > 0.:
				face(inside[i], inside[j], lining[j], lining[i], color, tag)
				face(high[i], lining[i], lining[j], high[j], color, tag)
				face(low[i], low[j], inside[j], inside[i], color, tag)
		if wall == 0.:
			_cap(low, -axes.y, false)
			_cap(high, axes.y, true)

	func rod(a: Vector3, b: Vector3, radius: float, color: Color, tag := 1) -> void:
		# Always start at the lower end. A vertical strap must never
		# need a shortest arc between exactly opposite vectors.
		var foot := a if a.y <= b.y else b
		var top := b if a.y <= b.y else a
		var axes := Basis(Quaternion(Vector3.UP, foot.direction_to(top)))
		var section := Vector2.ONE * radius
		turn(foot, foot.distance_to(top), section, section, color, tag, false, 0., axes, 8)

	func finish() -> ArrayMesh:
		return surface.commit()
