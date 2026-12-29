# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Sleeper and mess parts, metres above the tread. Each unit looks along
## local +Z into the aisle. The hull, station lookup and player live elsewhere.
const Chair := preload("command_chair.gd")
const F := preload("frames.gd")
const Finish := ShipInterior.Finish
const Counter := preload("../galley_counter.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const SHELL := Chair.SHELL
const INK := Chair.INK
const STEEL := Chair.STEEL
const BRASS := Color("d69855")
const CANVAS := Color("eaddbc")
const LAGOON := Color("36787c")
const RUST := Color("c05533")
const SOLE := Vector3(-.63, .633, .012)
const HEM := Vector3(-.39, .392, .311)
const SCONCE := Vector3(.735, .856, -.055)
const SWITCH := Vector3(.394, .725, .239)
const HINGE := Vector3(0., .708, 0.)
const LEAF := Vector3(.416, .030, .222)
const LEAF_CENTRE := Vector3(.018, -.015, .118)
const SCALE := .68
var p: Chair.Press


func _init(art: ShipInterior) -> void:
	p = Chair.Press.new(art)


func finish() -> void:
	p.free()


# A folded board covers the hotplate. In service the two surfaces straddle
# the same hinge. Retain Mise's millimetre scale, projection and tool offsets.
static func counter_frame() -> Transform3D:
	var at := HINGE - Counter.BOARD * SCALE
	at.z = -(Counter.BOARD.z + Counter.RING.z) * SCALE * .5
	return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * SCALE), at)


# Reserve rounded stock for palm edges. Flat ribs, latches and colour
# inlays go into the same indexed finish batches as the helm stampings.
func _part(mesh: Mesh, at: Vector3, colour: Color, kind: int, cut: int,
		tilt := Basis.IDENTITY, axes := Vector2i(0, 1)) -> void:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = p.art.material(colour)
	item.transform = Transform3D(tilt, at)
	p._add(item, kind, cut, axes)


func _bar(at: Vector3, size: Vector3, colour: Color, tilt := Basis.IDENTITY) -> void:
	var bar := BoxMesh.new()
	bar.size = size
	_part(bar, at, colour, Finish.Surface.ALLOY, Finish.Cut.PLAIN, tilt)


func _cloth(at: Vector3, size: Vector3, colour: Color, cut := Finish.Cut.LINEN,
		tilt := Basis.IDENTITY) -> void:
	_part(p.art.rounded_box(size), at, colour, Finish.Surface.FABRIC, cut, tilt, Vector2i(0, 2))


func _bolt(at: Vector3) -> void:
	p.pin(at, Z * .008, .012, STEEL, 6)
	_bar(at + Z * .004, Vector3(.014, .003, .002), INK, Basis(Z, -.54))


func _stripe(at: Vector3, width: float) -> void:
	_bar(at, Vector3(width, .048, .003), F.OXIDE)
	for i in 3:
		_bar(at + Vector3(-width * .5 + .037 + .032 * i, 0., .002),
			Vector3(.014, .048, .002), F.MILK, Basis(Z, -.32))


# A continuous profiled surface, including the turned-down edge. Divisions
# share vertices so each flute rolls through the hem without a hard crease.
func _quilt() -> void:
	var section := [
		Vector2(-.269, .392), Vector2(-.256, .409), Vector2(-.152, .422),
		Vector2(.034, .426), Vector2(.224, .419), Vector2(.282, .409),
		Vector2(.309, .39), Vector2(.318, .354), Vector2(.315, .293),
		Vector2(.302, .285), Vector2(.292, .299),
	]
	var quilt := SurfaceTool.new()
	quilt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride := section.size()
	for col in range(-1, 44):
		var u := clampf(col / 42., 0., 1.)
		var rise := .017 * pow(sin(PI * 7. * u), 2.)
		for j in stride:
			var pt: Vector2 = section[j]
			var x := lerpf(-.814, .379, u) + .024 * sin(7. * pt.x) * u * u
			var y := pt.y + rise * (1. - smoothstep(.28, .316, pt.x))
			var z := pt.x + .45 * rise * smoothstep(.28, .318, pt.x)
			if col == -1 or col == 43:
				# Tuck both ends into the mattress under their piping.
				x += -.008 if col < 0 else .008
				y = minf(y, .373)
				z = minf(z, .286)
			quilt.add_vertex(Vector3(x, y, z))
			if col >= 0 and j > 0:
				var k := (col + 1) * stride + j
				for index: int in [k - stride - 1, k - 1, k, k - stride - 1, k, k - stride]:
					quilt.add_index(index)
	quilt.generate_normals()
	_part(quilt.commit(), Vector3.ZERO, LAGOON, Finish.Surface.FABRIC, Finish.Cut.QUILT,
		Basis.IDENTITY, Vector2i(0, 2))
	# Turned-back lining, then the two end welts down to the mattress.
	_cloth(Vector3(.343, .427, .011), Vector3(.117, .048, .574), CANVAS,
		Finish.Cut.LINEN, Basis(Y, -.061))
	for end: float in [-.814, .379]:
		var seam: Array[Vector3] = []
		for pt: Vector2 in section:
			seam.append(Vector3(end + (.024 * sin(7. * pt.x) if end > 0. else 0.), pt.y, pt.x))
		p.hose(seam, .0075, BRASS)


