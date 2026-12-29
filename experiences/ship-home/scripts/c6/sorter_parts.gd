# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/c6/hold_parts.gd"
## Aft assay machine. X along the six bins, +Z towards the aisle. Dimensions
## in metres, including the full moving envelope of the reader and probes.
const Console := preload("bridge_instruments.gd")
const Fleet := preload("../fleet.gd")
const PITCH := .76
const TILT := -.98
const HUB := Vector3(0., 1.114, -.022)
const BED := Vector3(0., -.173, .628)
const LENS := Vector3(.145, .251, .763)
const PROBE := Vector3(0., -.168, .784)
const CYCLE := .78
const DARK := Color("10232d")
const COOL := Color("8bd6d3")


static func centre(i: int) -> Vector3:
	return Vector3((i % 3 - 1) * PITCH, 1.396 if i < 3 else .716, 0.)


func chassis(parent: Node3D, port: Vector3) -> void:
	# Isolated feet, two runners and the return filter below the sample beds.
	for s: float in [-1., 1.]:
		for z: float in [-.415, .424]:
			var foot := Vector3(s * 1.029, .033, z)
			p.plate(foot, Vector3(.407, .066, .333), BLACK)
			p.plate(foot + Y * .053, Vector3(.39, .044, .312), STEEL)
			for x: float in [-.156, .156]:
				p.pin(foot + Vector3(x, .084, .096), Y * .026, .024, F.SLATE, 6)
		p.plate(Vector3(s * 1.029, .202, 0.), Vector3(.219, .188, 1.15), F.JADE)
		p.plate(Vector3(0., .344, .037 + s * .478), Vector3(2.518, .114, .252), F.SLATE)
	p.plate(Vector3(-.349, .207, .424), Vector3(1.409, .195, .424), BLACK)
	for i in 17:
		bar(Vector3(-.366 + (i - 8) * .073, .204, .65), Vector3(.037, .153, .044),
			STEEL if i % 4 else BRONZE, Basis(X, -.28))
	# A sloping socket in the sill. The long PCB rises into a recess below
	# the last tray, not through the captain's boots or the deck.
	var slope := Basis(X, TILT)
	p.plate(port + Vector3(0., .036, -.201), Vector3(.548, .198, .303), F.JADE)
	p.frame = Transform3D(slope, port)
	p.plate(-Z * .058, Vector3(.535, .186, .106), BLACK)
	for s: float in [-1., 1.]:
		var stop := X * (.232 * s)
		p.plate(stop, Vector3(.049, .174, .055), F.OXIDE)
		_bolt(stop + Z * .028)
	p.frame = Transform3D.IDENTITY
	# The drum is cradled between a rear beam and the two pressure flanges.
	p.pin(HUB, X * 2.368, .541, F.JADE, 24)
	p.plate(Vector3(0., 1.056, -.495), Vector3(2.318, 1.365, .213), STEEL)
	p.plate(Vector3(0., 1.056, .287), Vector3(2.327, 1.355, .418), BLACK)
	for s: float in [-1., 1.]:
		_end(s)
	_header()
	for i in 6:
		_cassette(i)
	p.flush(parent, "Separator")


func _end(s: float) -> void:
	# The forward cheek is the first thing visible from the quay lift.
	# A bolted bearing race, copper return and tension links frame the rotor.
	p.frame = Transform3D(Basis(Y, s * PI * .5), HUB + X * (s * 1.176))
	p.plate(Vector3(0., -.078, .014), Vector3(1.048, 1.33, .073), F.JADE)
	p.pin(Z * .054, Z * .059, .411, STEEL, 32)
	p.pin(Z * .081, Z * .029, .355, BLACK, 32)
	for i in 12:
		var ring := X.rotated(Z, TAU * i / 12.)
		_bolt(ring * .382 + Z * .084, .016)
	for side: float in [-1., 1.]:
		var x := side * .47
		p.plate(Vector3(x, -.074, .065), Vector3(.091, 1.337, .062), SHELL)
		for y: float in [-.66, .508]:
			_bolt(Vector3(x, y, .096), .02)
		p.hose([Vector3(.295 * side, -.7, .071), Vector3(.295 * side, -.476, .071),
			Vector3(.355 * side, -.414, .071), Vector3(.475 * side, -.414, .071)], .026, BRONZE)
	p.plate(Vector3(0., -.575, .052), Vector3(.487, .182, .073), F.SLATE)
	for i in 4:
		bar(Vector3(0., -.634 + i * .039, .095), Vector3(.39, .015, .017), STEEL, Basis(X, .33))
	p.plate(Vector3(0., .494, .064), Vector3(.751, .125, .054), SHELL)
	legend(Vector3(0., .494, .094), "C6", .099, BLACK)
	for side: float in [-1., 1.]:
		for i in 3:
			bar(Vector3(side * (.19 + i * .061), .494, .095), Vector3(.032, .095, .006),
				F.OXIDE, Basis(Z, -.32))
	p.frame = Transform3D.IDENTITY
	var rib := Vector3(s * 1.203, 1.065, .639)
	p.plate(rib, Vector3(.122, 1.49, .359), SHELL)
	p.plate(rib + Z * .172, Vector3(.091, 1.34, .041), F.JADE)
	for y: float in [-.605, .605]:
		_bolt(rib + Vector3(0., y, .193), .018)
	p.frame = Transform3D(Basis(Z, PI * .5), rib)
	_handle(Z * .188, .225, .031, .014, BRONZE)
	p.frame = Transform3D.IDENTITY


