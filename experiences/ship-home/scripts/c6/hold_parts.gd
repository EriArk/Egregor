# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Service furniture in metres. A fixture's +Z points towards the operator.
## No hull coordinates, equipment grants, prices or simulation in these dies.
## Flush only where the transform or the visibility can change independently.
const Chair := preload("command_chair.gd")
const F := preload("frames.gd")
const Yard := preload("../yard_catalog.gd")
const Reader := preload("../cargo_reader.gd")
const Chamber := preload("../split_chamber.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BLACK := Chair.INK
const SHELL := Chair.SHELL
const STEEL := Chair.STEEL
const BRONZE := Color("d59352")
const MILK := F.MILK
const SLOT := Vector3(.528, .992, .486)
const LOOP := Vector3(-.304, 1.005, .474)
const COLUMN := .485
const LOWER_ROW := .633
const UPPER_ROW := 1.201
const CASES := 12
const DRAWER := Vector3(0., .735, .38)
const BLADE := Vector3(0., 1.42, .633)
var p: Chair.Press


func _init(builder: ShipInterior) -> void:
	p = Chair.Press.new(builder)


func finish() -> void:
	p.free()


# A returned mesh carries the same brushed alloy and lacquer as the helm.
# Use square edged stock for fine grilles and transfers, rolled edges on
# exposed panels. Index the font too, before appending to indexed hardware.
func _stock(mesh: Mesh, at: Vector3, colour: Color, tilt := Basis.IDENTITY,
		cut := ShipInterior.Finish.Cut.PLAIN) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.transform = Transform3D(tilt, at)
	part.material_override = p.art.material(colour)
	p._add(part, ShipInterior.Finish.Surface.ALLOY, cut)


func bar(at: Vector3, size: Vector3, colour: Color, tilt := Basis.IDENTITY) -> void:
	var metal := BoxMesh.new()
	metal.size = size
	_stock(metal, at, colour, tilt)


func legend(at: Vector3, title: String, height: float, colour := MILK) -> void:
	var letters := TextMesh.new()
	letters.font = ThemeDB.fallback_font
	letters.font_size = 48
	letters.pixel_size = height / 48.
	letters.depth = 0.
	letters.text = title
	var stock: Mesh = letters
	var indices: Variant = letters.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	if indices == null or indices.is_empty():
		var glyphs := SurfaceTool.new()
		glyphs.create_from(letters, 0)
		glyphs.index()
		stock = glyphs.commit()
	_stock(stock, at, colour)


func _bolt(at: Vector3, radius := .011) -> void:
	p.pin(at, Z * .009, radius, STEEL, 6)
	bar(at + Z * .005, Vector3(radius * 1.15, .003, .002), BLACK, Basis(Z, .48))


func _handle(at: Vector3, half: float, reach: float, radius: float, colour: Color) -> void:
	p.hose([at - X * half, at - X * half + Z * (reach * .72),
		at - X * (half - radius * 1.6) + Z * reach, at + X * (half - radius * 1.6) + Z * reach,
		at + X * half + Z * (reach * .72), at + X * half], radius, colour)


func hatch(at: Vector3, width: float, height: float) -> void:
	p.plate(at, Vector3(width, height, .031), BLACK)
	p.plate(at + Z * .016, Vector3(width - .02, height - .019, .019), SHELL)
	var grip := at + Z * .026
	p.plate(grip, Vector3(.165, .043, .008), F.SLATE)
	bar(grip + Z * .007, Vector3(.123, .012, .009), BRONZE)
	for s: float in [-1., 1.]:
		_bolt(grip + X * (s * (width * .5 - .034)))
		p.pin(at + Y * (height * .47) + X * (width * .29 * s), X * .07, .012, STEEL)


func _plinth(half: float, depth: float) -> void:
	p.plate(Vector3(0., .051, depth * .5), Vector3(half * 2., .102, depth), BLACK)
	p.plate(Vector3(0., .103, depth * .5), Vector3(half * 2., .046, depth), F.JADE)
	bar(Vector3(0., .097, depth), Vector3(half * 1.87, .016, .004), F.OXIDE)


func _uprights(half: float, height: float, depth: float) -> void:
	for s: float in [-1., 1.]:
		var x := (half - .039) * s
		p.plate(Vector3(x, height * .5, depth * .5), Vector3(.078, height, depth), F.SLATE)
		p.plate(Vector3(x, height * .5, depth), Vector3(.056, height - .066, .023), SHELL)
		bar(Vector3(x, height * .5, depth + .013), Vector3(.018, height - .31, .005), F.OXIDE)
		for h: float in [.081, height - .081]:
			_bolt(Vector3(x, h, depth + .012))


func cargo_frame(parent: Node3D) -> void:
	_plinth(.825, .462)
	_uprights(.84, 1.602, .432)
	p.plate(Vector3(0., .833, .052), Vector3(1.55, 1.50, .089), F.JADE)
	# Two recessed combs. The feet of every case have their own tread.
	for y: float in [.536, 1.108]:
		p.plate(Vector3(0., y - .027, .277), Vector3(1.56, .054, .371), STEEL)
		p.plate(Vector3(0., y + .177, .108), Vector3(1.50, .351, .026), BLACK)
		for i in 7:
			var x := (i - 3) * .238
			bar(Vector3(x, y + .165, .129), Vector3(.013, .314, .021), BRONZE)
			bar(Vector3(x, y + .014, .291), Vector3(.012, .027, .312), F.SLATE)
		_handle(Vector3(0., y + .059, .417), .74, .061, .015, BRONZE)
	# Lower pockets reserve separate space for a field case and a manifest.
	bar(Vector3(0., .304, .27), Vector3(.026, .358, .346), STEEL)
	for s: float in [-1., 1.]:
		_handle(Vector3(.379 * s, .182, .394), .349, .087, .015, F.JADE)
		for i in 4:
			bar(Vector3(.379 * s + (i - 1.5) * .155, .155, .478),
				Vector3(.018, .058, .018), BRONZE)
	p.plate(Vector3(0., .992, .279), Vector3(1.558, .174, .405), F.SLATE)
	p.plate(Vector3(0., .992, .478), Vector3(1.47, .147, .016), BLACK)
	legend(Vector3(-.033, .992, .49), "CARGO", .089)
	hatch(Vector3(-.554, .992, .485), .342, .127)
	p.plate(Vector3(0., 1.552, .275), Vector3(1.588, .122, .402), SHELL)
	bar(Vector3(0., 1.56, .478), Vector3(1.49, .062, .009), F.JADE)
	for s: float in [-1., 1.]:
		for i in 3:
			bar(Vector3(s * (.63 + i * .038), 1.56, .485), Vector3(.016, .065, .006),
				F.HONEY, Basis(Z, -.32 * s))
	legend(Vector3(0., 1.56, .486), "MATRIX", .051)
	_bumper(SLOT)
	p.flush(parent, "Compression")


func containment(parent: Node3D) -> void:
	# A single switched surface. Unpowered shelves retain their metalwork.
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y: float in [.536, 1.108]:
		for i in 6:
			batch.append_from(p.art.rounded_box(Vector3(.158, .009, .006)), 0,
				Transform3D(Basis.IDENTITY, Vector3((i - 2.5) * .238, y - .026, .464)))
	var lights := p.show_mesh(parent, "Comb", batch.commit())
	lights.material_override = p.art.material(F.ICE, true)


func parcels(parent: Node3D, bins: Array[Node3D]) -> MultiMeshInstance3D:
	# The locator order is also ServiceRacks.pack's prefix order. A single
	# instanced surface is drawn even with every individual socket occupied.
	p.plate(Vector3.ZERO, Vector3(.214, .296, .266), Color("d9ccc1"))
	for s: float in [-1., 1.]:
		p.plate(Y * (s * .147), Vector3(.219, .022, .276), BLACK)
		bar(X * (s * .074), Vector3(.014, .294, .278), MILK)
	p.plate(Vector3(0., .025, .135), Vector3(.106, .061, .014), F.SLATE)
	bar(Vector3(0., .025, .146), Vector3(.061, .013, .011), F.HONEY)
	p.flush(parent, "Pattern")
	var pattern := parent.get_node("Pattern") as MeshInstance3D
	var boxes := MultiMesh.new()
	boxes.transform_format = MultiMesh.TRANSFORM_3D
	boxes.use_colors = true
	boxes.mesh = pattern.mesh
	pattern.free()
	boxes.instance_count = CASES
	var dye := [Color("eea967"), Color("7fc2c3"), MILK, Color("afcebc"), Color("cc897c"), Color("8daac8")]
	for i in CASES:
		var pin := Marker3D.new()
		pin.name = "Crate%d" % i
		var height := 1. - .082 * ((i * 5) % 4)
		var x: float = [-.5, .5, -1.5, 1.5, -2.5, 2.5][i % 6] * .238
		pin.position = Vector3(x, (.536 if i < 6 else 1.108) + .158 * height, .288)
		parent.add_child(pin)
		bins.append(pin)
		boxes.set_instance_transform(i, pin.transform.scaled_local(Vector3(1., height, 1.)))
		boxes.set_instance_color(i, dye[(i + (2 if i >= 6 else 0)) % 6])
	boxes.visible_instance_count = 0
	var rack := MultiMeshInstance3D.new()
	rack.name = "Crates"
	rack.multimesh = boxes
	rack.layers = F.CABIN_LAYER
	rack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rack)
	return rack