func _linen_rack() -> void:
	# The shelf hangs off the aft return, above the boots. Two folded
	# garments, sleeve over cuff and a crew neck nested under the rail.
	var shelf := Vector3(-.733, .788, -.073)
	p.plate(shelf, Vector3(.309, .028, .466), F.JADE)
	for z: float in [-.235, .096]:
		_bar(Vector3(-.819, .763, z), Vector3(.155, .023, .041), STEEL)
		p.pin(Vector3(-.748, .771, z), Y * .023, .013, BRASS, 8)
	_cloth(shelf + Y * .037, Vector3(.236, .051, .362), RUST)
	var shirt := shelf + Vector3(.01, .079, -.006)
	_cloth(shirt, Vector3(.239, .054, .317), Color("5a7991"), Finish.Cut.PAD)
	for s: float in [-1., 1.]:
		_cloth(shirt + Vector3(.072 * s, .029, .032), Vector3(.063, .035, .194),
			Color("49657d"), Finish.Cut.PAD, Basis(Y, -.36 * s))
		_cloth(shirt + Vector3(.041 * s, .037, .118), Vector3(.065, .028, .034), CANVAS)
	var collar: Array[Vector3] = []
	for i in 9:
		var angle := PI * i / 8.
		collar.append(shirt + Vector3(.046 * cos(angle), .028, -.145 + .054 * sin(angle)))
	p.hose(collar, .008, CANVAS)
	p.hose([shelf + Vector3(-.107, .006, .194), shelf + Vector3(-.107, .073, .194),
		shelf + Vector3(-.094, .087, .194), shelf + Vector3(.094, .087, .194),
		shelf + Vector3(.107, .073, .194), shelf + Vector3(.107, .006, .194)], .008, BRASS)


func _reading_lamp(parent: Node3D) -> void:
	# Shield the lens from the pilot. Only this short cone lights the
	# pillow. No omni, shadow map, per-frame controller or extra texture.
	p.pin(SCONCE + X * .127, X * .054, .057, F.JADE, 16)
	p.pin(SCONCE + X * .088, X * .068, .018, BRASS)
	p.plate(SCONCE + Y * .024, Vector3(.16, .056, .125), F.OXIDE)
	p.plate(SCONCE - Y * .003, Vector3(.143, .019, .105), INK)
	var diffuser := p.show_mesh(parent, "Opal", p.art.rounded_box(Vector3(.115, .014, .084)))
	diffuser.position = SCONCE - Y * .014
	diffuser.material_override = p.art.material(F.WARM, true)
	var light := SpotLight3D.new()
	light.name = "ReadingLight"
	light.position = SCONCE - Y * .031
	light.basis = Basis.looking_at(Vector3(.497, .424, .038) - light.position)
	light.spot_angle = 47.
	light.spot_range = .74
	light.light_color = Color("ffcc91")
	light.light_energy = .44
	light.light_specular = .18
	light.light_cull_mask = F.CABIN_LAYER
	light.shadow_enabled = false
	parent.add_child(light)