func _header() -> void:
	# No floating plumbing. Both lines turn into the end bearings, held
	# together by common saddle clamps above each cassette divider.
	p.plate(Vector3(0., 1.785, .027), Vector3(2.478, .151, 1.215), F.JADE)
	for z: float in [-.31, -.088]:
		for s: float in [-1., 1.]:
			p.plate(Vector3(s * 1.244, 1.716, z), Vector3(.14, .094, .124), F.SLATE)
			p.pin(Vector3(s * 1.267, 1.776, z), Y * .051, .048, BLACK)
		p.hose([Vector3(-1.271, 1.683, z), Vector3(-1.271, 1.882, z),
			Vector3(-1.144, 2.009, z), Vector3(1.144, 2.009, z),
			Vector3(1.271, 1.882, z), Vector3(1.271, 1.683, z)], .042, BRONZE if z < -.2 else STEEL)
	for x: float in [-1.109, -.38, .38, 1.109]:
		p.plate(Vector3(x, 1.959, -.199), Vector3(.072, .219, .361), F.SLATE)
		p.pin(Vector3(x, 2.069, -.199), Y * .029, .022, STEEL, 6)
	p.plate(Vector3(0., 1.877, .455), Vector3(2.32, .236, .368), BLACK)
	p.plate(Vector3(0., 1.862, .673), Vector3(2.513, .228, .111), SHELL)
	p.plate(Vector3(0., 1.863, .728), Vector3(2.31, .148, .038), F.JADE)
	legend(Vector3(0., 1.86, .749), "C6   /   ORE", .113)
	for s: float in [-1., 1.]:
		_bolt(Vector3(1.202 * s, 1.86, .729), .018)
		for i in 3:
			bar(Vector3((.911 + i * .065) * s, 1.863, .75), Vector3(.033, .102, .005),
				F.HONEY, Basis(Z, -.35 * s))
		bar(Vector3(.624 * s, 1.863, .75), Vector3(.36, .031, .006), BLACK)
	# Bolt for the feed bus, strapped crate for the compression link.
	for s: float in [-1., 1.]:
		bar(Vector3(-.394 + s * .007, 1.863 + s * .017, .751),
			Vector3(.015, .05, .006), MILK, Basis(Z, -.45))
	bar(Vector3(-.394, 1.863, .751), Vector3(.037, .012, .007), MILK)
	bar(Vector3(.393, 1.863, .751), Vector3(.063, .056, .007), MILK)
	bar(Vector3(.393, 1.863, .755), Vector3(.013, .056, .006), F.JADE)


# Drawn steel with a cut-through, chamfered throat. The same folded return
# is used on all six, with an inset rubber seal and a different index stripe.
func _rim(half: Vector2, corner: float, z: float) -> PackedVector3Array:
	var a := half.x
	var b := half.y
	var c := a - corner
	var d := b - corner
	return PackedVector3Array([Vector3(c, b, z), Vector3(-c, b, z),
		Vector3(-a, d, z), Vector3(-a, -d, z), Vector3(-c, -b, z),
		Vector3(c, -b, z), Vector3(a, -d, z), Vector3(a, d, z)])


func _fold(a: PackedVector3Array, b: PackedVector3Array, tone: Color) -> void:
	var section := SurfaceTool.new()
	section.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var j := (i + 1) % 8
		for point: Vector3 in [a[i], b[i], b[j], a[i], b[j], a[j]]:
			section.add_vertex(point)
	section.generate_normals()
	section.index()
	_stock(section.commit(), Vector3.ZERO, tone)


