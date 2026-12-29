# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/c6/hold_parts.gd"
## Twin process bays on a single C6 casting. +Z faces the operator.
## All dimensions include the guides, moving stock and socket travel.
const WIDTH := .810
const HEIGHT := 1.260
const DEPTH := .336
const CENTRE := .190
const PAD := Vector3(0., .963, .323)
const MOUTH := Vector3(0., .805, .213)
const TILT := -.64
const SCALE := .73
const DRUM := Vector3(-CENTRE, 1.103, .232)
const SLIDE := Vector3(CENTRE, 0., .213)
const TRAVEL := .098
const DARK := Color("102029")
const COPPER := Color("c77a4c")


func _init(art: ShipInterior) -> void:
	super(art)


# The foot and side jambs are continuous. Neither the motor nor a board
# moving over the lower sill can project past the two rubber rub strips.
func casing(parent: Node3D) -> void:
	_plinth(.397, .303)
	p.plate(Vector3(0., .67, .044), Vector3(.777, 1.128, .079), F.SLATE)
	p.plate(Vector3(0., 1.231, .158), Vector3(.795, .056, .302), SHELL)
	p.plate(Vector3(0., .961, .194), Vector3(.765, .084, .223), F.JADE)
	p.plate(Vector3(0., .679, .193), Vector3(.773, .051, .236), STEEL)
	p.plate(Vector3(0., .939, .185), Vector3(.026, .539, .239), BLACK)
	for s: float in [-1., 1.]:
		var x := .381 * s
		p.plate(Vector3(x, .63, .149), Vector3(.046, 1.256, .29), BLACK)
		p.plate(Vector3(x, .638, .302), Vector3(.042, 1.184, .040), SHELL)
		for y: float in [.153, .615, 1.151]:
			_bolt(Vector3(x, y, .323), .009)
		bar(Vector3(x, .882, .324), Vector3(.012, .39, .005), F.OXIDE)
		# Each side can be identified when its live line reads OFFLINE.
		var centre := X * CENTRE * s
		var brow := centre + Vector3(0., 1.231, .31)
		legend(brow, "REF" if s < 0. else "FAB", .046, BLACK)
		for edge: float in [-1., 1.]:
			for i in 3:
				bar(brow + X * (edge * (.084 + i * .024)),
					Vector3(.013, .037, .004), F.OXIDE if s < 0. else F.JADE, Basis(Z, -.38))
		p.plate(centre + Vector3(0., PAD.y, .308), Vector3(.331, .067, .020), BLACK)
		bar(centre + Vector3(0., PAD.y, .319), Vector3(.313, .053, .004), DARK)
		# Recessed wedge. The PCB retracts between the shoulders, with
		# its visible cap and LED still above the near edge of the sill.
		for edge: float in [-1., 1.]:
			var side := centre + X * (.148 * edge)
			p.plate(side + Vector3(0., .809, .172), Vector3(.026, .217, .174), F.JADE)
			bar(side + Vector3(0., .812, .26), Vector3(.012, .102, .006), STEEL)
		p.plate(centre + MOUTH + Vector3(0., -.022, -.031),
			Vector3(.281, .111, .051), BLACK, Basis(X, TILT))
		# A real guard under each card, joined to the return sill.
		_handle(centre + Vector3(0., .691, .276), .141, .045, .011, BRONZE)
	_base()
	_bearing()
	_bed()
	p.flush(parent, "PressureCase")


# Left: jacket around the return pump and its two crimped pipes. Right:
# louvred inverter cover with a captive conduit crossing the centre web.
func _base() -> void:
	p.plate(Vector3(0., .395, .143), Vector3(.748, .519, .166), F.JADE)
	var port := Vector3(-CENTRE, .351, .223)
	p.pin(port, Z * .058, .143, BLACK, 24)
	p.pin(port + Z * .03, Z * .028, .128, STEEL, 24)
	p.pin(port + Z * .045, Z * .018, .114, F.SLATE, 24)
	for i in 3:
		var hoop: Array[Vector3] = []
		for j in 21:
			var angle := PI * .5 + TAU * j / 20.
			hoop.append(port + Z * .06 + (X * cos(angle) + Y * sin(angle)) * (.061 + .018 * i))
		p.hose(hoop, .008, COPPER)
	p.pin(port + Z * .068, Z * .033, .051, BLACK, 12)
	p.pin(port + Z * .089, Z * .018, .036, BRONZE, 6)
	for s: float in [-1., 1.]:
		bar(port + Vector3(0., s * .085, .071), Vector3(.024, .073, .012), STEEL)
		var start := port + Vector3(.065 * s, .105, .026)
		p.pin(start + Y * .114, Y * .201, .014, COPPER if s > 0. else BLACK)
		for y: float in [.044, .177]:
			p.pin(start + Y * y, Y * .03, .023, STEEL, 10)
	var cover := Vector3(CENTRE, .387, .228)
	p.plate(cover, Vector3(.293, .438, .060), SHELL)
	p.plate(cover + Z * .03, Vector3(.237, .311, .018), BLACK)
	for i in 8:
		bar(cover + Vector3(0., (i - 3.5) * .036, .049),
			Vector3(.216, .012, .043), STEEL, Basis(X, .39))
	for y: float in [-.181, .181]:
		for s: float in [-1., 1.]:
			_bolt(cover + Vector3(.112 * s, y, .031), .007)
	p.hose([Vector3(-.12, .60, .253), Vector3(-.06, .60, .253),
		Vector3(-.024, .564, .253), Vector3(-.024, .244, .253),
		Vector3(.012, .208, .253), Vector3(.047, .208, .253)], .014, BLACK)
	for y: float in [.278, .531]:
		bar(Vector3(-.024, y, .254), Vector3(.044, .024, .039), BRONZE)