func sleeper(parent: Node3D) -> void:
	p.plate(Y * .043, Vector3(1.684, .086, .563), INK)
	p.plate(Y * .18, Vector3(1.767, .218, .595), F.JADE)
	p.plate(Y * .286, Vector3(1.805, .042, .625), STEEL)
	for s: float in [-1., 1.]:
		# The raised returns are carried all the way down to the plinth.
		var cheek := X * (.875 * s)
		p.plate(cheek + Vector3(0., .474, -.046), Vector3(.053, .904, .531), SHELL)
		_bar(cheek + Vector3(0., .46, .219), Vector3(.052, .875, .022), F.JADE)
		_bar(cheek + Vector3(0., .5, .231), Vector3(.019, .72, .006), F.OXIDE)
		for y: float in [.093, .877]:
			_bolt(cheek + Vector3(0., y, .23))
		var drawer := X * (.428 * s) + Vector3(0., .168, .297)
		p.plate(drawer, Vector3(.819, .183, .031), SHELL)
		_stripe(drawer + Vector3(0., -.047, .016), .786)
		p.plate(drawer + Vector3(0., .036, .016), Vector3(.228, .057, .012), INK)
		_bar(drawer + Vector3(0., .049, .025), Vector3(.186, .015, .011), STEEL)
	# Open at shoulder level. A narrow stringer ties the two returns above
	# the arms. A single pad at the head protects the pillow from the frame.
	p.plate(Vector3(0., .845, -.296), Vector3(1.732, .155, .043), F.JADE)
	_stripe(Vector3(0., .849, -.273), 1.65)
	p.pad(Vector3(.819, .595, -.006), Vector3(.055, .415, .483), Chair.BOOT)
	_cloth(Vector3(0., .347, 0.), Vector3(1.683, .098, .598), CANVAS)
	_quilt()
	_cloth(Vector3(.584, .428, .018), Vector3(.399, .095, .516),
		Color("f2d7aa"), Finish.Cut.LINEN, Basis(Z, .059))
	_linen_rack()
	_reading_lamp(parent)
	p.flush(parent, "SleepingBay")


# Radius / height in vertical order. Continue past the rolled lip and
# down the inner wall for open vessels. Shared indices around the seam,
# one vertex at either pole. No stacked solid disks across an empty cup.
func _turn(at: Vector3, path: Array[Vector2], colour: Color, sides := 20) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev := 0
	var count := 0
	for i in path.size():
		var row := count
		var single := path[i].x == 0.
		for j in (1 if single else sides):
			var spoke := Vector2.from_angle(TAU * j / sides) * path[i].x
			tool.add_vertex(Vector3(spoke.x, path[i].y, spoke.y))
			count += 1
		if i:
			var pole := path[i - 1].x == 0.
			for j in sides:
				var next := (j + 1) % sides
				var a := prev if pole else prev + j
				var b := row if single else row + j
				if not pole:
					for k: int in [a, prev + next, b]:
						tool.add_index(k)
				if not single:
					for k: int in [prev if pole else prev + next, row + next, b]:
						tool.add_index(k)
		prev = row
	tool.generate_normals()
	_part(tool.commit(), at, colour, Finish.Surface.ALLOY, Finish.Cut.LACQUER)


func mug(at: Vector3, colour: Color, side: float) -> void:
	p.pin(at - Y * .004, Y * .004, .055, INK, 20)
	p.pin(at - Y * .001, Y * .002, .045, BRASS, 20)
	_turn(at, [Vector2.ZERO, Vector2(.032, 0.), Vector2(.037, .005),
		Vector2(.04, .068), Vector2(.042, .074), Vector2(.041, .077),
		Vector2(.037, .077), Vector2(.035, .072), Vector2(.032, .009),
		Vector2(0., .008)], colour)
	var loop: Array[Vector3] = []
	for i in 10:
		var t := PI * i / 9.
		loop.append(at + Vector3(side * (.036 + .029 * sin(t)), .043 + .022 * cos(t), 0.))
	p.hose(loop, .0065, colour)
	# A rolled rim keeps the enamel hollow under the spout.
	var band: Array[Vector3] = []
	for j in 21:
		band.append(at + Vector3(.041 * cos(TAU * j / 20.), .073, .041 * sin(TAU * j / 20.)))
	p.hose(band, .0024, BRASS)