func _cassette(i: int) -> void:
	p.frame = Transform3D(Basis.IDENTITY, centre(i))
	var dye: Color = Yard.COLORS[Fleet.MINERALS[i]] if i < 5 else F.HONEY
	var back := _rim(Vector2(.361, .314), .058, .49)
	var lip := _rim(Vector2(.361, .314), .058, .716)
	var face := _rim(Vector2(.337, .292), .052, .744)
	var edge := _rim(Vector2(.276, .192), .053, .744)
	var seal := _rim(Vector2(.264, .18), .045, .728)
	_fold(back, lip, F.SLATE)
	_fold(lip, face, STEEL)
	_fold(face, edge, SHELL)
	_fold(edge, seal, BLACK)
	_fold(seal, _rim(Vector2(.264, .18), .045, .491), F.JADE)
	# Recessed bed and its shadow line remain visible when empty.
	bar(Vector3(0., 0., .499), Vector3(.531, .36, .022), DARK)
	bar(BED - Y * .009, Vector3(.447, .018, .246), STEEL)
	for x: float in [-.19, .19]:
		bar(Vector3(x, 0., .512), Vector3(.012, .31, .007), F.SLATE)
	for s: float in [-1., 1.]:
		var rail := Vector3(s * .299, 0., .747)
		bar(rail, Vector3(.042, .413, .021), F.SLATE)
		p.pin(rail + Z * .018, Y * .403, .01, BRONZE, 8)
		for y: float in [-.237, .237]:
			_bolt(rail + Y * y, .013)
	bar(Vector3(-.153, .248, .75), Vector3(.234, .083, .015), BLACK)
	legend(Vector3(-.171, .247, .76), Console.MARKS[i], .081)
	bar(Vector3(-.064, .248, .761), Vector3(.027, .073, .007), dye)
	bar(LENS - Z * .012, Vector3(.221, .048, .022), F.SLATE)
	bar(Vector3(0., -.242, .748), Vector3(.438, .066, .017), BLACK)
	_handle(Vector3(0., -.242, .751), .192, .073, .018, BRONZE)
	p.frame = Transform3D.IDENTITY


# Both inspection ends are on the same axle. A single mesh and pivot.
func rotor(parent: Node3D) -> MeshInstance3D:
	for s: float in [-1., 1.]:
		p.frame = Transform3D(Basis(Y, s * PI * .5), X * (s * 1.176))
		p.pin(Z * .103, Z * .012, .313, F.SLATE, 32)
		for i in 8:
			var spin := Basis(Z, TAU * i / 8.)
			var at := spin * Vector3(.187, .023, .116)
			bar(at, Vector3(.201, .072, .014), F.OXIDE if i != 0 else F.HONEY, spin * Basis(Z, .39))
			bar(at + spin * Vector3(-.011, .023, .009), Vector3(.182, .01, .007), MILK, spin * Basis(Z, .39))
		p.pin(Z * .116, Z * .023, .121, STEEL, 16)
		p.pin(Z * .128, Z * .02, .081, BLACK, 8)
		p.pin(Z * .137, Z * .011, .043, BRONZE, 6)
	p.flush(parent, "Drive")
	var axle := parent.get_node("Drive") as MeshInstance3D
	axle.position = HUB
	return axle


func _array(parent: Node3D, title: String, mesh: Mesh, count: int, colours := false) -> MultiMesh:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_colors = colours
	group.mesh = mesh
	group.instance_count = count
	var instance := MultiMeshInstance3D.new()
	instance.name = title
	instance.multimesh = group
	instance.layers = F.CABIN_LAYER
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return group


func probes(parent: Node3D) -> MultiMesh:
	bar(Vector3.ZERO, Vector3(.596, .023, .021), STEEL)
	bar(Z * .012, Vector3(.481, .009, .006), F.JADE)
	for s: float in [-1., 1.]:
		p.plate(X * (.299 * s) - Z * .009, Vector3(.056, .047, .045), F.OXIDE)
		_bolt(X * (.299 * s) + Z * .014)
	p.flush(parent, "Probe")
	var die := parent.get_node("Probe") as MeshInstance3D
	var group := _array(parent, "Probes", die.mesh, 6)
	die.free()
	return group


func lamps(parent: Node3D) -> MultiMesh:
	var light := StandardMaterial3D.new()
	light.vertex_color_use_as_albedo = true
	light.vertex_color_is_srgb = true
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var block := BoxMesh.new()
	block.size = Vector3(.192, .023, .009)
	block.material = light
	var group := _array(parent, "Indicators", block, 8, true)
	for i in 6:
		group.set_instance_transform(i, Transform3D(Basis.IDENTITY, centre(i) + LENS))
	for i in 2:
		var at := Vector3(.624 * (i * 2 - 1), 1.863, .755)
		group.set_instance_transform(6 + i, Transform3D(Basis.from_scale(Vector3(1.79, 1., 1.)), at))
	return group