func _bearing() -> void:
	# Fixed outer race, ribs and feed; only the inner disc turns.
	p.pin(DRUM - Z * .081, Z * .150, .100, BLACK, 24)
	p.pin(DRUM - Z * .013, Z * .022, .097, STEEL, 24)
	p.pin(DRUM - Z * .002, Z * .011, .086, DARK, 24)
	for s: float in [-1., 1.]:
		var inlet := DRUM + Vector3(.127 * s, 0., -.055)
		p.pin(inlet, Y * .199, .016, COPPER if s < 0. else STEEL)
		for y: float in [-.062, .062]:
			p.pin(inlet + Y * y, Y * .025, .022, BRONZE, 8)
		bar(inlet - X * (.016 * s), Vector3(.062, .036, .044), F.SLATE)


func rotor(parent: Node3D) -> MeshInstance3D:
	p.pin(Z * .014, Z * .016, .080, F.JADE, 20)
	for i in 6:
		var tilt := Basis(Z, i * TAU / 6.)
		bar(tilt * Vector3(.008, .052, .026), Vector3(.023, .043, .011),
			F.HONEY if i == 0 else SHELL, tilt * Basis(Z, -.34))
	p.pin(Z * .031, Z * .032, .031, BRONZE, 10)
	p.pin(Z * .049, Z * .009, .019, BLACK, 6)
	p.flush(parent, "Centrifuge")
	return parent.get_node("Centrifuge") as MeshInstance3D


func _bed() -> void:
	# The nozzle travels on polished rails with fixed end bearings.
	for y: float in [1.114, 1.158]:
		p.pin(Vector3(CENTRE, y, .151), X * .330, .009, STEEL, 10)
	for s: float in [-1., 1.]:
		p.plate(SLIDE + Vector3(.153 * s, 1.134, -.068),
			Vector3(.022, .126, .113), F.JADE)
	p.plate(SLIDE + Y * 1.009, Vector3(.303, .016, .150), STEEL)
	for i in 11:
		bar(SLIDE + Vector3(.025 * (i - 5), 1.018, 0.), Vector3(.014, .002, .136), BLACK)


# Studio.animate drives the *original* travel in metres (±.38 scan,
# ±.26 deposition). Only the feed screw reduces it. Counter-scale the
# head itself so no slide part gets narrower and sound tracks the nozzle.
func carriage(printer: Node3D) -> Node3D:
	var screw := Node3D.new()
	screw.name = "LeadScrew"
	screw.scale.x = TRAVEL / .38
	printer.add_child(screw)
	var head := Node3D.new()
	head.name = "Carriage"
	head.scale = Vector3(.38 / TRAVEL, .80, 1.)
	screw.add_child(head)
	p.plate(Y * 1.42, Vector3(.077, .093, .076), SHELL)
	bar(Vector3(0., 1.42, -.043), Vector3(.055, .070, .022), STEEL)
	for y: float in [1.3925, 1.4475]:
		p.pin(Vector3(0., y, -.062), X * .074, .016, BRONZE, 10)
	p.plate(Vector3(0., 1.42, .039), Vector3(.059, .061, .016), F.JADE)
	bar(Vector3(0., 1.42, .048), Vector3(.039, .008, .004), MILK)
	p.pin(Y * 1.362, Y * .031, .026, BLACK, 12)
	p.pin(Y * 1.345, Y * .026, .011, BRONZE)
	p.flush(head, "Nozzle")
	var beam := p.art.cylinder(head, Y * 1.303, .0035, .059, F.ICE)
	beam.name = "ScanBeam"
	beam.material_override = p.art.material(F.ICE, true)
	beam.layers = F.CABIN_LAYER
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.hide()
	return head


func display(parent: Node3D, at: Vector3) -> Label3D:
	var holder := Marker3D.new()
	holder.name = "Display"
	holder.position = at
	parent.add_child(holder)
	var line := Label3D.new()
	line.name = "Job"
	line.font_size = 32
	line.pixel_size = .00126
	line.outline_size = 0
	line.double_sided = false
	line.layers = F.CABIN_LAYER
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(line)
	return line