func flask(at: Vector3) -> void:
	p.pin(at + Y * .007, Y * .014, .067, INK, 20)
	_turn(at + Y * .014, [Vector2.ZERO, Vector2(.045, 0.), Vector2(.051, .008),
		Vector2(.051, .142), Vector2(.049, .15), Vector2(.035, .163),
		Vector2(.035, .178), Vector2(0., .178)], STEEL)
	p.pin(at + Y * .095, Y * .096, .052, LAGOON, 20)
	for h: float in [.047, .143, .187]:
		p.pin(at + Y * h, Y * .009, .053 if h < .18 else .04, BRASS, 20)
	p.pin(at + Y * .207, Y * .035, .046, F.MILK, 20)
	p.pin(at + Y * .226, Y * .006, .04, INK, 20)
	# Handle meets the two collars and folds against the retaining post.
	p.hose([at + Vector3(-.043, .047, 0.), at + Vector3(-.081, .056, 0.),
		at + Vector3(-.09, .069, 0.), at + Vector3(-.09, .123, 0.),
		at + Vector3(-.082, .139, 0.), at + Vector3(-.043, .143, 0.)], .009, RUST)


func _coffee() -> void:
	var base := Vector3(-.366, .672, -.031)
	p.plate(base - Z * .15 + Y * .117, Vector3(.232, .234, .106), F.JADE)
	p.plate(base + Y * .017, Vector3(.212, .034, .215), STEEL)
	_bar(base + Y * .034, Vector3(.181, .004, .179), INK)
	for i in 7:
		_bar(base + Vector3(0., .036, (i - 3) * .024), Vector3(.174, .003, .007), STEEL)
	p.plate(base + Vector3(0., .199, -.05), Vector3(.232, .073, .303), SHELL)
	p.plate(base + Vector3(0., .199, .101), Vector3(.201, .054, .019), RUST)
	p.pin(base + Y * .158, Y * .025, .056, INK, 16)
	p.pin(base + Y * .141, Y * .013, .044, BRASS, 16)
	for side: float in [-1., 1.]:
		p.pin(base + X * (.017 * side) + Y * .126, Y * .019, .008, STEEL, 10)
		p.pin(base + Vector3(.067 * side, .2, .115), Z * .014, .017, INK)
		p.pin(base + Vector3(.067 * side, .2, .124), Z * .004, .011, F.MILK)
	p.hose([base + Vector3(-.08, .165, .049), base + Vector3(-.08, .127, .082),
		base + Vector3(-.081, .082, .082)], .007, STEEL)
	mug(base + Y * .0435, F.MILK, 1.)
	mug(Vector3(-.339, .678, .151), RUST, -1.)


func _provisions() -> void:
	flask(Vector3(.415, .672, -.128))
	# Two sealed ingredient wells with quarter-turn thumb tabs on a single
	# raised rail, leaving the front corner for the proximity control.
	p.plate(Vector3(.377, .684, .052), Vector3(.226, .024, .128), F.JADE)
	for i in 2:
		var well := Vector3(.311 + i * .118, .696, .048)
		p.pin(well + Y * .009, Y * .018, .055, INK, 16)
		p.pin(well + Y * .039, Y * .056, .047, SHELL if i else RUST, 16)
		p.pin(well + Y * .07, Y * .015, .052, STEEL, 16)
		p.pin(well + Y * .079, Y * .006, .041, F.JADE, 16)
		p.plate(well + Y * .087, Vector3(.059, .015, .014), BRASS, Basis(Y, .32 if i else -.32))
	p.plate(SWITCH + Vector3(0., -.004, -.061), Vector3(.152, .106, .106), F.JADE)
	p.pin(SWITCH - Z * .007, Z * .012, .042, INK, 16)
	p.pin(SWITCH, Z * .006, .032, F.HONEY, 16)
	p.pin(SWITCH + Z * .003, Z * .003, .024, F.JADE, 16)
	for i in 3:
		_bar(SWITCH + Vector3((i - 1) * .011, 0., .005),
			Vector3(.005, .027 if i == 1 else .017, .002), F.MILK, Basis(Z, -.27))