# Flat facets and independent silhouettes survive at aisle distance. The
# bottom polygon sits on the bed. Upper grains overlap their own matrix.
func _grain(f: F, base: Vector3, radii: Vector2, height: float, dye: Color,
		sides: int, lean: float, waist: float, cap: float) -> void:
	var shoulder := base + Y * (height * waist) + X * (lean * waist)
	var peak := base + Y * height + X * lean
	var foot := .72 if waist > .6 else .25
	for j in sides:
		var u := Vector2.from_angle(.33 + j * TAU / sides) * radii
		var v := Vector2.from_angle(.33 + (j + 1) * TAU / sides) * radii
		var a := Vector3(u.x, 0., u.y)
		var b := Vector3(v.x, 0., v.y)
		var n := a + b
		var shade := dye.darkened(.112 * ((j * 7) % 3))
		f.face(base + a * foot, base + b * foot, shoulder + b, shoulder + a, n, shade)
		f.face(shoulder + a, shoulder + b, peak + b * cap, peak + a * cap,
			n + Y * .045, shade.lightened(.22))
		if cap > 0.:
			f.triangle(peak, peak + a * cap, peak + b * cap, Y, dye.lightened(.38))
		f.triangle(base, base + a * foot, base + b * foot, -Y, shade)


func sample(parent: Node3D, i: int, material: Material) -> MeshInstance3D:
	if i == 5:
		# A closed mixed-goods tub, not a claim that the player owns scrap.
		p.plate(Y * .102, Vector3(.325, .199, .169), F.JADE)
		p.plate(Y * .021, Vector3(.337, .042, .181), BLACK)
		p.plate(Y * .207, Vector3(.344, .042, .182), STEEL)
		for s: float in [-1., 1.]:
			bar(X * (s * .11) + Y * .118, Vector3(.028, .225, .188), F.HONEY)
		legend(Vector3(0., .115, .086), "+", .121)
		p.flush(parent, "Mixed")
		return parent.get_node("Mixed") as MeshInstance3D
	var f := F.new()
	var sku: String = Fleet.MINERALS[i]
	var shade: Color = Yard.COLORS[sku]
	var matrix: Color = [Color("337e71"), STEEL, COOL, F.SLATE, Color("9b462f")][i]
	_grain(f, Vector3.ZERO, Vector2(.189, .098), .097, matrix, 8, .004, .46, .69)
	match sku:
		"copper":
			# Angular copper branches on a weathered green rind.
			for j in 7:
				var point := Vector3((j - 3) * .043, .048, .024 * sin(j * 2.))
				_grain(f, point, Vector2(.052, .057), .09 + .036 * ((j * 3) % 5),
					shade, 5, .033 if j % 2 else -.032, .74, .48)
		"titanium":
			for j in 5:
				_grain(f, Vector3((j - 2) * .052, .05, .017 * cos(j)), Vector2(.048, .063),
					.224 - absf(j - 2) * .047, shade, 4, .042, .88, .68)
		"quartz":
			for j in 3:
				var lean := (j - 1) * .063
				_grain(f, Vector3(lean, .05, -.023 if j == 1 else .021), Vector2(.059, .066),
					.264 if j == 1 else .156 + j * .022, shade, 6, lean, .71, 0.)
		"magnetite":
			for j in 3:
				_grain(f, Vector3((j - 1) * .099, .05, -.02), Vector2(.095, .078),
					.243 if j == 1 else .157, shade.darkened(.36), 4, -.008, .5, 0.)
			for x: float in [-.054, .054]:
				_grain(f, Vector3(x, .07, .057), Vector2(.057, .039), .104, shade, 4, 0., .5, 0.)
		"bauxite":
			_grain(f, Y * .053, Vector2(.152, .072), .177, matrix, 7, -.015, .55, .65)
			for j in 10:
				var row := j >= 5
				var at := Vector3((j % 5 - 2) * .064, .058 + (.086 if row else 0.), .039 if row else .067)
				_grain(f, at, Vector2(.043, .039), .073 + .013 * ((j * 5) % 4),
					shade.lerp(F.OXIDE, .25 * (j % 3)), 7, -.009, .53, .41)
	var facets := f.batches[F.PAINT]
	facets.index()
	var mineral := p.show_mesh(parent, sku, facets.commit())
	mineral.material_override = material
	return mineral