func manifest(parent: Node3D, field: bool) -> void:
	parent.position = Vector3(-.38 if field else .38, .126, .278)
	if field:
		p.plate(Y * .127, Vector3(.627, .254, .271), F.JADE)
		p.hose([Vector3(-.109, .246, 0.), Vector3(-.109, .298, 0.), Vector3(-.086, .319, 0.),
			Vector3(.086, .319, 0.), Vector3(.109, .298, 0.), Vector3(.109, .246, 0.)], .013, BRONZE)
		for s: float in [-1., 1.]:
			bar(Vector3(.215 * s, .129, 0.), Vector3(.036, .258, .281), BRONZE)
		legend(Vector3(0., .148, .139), "FIELD  /  02", .046)
	else:
		for i in 4:
			var at := Vector3((i - 1.5) * .166, .139, 0.)
			p.plate(at, Vector3(.157, .278, .252), F.OXIDE)
			bar(at, Vector3(.146, .041, .257), MILK)
			p.pin(at + Z * .133, Z * .018, .026, F.JADE, 8)
	p.flush(parent, "Case" if field else "Sealed")
	parent.hide()


# Side cheeks and a raised hand guard fence the *full* insertion stroke.
func _bumper(at: Vector3) -> void:
	for s: float in [-1., 1.]:
		p.plate(at + Vector3(.218 * s, 0., .087), Vector3(.028, .136, .188), F.SLATE)
	_handle(at + Vector3(0., -.074, .006), .218, .188, .015, BRONZE)