func _chiller() -> void:
	p.plate(Y * .046, Vector3(.944, .092, .388), INK)
	p.plate(Vector3(0., .358, -.021), Vector3(.989, .572, .401), F.JADE)
	p.plate(Y * .648, Vector3(1.024, .048, .472), SHELL)
	_stripe(Vector3(0., .648, .236), .974)
	var door := Vector3(-.133, .354, .177)
	p.plate(door, Vector3(.646, .504, .032), INK)
	p.plate(door + Z * .017, Vector3(.616, .478, .031), SHELL)
	p.plate(door + Vector3(0., .155, .032), Vector3(.532, .082, .011), Chair.BOOT)
	p.hose([door + Vector3(-.178, .155, .036), door + Vector3(-.16, .155, .056),
		door + Vector3(.16, .155, .056), door + Vector3(.178, .155, .036)], .011, BRASS)
	for i in 3:
		_bar(door + Vector3(.21, -.132, .034), Vector3(.009, .082, .005), F.JADE,
			Basis(Z, i * PI / 3.))
	var motor := Vector3(.337, .343, .179)
	p.plate(motor, Vector3(.219, .467, .032), INK)
	for i in 8:
		_bar(motor + Vector3(0., -.172 + .035 * i, .02), Vector3(.196, .017, .022),
			STEEL, Basis(X, -.38))
	p.plate(motor + Vector3(0., .149, .017), Vector3(.178, .104, .021), F.OXIDE)
	for s: float in [-1., 1.]:
		var post := Vector3(s * .481, .345, .19)
		_bar(post, Vector3(.041, .559, .031), STEEL)
		for h: float in [-.217, .217]:
			_bolt(post + Y * h + Z * .016)
		# Corner guards continue over the refrigerated drawer into the
		# countertop. Pin both rails to the extension of the same rib.
		var x := s * .492
		p.hose([Vector3(x, .669, -.213), Vector3(x, .79, -.213),
			Vector3(x, .807, -.195), Vector3(x, .807, .181),
			Vector3(x, .787, .201), Vector3(x, .669, .201)], .009, STEEL)


func _hob() -> void:
	var ring := counter_frame() * Counter.RING
	p.plate(Vector3(.018, .681, -.118), Vector3(.419, .018, .207), INK)
	p.pin(ring - Y * .010, Y * .010, .099, STEEL, 32)
	p.pin(ring - Y * .007, Y * .006, .094, INK, 32)
	p.pin(ring - Y * .003, Y * .002, .082, F.OXIDE, 32)
	p.pin(ring - Y * .001, Y * .002, .076, Chair.BOOT, 32)
	for s: float in [-1., 1.]:
		var end := HINGE + X * (LEAF_CENTRE.x + s * .222)
		p.plate(end - Y * .015, Vector3(.025, .055, .064), STEEL)
		p.pin(end, X * .028, .019, F.JADE)
		p.pin(end + X * (.016 * s), X * .007, .014, BRASS, 6)
		# The board rests on the stops when unfolded.
		_bar(Vector3(.018 + s * .171, .675, .202), Vector3(.051, .006, .03), INK)
	p.pin(HINGE + X * LEAF_CENTRE.x, X * .435, .011, STEEL, 16)


func mess(parent: Node3D, board: Node3D) -> void:
	_chiller()
	_coffee()
	_provisions()
	_hob()
	p.flush(parent, "Galley")
	# The reversible leaf is the only moving part. Its work face sits at
	# y=0 in the hinge frame, exactly at the live chopping-board datum.
	p.plate(LEAF_CENTRE - Y * .004, LEAF - Y * .008, F.JADE)
	_part(p.art.rounded_box(LEAF - Vector3(.012, .02, .006)),
		LEAF_CENTRE + Y * .010, CANVAS, Finish.Surface.WOOD, Finish.Cut.PLAIN,
		Basis.IDENTITY, Vector2i(0, 2))
	for s: float in [-1., 1.]:
		p.pin(X * (.018 + .151 * s), X * .067, .014, BRASS)
		_bar(Vector3(.018 + .151 * s, -.017, .033), Vector3(.044, .025, .066), STEEL)
	_bar(LEAF_CENTRE - Y * .016, Vector3(.353, .003, .131), SHELL)
	for i in 3:
		_bar(LEAF_CENTRE + Vector3(-.095 + .043 * i, -.018, 0.),
			Vector3(.019, .003, .113), RUST, Basis(Y, -.31))
	p.flush(board, "FlipTable")
