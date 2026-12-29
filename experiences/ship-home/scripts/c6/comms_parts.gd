# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/c6/hold_parts.gd"
## Wall-mounted bridge desk. Local +Z faces the operator. The two service
## cards, stock receiver light and changing readouts stay out of the die.
const D := preload("decks.gd")
const ORIGIN := Vector3(-.367, D.UPPER, D.CAB_AFT)
const COLUMN_X := .185
const TOUCH := Vector3(0., .963, .249)
const MOUTH := Vector3(0., .822, .188)
const SCALE := .61
const GLASS := Vector3(0., 1.111, .169)
const LIGHT := Vector3(COLUMN_X, 1.139, .194)
const LIGHT_SCALE := .394
const COVER := Vector3(0., .625, .158)
const DARK := Color("0c1d26")
const TINT := [F.ICE, F.HONEY, MILK]


func _init(art: ShipInterior) -> void:
	super(art)


# Both rails land on the solid aft return below the window gasket. Leave
# space for the cards behind the face and keep the deck clear beneath it.
func _rack() -> void:
	for x: float in [-.32, .32]:
		p.plate(Vector3(x, .728, .022), Vector3(.102, .36, .044), BLACK)
		for y: float in [.595, .864]:
			p.pin(Vector3(x, y, .053), Z * .054, .041, STEEL, 10)
	p.plate(Vector3(0., .866, .078), Vector3(.796, .68, .056), F.JADE)
	p.plate(Vector3(0., .625, .121), Vector3(.784, .206, .055), SHELL)
	# Flush blank with four captive screws. No display or selectable bay.
	p.plate(COVER - Z * .005, Vector3(.468, .162, .010), F.SLATE)
	for s: float in [-1., 1.]:
		for y: float in [-.059, .059]:
			_bolt(COVER + Vector3(.214 * s, y, .004), .008)
		var vent := Vector3(.311 * s, .625, .149)
		p.plate(vent, Vector3(.104, .143, .009), BLACK)
		for i in 6:
			bar(vent + Vector3(0., (i - 2.5) * .019, .006), Vector3(.084, .008, .012),
				STEEL, Basis(X, -.24))
		# A cranked return pipe from each screen to the lower tray.
		var x := .404 * s
		p.hose([Vector3(.372 * s, 1.067, .095), Vector3(x, 1.067, .095),
			Vector3(.426 * s, 1.044, .095), Vector3(.426 * s, .627, .095),
			Vector3(x, .603, .095), Vector3(.37 * s, .603, .095)], .011, F.OXIDE)
		for y: float in [.683, .878]:
			p.pin(Vector3(.426 * s, y, .095), Y * .047, .017, BLACK)
			bar(Vector3(x, y, .096), Vector3(.055, .026, .039), STEEL)
	p.plate(Vector3(0., .741, .194), Vector3(.802, .035, .210), STEEL)
	bar(Vector3(0., .740, .299), Vector3(.766, .015, .005), BLACK)
	for x: float in [-.385, 0., .385]:
		p.plate(Vector3(x, .833, .156), Vector3(.027, .171, .138), F.JADE)
		_bolt(Vector3(x, .821, .227))
	for x: float in [-COLUMN_X, COLUMN_X]:
		# Card tunnel and raised cheeks enclose the full insertion stroke.
		for s: float in [-1., 1.]:
			bar(Vector3(x + .117 * s, .829, .147), Vector3(.025, .138, .081), BLACK)
			p.plate(Vector3(x + .143 * s, .815, .219), Vector3(.036, .111, .158), SHELL)
			bar(Vector3(x + .143 * s, .816, .298), Vector3(.016, .066, .005), F.OXIDE)
		bar(Vector3(x, .777, .146), Vector3(.212, .034, .08), BLACK)
		bar(Vector3(x, .897, .146), Vector3(.212, .044, .08), BLACK)