# Standard cargo_reader.gd sockets and animation. The baked face, removable
# module and retracting PCB each use one surface. Keep Module/Circuit/Status
# for copy_from, sync, insert and the existing hand target.
func socket(parent: Node3D, at: Vector3, reader: Reader) -> void:
	reader.art = p.art
	reader.slot = Node3D.new()
	reader.slot.name = "Reader"
	parent.add_child(reader.slot)
	reader.slot.position = at
	reader.slot.scale = Vector3.ONE * 1.15
	p.plate(Vector3.ZERO, Vector3(.34, .108, .014), STEEL)
	p.plate(Vector3(-.018, 0., .008), Vector3(.229, .058, .009), BLACK)
	for s: float in [-1., 1.]:
		_bolt(Vector3(.15 * s, 0., .009), .007)
	p.flush(reader.slot, "Throat")
	reader.led = p.art.box(reader.slot, Vector3(.12, 0., .013), Vector3(.018, .036, .008), F.HONEY)
	reader.led.name = "Status"
	reader.led.layers = F.CABIN_LAYER
	reader.led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reader.board = Node3D.new()
	reader.board.name = "Module"
	reader.board.position = Vector3(-.018, 0., .018)
	reader.slot.add_child(reader.board)
	p.plate(Vector3.ZERO, Vector3(.222, .049, .013), F.JADE)
	bar(Z * .008, Vector3(.095, .006, .006), Reader.GOLD)
	p.flush(reader.board, "Pull")
	bar(-Z * .069, Vector3(.198, .008, .134), Reader.PCB)
	for i in 18:
		bar(Vector3((i - 8.5) * .01, .005, -.127), Vector3(.006, .002, .018), Reader.GOLD)
	for s: float in [-1., 1.]:
		for i in 4:
			bar(Vector3(s * (.033 + i * .014), .008, -.051), Vector3(.009, .008, .022), Reader.CHIP)
		p.pin(Vector3(.066 * s, .009, -.082), Y * .01, .018, Reader.GOLD)
		p.pin(Vector3(.066 * s, .015, -.082), Y * .012, .012, Reader.CRYSTAL)
	bar(Vector3(0., .01, -.071), Vector3(.054, .012, .051), Reader.CHIP)
	p.flush(reader.board, "Circuit")
	reader.board.get_node("Circuit").hide()
	reader.board.hide()
	reader.led.hide()