# Embossed computer and antenna emblems on the two real hand contacts.
func _pad(x: float) -> void:
	var at := TOUCH + X * x
	p.plate(at - Z * .047, Vector3(.354, .079, .075), BLACK)
	p.plate(at - Z * .009, Vector3(.331, .061, .014), F.JADE if x < 0. else F.SLATE)
	legend(at + X * .026, "COMPUTER" if x < 0. else "RADIO", .032, MILK)
	var glyph := at - X * .11
	if x < 0.:
		bar(glyph, Vector3(.049, .035, .002), F.ICE)
		bar(glyph + Z * .002, Vector3(.04, .026, .002), DARK)
		bar(glyph + Vector3(0., -.022, .001), Vector3(.026, .004, .002), F.ICE)
	else:
		p.pin(glyph, Z * .004, .006, F.HONEY)
		for s: float in [-1., 1.]:
			for i in 2:
				var r := .014 + i * .008
				for j in 5:
					var tilt := Basis(Z, (j - 2) * .36 * s)
					bar(glyph + tilt * X * (s * r), Vector3(.003, r * .4, .002), F.HONEY, tilt)


static func _segment(row: int, cell: int) -> Vector3:
	return Vector3(-COLUMN_X + .043 + (cell - 1.5) * .045, 1.107 - row * .034, GLASS.z + .004)


static func _switch(i: int) -> Vector3:
	return Vector3(COLUMN_X - .108 + i * .145, 1.044, GLASS.z + .004)


static func switch_pose(i: int, enabled: bool) -> Transform3D:
	var size := Vector3(.72, 1. if enabled else .3, 1.)
	return Transform3D(Basis.from_scale(size), _switch(i))


func frame(parent: Node3D) -> void:
	_rack()
	p.plate(Vector3(0., .944, .163), Vector3(.8, .073, .142), STEEL)
	p.plate(Vector3(0., 1.108, .118), Vector3(.818, .271, .077), SHELL)
	p.plate(Vector3(0., 1.231, .137), Vector3(.842, .033, .168), F.SLATE)
	bar(Vector3(0., 1.23, .221), Vector3(.775, .016, .004), F.OXIDE)
	for s: float in [-1., 1.]:
		for i in 3:
			bar(Vector3((.322 + i * .022) * s, 1.23, .224),
				Vector3(.011, .017, .002), MILK, Basis(Z, -.4))
		var x := s * COLUMN_X
		var mid := GLASS + X * x
		p.plate(mid - Z * .013, Vector3(.356, .222, .013), BLACK)
		p.plate(mid - Z * .007, Vector3(.343, .212, .008), BRONZE)
		p.plate(mid - Z * .003, Vector3(.335, .204, .006), DARK)
		for y: float in [1.025, 1.193]:
			_bolt(Vector3(.385 * s, y, .159), .009)
		_pad(x)
	for i in 3:
		var at := _segment(i, 0)
		legend(Vector3(-COLUMN_X - .095, at.y, GLASS.z + .002), ["SYS", "ENG", "WEP"][i], .025)
		for j in 4:
			bar(_segment(i, j) - Z * .003, Vector3(.042, .024, .003), F.SLATE)
	for i in 2:
		var at := _switch(i)
		legend(at + Vector3(.058, 0., -.002), "SNS" if i == 0 else "COM", .028)
		bar(at - Z * .003, Vector3(.035, .028, .003), F.SLATE)
	p.flush(parent, "BridgeDesk")


func readout(parent: Node3D, x: float, y: float) -> Label3D:
	var line := Label3D.new()
	line.position = Vector3(x, y, GLASS.z + .004)
	line.font_size = 48
	line.pixel_size = .00081
	line.outline_size = 0
	line.double_sided = false
	line.layers = F.CABIN_LAYER
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(line)
	return line


func cells(parent: Node3D) -> MultiMesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lens := BoxMesh.new()
	lens.size = Vector3(.036, .019, .004)
	lens.material = material
	var strip := MultiMesh.new()
	strip.transform_format = MultiMesh.TRANSFORM_3D
	strip.use_colors = true
	strip.mesh = lens
	strip.instance_count = 14
	for i in 3:
		for j in 4:
			strip.set_instance_transform(4 * i + j, Transform3D(Basis.IDENTITY, _segment(i, j)))
	for i in 2:
		strip.set_instance_transform(12 + i, switch_pose(i, false))
	var window := MultiMeshInstance3D.new()
	window.name = "Feeds"
	window.layers = F.CABIN_LAYER
	window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	window.multimesh = strip
	parent.add_child(window)
	return strip