func fittings_frame(parent: Node3D, sockets: Dictionary) -> void:
	_plinth(.804, .352)
	_uprights(.807, 1.666, .339)
	p.plate(Vector3(0., .862, .066), Vector3(1.48, 1.51, .11), F.JADE)
	for i in Yard.KITS.size():
		var key: String = Yard.KITS[i]
		var x: float = [-COLUMN, COLUMN, 0.][i % 3]
		var at := Vector3(x, UPPER_ROW if i < 3 else LOWER_ROW, .128)
		sockets[key] = at
		p.plate(at, Vector3(.455, .53, .049), SHELL)
		p.plate(at + Vector3(0., .034, .025), Vector3(.401, .414, .026), BLACK)
		for s: float in [-1., 1.]:
			p.plate(at + Vector3(.186 * s, .034, .098), Vector3(.027, .366, .145), STEEL)
			bar(at + Vector3(.186 * s, .034, .173), Vector3(.014, .225, .009),
				F.OXIDE if i < 3 else F.JADE)
		# A differently keyed receptacle is visible behind each cartridge.
		var rim := at + Vector3(0., .062, .042)
		p.pin(rim, Z * .024, .093, STEEL, 6 + i * 2)
		p.pin(rim + Z * .008, Z * .019, .073, F.SLATE, 6 + i * 2)
		for j in 3 + i:
			var v := X.rotated(Z, TAU * j / (3 + i))
			p.pin(rim + v * .046 + Z * .024, Z * .019, .011, BRONZE, 8)
		for j in 5:
			bar(at + Vector3((j - 2) * .046, -.107, .049), Vector3(.021, .053, .022), F.HONEY)
		var plaque := at + Vector3(0., -.218, .029)
		p.plate(plaque, Vector3(.38, .074, .017), F.SLATE)
		legend(plaque + Z * .011, Yard.FITTINGS[key].label, .052)
	p.plate(Vector3(0., 1.57, .208), Vector3(1.486, .143, .291), F.JADE)
	legend(Vector3(0., 1.57, .357), "OUTFITTING", .077)
	for s: float in [-1., 1.]:
		hatch(Vector3(.368 * s, .244, .133), .702, .188)
		for j in 5:
			bar(Vector3(s * (.431 + j * .05), 1.57, .359), Vector3(.019, .086, .011),
				F.HONEY if j == 0 else STEEL, Basis(Z, -.39 * s))
	p.flush(parent, "Carriers")


func cartridge(parent: Node3D, key: String) -> void:
	var colour: Color = [SHELL, F.OXIDE, Color("56898b"), BRONZE,
		Color("708599"), Color("946a81")][Yard.KITS.find(key)]
	var front := Vector3(0., .034, .177)
	p.plate(front - Z * .051, Vector3(.322, .373, .102), colour)
	p.plate(front, Vector3(.283, .338, .026), BLACK)
	for s: float in [-1., 1.]:
		_bolt(front + Vector3(.115 * s, .14, .016))
	var hub := front + Vector3(0., .04, .025)
	match key:
		"economiser":
			for s: float in [-1., 1.]:
				p.pin(hub + X * (.054 * s), Y * .173, .033, STEEL)
			_handle(hub + Y * .051, .054, .05, .012, BRONZE)
		"capacitor":
			for i in 3:
				var cell := hub + X * ((i - 1) * .075)
				p.pin(cell, Y * .162, .032, BRONZE)
				p.pin(cell + Y * .074, Y * .024, .035, MILK)
		"scanner":
			p.pin(hub, Z * .059, .098, STEEL, 20)
			p.pin(hub + Z * .027, Z * .031, .081, F.JADE, 20)
			p.pin(hub + Z * .043, Z * .012, .049, F.ICE, 16)
			p.pin(hub + Vector3(-.021, .021, .05), Z * .006, .012, MILK)
		"radiator":
			for i in 7:
				bar(hub + Y * ((i - 3) * .026), Vector3(.203, .012, .07), STEEL)
		"inductor":
			for i in 6:
				p.pin(hub + X * ((i - 2.5) * .032), X * .022, .061, F.OXIDE)
		"regulator":
			p.pin(hub, Z * .054, .099, BRONZE, 6)
			p.pin(hub + Z * .032, Z * .028, .077, F.JADE, 6)
			p.pin(hub + Z * .046, Z * .014, .034, MILK, 6)
	_handle(front + Vector3(0., -.102, .012), .105, .061, .013, colour)
	p.flush(parent, "Cartridge")
	parent.hide()


func _tank(side: float) -> void:
	var axis := Vector3(side * .304, .88, .217)
	var band := F.OXIDE if side < 0. else F.JADE
	_stock(p.art.section(.171, .171, .917, 24), axis, MILK, Basis.IDENTITY,
		ShipInterior.Finish.Cut.SLEEVE)
	for s: float in [-1., 1.]:
		var cap := axis + Y * (s * .526)
		_stock(p.art.section(.172, .076, .136, 24), cap, SHELL,
			Basis(X, PI if s < 0. else 0.), ShipInterior.Finish.Cut.SLEEVE)
		p.pin(cap + Y * (s * .087), Y * .052, .064, STEEL, 16)
		p.pin(axis + Y * (s * .392), Y * .079, .18, STEEL, 24)
		p.pin(axis + Y * (s * .392), Y * .037, .183, band, 24)
		p.pin(axis + Y * (s * .46), Y * .021, .175, BLACK, 24)
		var clamp := axis + Vector3(side * .178, s * .392, -.043)
		p.plate(clamp, Vector3(.087, .103, .229), STEEL)
		_bolt(clamp + Z * .118, .018)
	# Paired supply / return hoses terminate at the foot compression nuts.
	var foot := Vector3(side * .419, .117, .255)
	p.hose([axis - Y * .616, axis - Y * .662, foot + Vector3(-side * .043, .068, 0.),
		foot + Y * .053, foot], .031, band)
	p.pin(foot + Y * .018, Y * .067, .049, STEEL, 8)
	var tag := axis + Vector3(0., -.176, .173)
	p.plate(tag, Vector3(.244, .116, .035), band)
	legend(tag + Z * .021, "FUEL" if side < 0. else "RETURN", .046)
	# The elbows above the starboard bottle meet the real pulse conduit.
	var head := axis + Y * .62
	var end := Vector3(.35, 1.78, .26) if side > 0. else Vector3(-.192, 1.658, .102)
	p.hose([head, head + Y * .057, end - Y * .046, end], .026, band)
	p.pin(end, Y * .076, .044, STEEL, 8)


func fuel_frame(parent: Node3D) -> void:
	_plinth(.584, .463)
	p.plate(Vector3(0., .828, .002), Vector3(1.146, 1.402, .053), F.SLATE)
	for s: float in [-1., 1.]:
		_tank(s)
		var a := Vector3(.555 * s, .16, .174)
		p.hose([a, a + Z * .212, a + Vector3(0., .061, .267),
			a + Vector3(0., 1.206, .267), a + Vector3(0., 1.265, .212),
			a + Y * 1.265], .021, BRONZE)
		p.plate(a + Y * .617 - Z * .057, Vector3(.061, 1.33, .209), STEEL)
	# A vertical sight glass leaves the zero and full ticks in the same
	# coordinates used by both machinery.animate and split_chamber._fill.
	p.plate(Vector3(0., .999, .195), Vector3(.208, 1.125, .306), BLACK)
	for i in 11:
		var major := i % 5 == 0
		bar(Vector3(.062 if major else .073, .50 + .1 * i, .354),
			Vector3(.059 if major else .037, .012, .012), MILK if major else STEEL)
	bar(Vector3(-.076, 1., .354), Vector3(.009, 1.01, .012), BRONZE)
	p.plate(Vector3(0., .283, .179), Vector3(.218, .327, .32), F.SLATE)
	hatch(Vector3(0., .274, .345), .305, .205)
	p.plate(Vector3(-.304, 1.005, .426), Vector3(.428, .208, .096), BLACK)
	_bumper(LOOP)
	# Header and retainer for the high-pressure return and inlet.
	p.plate(Vector3(0., 1.602, .074), Vector3(.942, .142, .115), F.JADE)
	legend(Vector3(0., 1.602, .135), "FUEL   /   RETURN", .059)
	p.flush(parent, "Manifold")


func receiver_frame(parent: Node3D) -> void:
	_plinth(.363, .549)
	p.plate(Vector3(0., .911, .063), Vector3(.721, 1.583, .103), SHELL)
	p.plate(Vector3(0., 1.074, .128), Vector3(.636, .766, .036), BLACK)
	p.plate(Vector3(0., .402, .186), Vector3(.709, .583, .312), F.JADE)
	hatch(Vector3(0., .345, .341), .57, .293)
	p.plate(Vector3(0., .572, .346), Vector3(.489, .133, .034), BLACK)
	p.plate(Vector3(0., .66, .324), Vector3(.718, .077, .467), STEEL)
	# A fixed reach guard below the open drawer keeps the entire 157 mm
	# stroke inside the physical cabinet, including on a remote cycle.
	_handle(Vector3(0., .618, .484), .323, .291, .017, F.OXIDE)
	for s: float in [-1., 1.]:
		p.plate(Vector3(.345 * s, 1.062, .322), Vector3(.04, .776, .485), F.SLATE)
		p.plate(Vector3(.314 * s, 1.145, .603), Vector3(.049, .64, .088), BRONZE)
		bar(Vector3(.314 * s, 1.145, .648), Vector3(.018, .572, .01), BLACK)
		for h: float in [.867, 1.428]:
			_bolt(Vector3(.314 * s, h, .655))
		for j in 3:
			p.pin(Vector3(.226 * s, 1.10 + (j - 1) * .134, .149), Z * .041, .04, F.JADE)
	p.plate(Vector3(0., 1.569, .32), Vector3(.733, .202, .539), SHELL)
	p.plate(Vector3(0., 1.568, .588), Vector3(.634, .112, .028), BLACK)
	legend(Vector3(0., 1.568, .606), "SPLITTER", .077)
	for i in 8:
		bar(Vector3((i - 3.5) * .069, 1.673, .394), Vector3(.039, .011, .238), F.SLATE)
	p.flush(parent, "Receiver")


func conduit(parent: Node3D) -> void:
	var route: Array[Vector3] = []
	route.assign(Chamber.PIPE)
	p.hose(route, .024, BRONZE)
	for point in route:
		p.pin(point, Y * .081, .037, STEEL, 8)
	for i in 5:
		p.pin(Vector3(.468 + i * .119, 1.78, .56), X * .031, .031, F.JADE, 10)
	p.flush(parent, "ReturnLine")


# The inherited chamber places these two assemblies in its manifold basis.
func tray(parent: Node3D) -> void:
	p.plate(Vector3.ZERO, Vector3(.634, .058, .409), STEEL)
	p.pin(Vector3(0., .044, .01), Y * .034, .194, BRONZE, 24)
	p.pin(Vector3(0., .063, .01), Y * .02, .166, F.JADE, 24)
	p.pin(Vector3(0., .074, .01), Y * .007, .133, BLACK, 20)
	bar(Vector3(0., .004, .209), Vector3(.231, .037, .011), BLACK)
	bar(Vector3(0., .004, .216), Vector3(.164, .009, .005), F.HONEY)
	p.flush(parent, "Drawer")


func shutter(parent: Node3D) -> MeshInstance3D:
	p.plate(Vector3.ZERO, Vector3(.55, .071, .052), BRONZE)
	bar(Z * .028, Vector3(.419, .042, .008), BLACK)
	for i in 7:
		bar(Vector3((i - 3) * .056, 0., .034), Vector3(.025, .032, .006), F.HONEY, Basis(Z, -.26))
	p.flush(parent, "Shutter")
	return parent.get_node("Shutter") as MeshInstance3D
