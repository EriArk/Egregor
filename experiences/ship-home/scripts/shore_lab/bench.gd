# SPDX-License-Identifier: GPL-3.0-or-later
extends "rig.gd"
## Fenlo's optical bench. Object space is centred on the footprint, +Z out.
## The two pieces use the same cut. Only the bolted one has a continuous vein.
const LOOSE := Vector3(-.475, 1.066, .092)
const LAMP := Vector3(.475, 1.066, .092)
const LIGHT := Vector3(0, 1.754, .205)
const TRAY := Vector3(0, .809, .482)
const SLIT := Vector3(0, 1.157, -.359)
const SHIFT := Vector3(.011, 0, 0)
const HALF := Vector2(.118, .176)
const TRAY_HALF := Vector2(.274, .155)
const GOLDEN := Color("ffb85d")
const BLUE := Color("2d5598")
const SLEEVE := Color("d2e7e2")
const CORE := Color("7ee6ee")
const HOLDER := Vector3(0, 0, -.058)
const STAND := Vector3(0, 0, 1.60)
const ITEMS := ["loose", "lamp", "light", "tray", "distortion"]
var lead := PackedVector3Array([
	LAMP + Vector3(.105, .018, -.053), Vector3(.777, 1.084, .039),
	Vector3(.777, 1.483, .039), Vector3(.558, 1.704, .039),
	Vector3(.196, 1.704, .039), Vector3(.114, 1.760, .039)])
var spot: SpotLight3D
var _lit_for := 0.
var _lit_id := ""
var _trace := 0.
var _taken := false
var _in_tray := false
var _scan_progress := 0.
var _pickup := 0.
var _press := 0.
var _receive := 0.
var _receipt := ""


func _init(site: Transform3D, layer: int, swatch: Array) -> void:
	super("fenlo", site, layer, swatch)


func build() -> void:
	_cabinet()
	_luminaire()
	_reference()
	_socket(LOOSE, false)
	_socket(LAMP, true)
	_glass(LAMP + HOLDER, true)
	begin_part()
	_glass(Vector3.ZERO, false)
	end_part("loose", LOOSE + HOLDER, true)
	_receptacle()
	_indicators()
	corners("reticle", LOOSE, HALF + Vector2(.041, .03), INLAY)
	corners("slit", SLIT + Vector3.BACK * .02, Vector2(.079, .161), IVORY)


func _cabinet() -> void:
	# Set-back toe board, dovetailed drawers, rounded porcelain worktop.
	pad(Vector3(0, .066, -.028), Vector3(1.66, .132, 1.115), .112, INK, METAL)
	pad(Vector3(0, .382, -.028), Vector3(1.746, .548, 1.195), .084, BEAM)
	pad(Vector3(0, .655, .008), Vector3(1.836, .109, 1.305), .082, CU, METAL)
	pad(Vector3(0, .721, .013), Vector3(1.926, .075, 1.413), .113, SLEEVE, TILE)
	pad(Vector3(0, .761, .010), Vector3(1.851, .012, 1.345), .09, BLUE, ENAMEL)
	solid(Vector3(0, .38, .01), Vector3(1.888, .76, 1.382))
	for side: float in SIDES:
		for h: float in [.242, .482]:
			var p := Vector3(side * .414, h, .583)
			box(p, Vector3(.749, .213, .066), OAK)
			box(p + Vector3.BACK * .035, Vector3(.703, .17, .012), paint, ENAMEL)
			for s: float in SIDES:
				var end := p + Vector3.RIGHT * s * .138
				rod(end, end + Vector3.BACK * .093, .021, GOLD)
			rod(p + Vector3(-.151, 0, .088), p + Vector3(.151, 0, .088), .018, GOLD)
			var rail := Vector3(side * .858, h, .476)
			box(rail, Vector3(.067, .227, .084), CU, METAL)
		for i in 5:
			var p := Vector3(.877 * side, .48, -.36 + i * .133)
			box(p, Vector3(.015, .151, .037), SHADE, METAL)
		# Graduated ruler running under the two holders.
		var zero := Vector3(side * .49, .77, .299)
		box(zero, Vector3(.664, .007, .022), GOLD, METAL)
		for j in 13:
			var length := .063 if j % 3 == 0 else .033
			box(zero + Vector3((j-6) * .053, 0, -length * .5), Vector3(.009, .008, length), IVORY, ENAMEL)


func _luminaire() -> void:
	var foot := Vector3(0, .784, -.581)
	drum(foot, .114, .067, PLATE)
	rod(foot, foot + Vector3.UP * 1.169, .054, CU, METAL, .04)
	solid(foot + Vector3.UP * .586, Vector3(.112, 1.17, .112))
	var crown := foot + Vector3.UP * 1.123
	var bearing_at := crown + Vector3.BACK * .586
	for sign_x: float in SIDES:
		var offset := Vector3.RIGHT * sign_x * .061
		beam(crown + offset, bearing_at + offset, .049, .035, GOLD, METAL, Vector3.RIGHT)
		beam(crown + offset + Vector3.DOWN * .267, bearing_at + offset, .027, .032, CU, METAL, Vector3.RIGHT)
	rod(crown - Vector3.RIGHT * .098, crown + Vector3.RIGHT * .098, .081, PLATE)
	drum(bearing_at, .099, .127, BLUE, ENAMEL)
	drum(bearing_at - Vector3.UP * .133, .24, .175, paint, ENAMEL, .095, 16)
	drum(bearing_at - Vector3.UP * .193, .239, .023, GOLD, METAL, -1., 16)
	drum(bearing_at - Vector3.UP * .224, .209, .042, BONE, LIT, .214, 16)
	hoop(bearing_at - Vector3.UP * .249, Vector3.UP, .178, .017, .016, GOLD)
	for j in 8:
		var axis := Vector3.BACK.rotated(Vector3.UP, TAU * j / 8.)
		rod(bearing_at - Vector3.UP * .066 + axis * .113,
			bearing_at - Vector3.UP * .205 + axis * .234, .008, GOLD, METAL, -1., 5)
	# Two stationary reading beams. The narrow return on the right alone
	# carries a travelling pulse from the source into the lamp.
	for target: Vector3 in [LAMP, LOOSE]:
		var ray := bearing_at + Vector3(target.x * .28, -.247, .013)
		var top := target + Vector3(0, HALF.y + .021, -.058)
		rod(ray, top, .006, IVORY, LIT, .011, 5)
		rod(ray + Vector3.FORWARD * .033, top + Vector3.FORWARD * .048, .004, GLINT, LIT, .005, 5)
		if target == LOOSE:
			begin_part()
			var recess := Vector3(LOOSE.x, .879, .034)
			rod(top, recess, .011, IVORY, LIT, .005, 5)
			hoop(recess, Vector3.UP, .067, .012, .009, GOLDEN, LIT, 12)
			end_part("return_beam")
	wire(lead, .023, CU)
	for i in range(1, lead.size()-1):
		drum(lead[i], .036, .062, GOLD, METAL, -1., 6)
	rod(lead[1], Vector3(.777, .766, .039), .025, PLATE)
	spot = SpotLight3D.new()
	spot.name = "BenchLight"
	spot.position = bearing_at - Vector3.UP * .255
	spot.rotation.x = -PI * .5
	spot.spot_range = 1.34
	spot.spot_angle = 47.
	spot.light_color = Color("fff0c9")
	spot.light_energy = .58
	spot.shadow_enabled = false
	spot.visible = false
	root.add_child(spot)


func _reference() -> void:
	# Thin fixed glass. White rulings stay put during both measurements.
	var back := SLIT + Vector3.FORWARD * .037
	box(back, Vector3(.21, .386, .059), INK, METAL)
	beam(back, back + Vector3.FORWARD * .19, .119, .062, CU, METAL, Vector3.RIGHT)
	for side: float in SIDES:
		box(back + Vector3(side * .109, 0, .009), Vector3(.016, .39, .068), GOLD, METAL)
		for j in 11:
			var major := j % 5 == 0
			box(SLIT + Vector3(side * .077, .025 * (j-5), -.004),
				Vector3(.05 if major else .026, .005, .009), SLEEVE, ENAMEL)
		box(SLIT + Vector3(0, side * .167, 0), Vector3(.087, .016, .021), GOLD, METAL)
	box(SLIT, Vector3(.056, .282, .012), CORE, GLASS)
	box(SLIT + Vector3.BACK * .008, Vector3(.005, .274, .005), IVORY, LIT)
	# Upper and lower edges coincide. The centre splits by SHIFT metres.
	begin_part()
	var raised := SLIT + Vector3.BACK * .013
	wire(PackedVector3Array([raised + Vector3.UP * .131, raised + SHIFT,
		raised - Vector3.UP * .131]), .004, INLAY, LIT)
	# Optical lever is 5:1 so the small deflection also reads on a handheld.
	rod(raised + SHIFT, raised + SHIFT * 5., .008, GOLDEN, LIT)
	rod(raised + SHIFT * 5. + Vector3.DOWN * .028, raised + SHIFT * 5. + Vector3.UP * .028, .006, GOLDEN, LIT)
	end_part("split")
	bearing(SLIT + Vector3(0, -.287, -.028), Vector3.BACK, .085, accent)
	rod(SLIT + Vector3(0, -.287, -.161), SLIT + Vector3(0, -.287, -.008), .058, PLATE)


func _socket(at: Vector3, sealed: bool) -> void:
	var seat := Vector3(at.x, .789, at.z + HOLDER.z)
	drum(seat, .214, .044, PLATE, METAL, .198, 12)
	bearing(seat + Vector3.UP * .027, Vector3.UP, .194, GOLDEN if not sealed else accent)
	drum(seat + Vector3.UP * .047, .14, .054, SHADE, ENAMEL, .123, 12)
	for side: float in SIDES:
		var toe := seat + Vector3(.127 * side, .053, 0)
		var tip := toe + Vector3(.034 * side, .132 if not sealed else .261, 0)
		beam(toe, tip, .03, .057, GOLD, METAL)
		rod(tip + Vector3.FORWARD * .046, tip + Vector3.BACK * .063, .034, CU)
		beam(tip, tip - Vector3.RIGHT * side * .056, .042, .066, INK, METAL)
		if sealed:
			rod(tip + Vector3.BACK * .059, tip + Vector3.BACK * .081, .016, IVORY, METAL, -1., 6)
		else:
			# Raised ears stay by the keyed recess when the piece is lifted.
			rod(toe, toe - Vector3.RIGHT * side * .052 + Vector3.UP * .067, .033, GOLD)
	if sealed:
		hoop(seat + Vector3.UP * .173, Vector3.UP, .151, .023, .042, GOLD, METAL, 12)
	else:
		begin_part()
		pad(seat + Vector3.UP * .079, Vector3(.18, .016, .089), .025, SHADE, CLOTH)
		for side: float in SIDES:
			rod(seat + Vector3(.051 * side, .022, 0), seat + Vector3(.051 * side, .078, 0), .018, GOLD)
		end_part("ejector", Vector3.ZERO, true)


func _glass(p: Vector3, sealed: bool) -> void:
	var tone := Color("39bad2") if sealed else Color("75d9cc")
	var edge := [Vector2(-.6, -1), Vector2(.6, -1), Vector2(1, -.6), Vector2(1, .6),
		Vector2(.6, 1), Vector2(-.6, 1), Vector2(-1, .6), Vector2(-1, -.6)]
	var front := p + Vector3.BACK * .058
	var rear := p + Vector3.FORWARD * .058
	for i in 8:
		var a := Vector3(edge[i].x * HALF.x, edge[i].y * HALF.y, 0)
		var b := Vector3(edge[(i+1)%8].x * HALF.x, edge[(i+1)%8].y * HALF.y, 0)
		var bevel := tone.lightened(.37) if i % 3 == 0 else tone.darkened(.18)
		face(front, front + a, front + b, front + b, tone, GLASS)
		face(rear, rear + b, rear + a, rear + a, tone.darkened(.26), GLASS)
		face(front + a, p + a * 1.13, p + b * 1.13, front + b, bevel, GLASS)
		face(p + a * 1.13, rear + a, rear + b, p + b * 1.13, accent, GLASS)
	# Same cut, different inclusions: a live branching vein versus trapped flecks.
	var vein := front + Vector3.BACK * .007
	if sealed:
		wire(PackedVector3Array([vein + Vector3(-.029, -.153, 0), vein + Vector3(.028, -.035, 0),
			vein + Vector3(-.024, .019, 0), vein + Vector3(.023, .155, 0)]), .009, INLAY, LIT)
		wire(PackedVector3Array([vein + Vector3(-.082, .097, 0), vein + Vector3(-.024, .019, 0),
			vein + Vector3(.104, .019, 0)]), .006, SLEEVE, LIT)
	else:
		for fleck: Vector2 in [Vector2(-.056, .061), Vector2(.032, -.079), Vector2(.057, .019)]:
			var c := vein + Vector3(fleck.x, fleck.y, 0)
			petal(c - Vector3.UP * .026, c + Vector3.UP * .033, Vector3.RIGHT * .015, Vector3.BACK * .008, IVORY)
	beam(vein + Vector3(-.076, -.076, 0), vein + Vector3(-.076, .024, 0), .008, .006, SLEEVE, GLASS)


func _receptacle() -> void:
	pad(TRAY + Vector3.DOWN * .019, Vector3(.629, .044, .404), .055, CU, METAL)
	pad(TRAY, Vector3(.568, .014, .349), .048, SHADE, CLOTH)
	for side: float in SIDES:
		box(TRAY + Vector3(.29 * side, .019, 0), Vector3(.034, .055, .316), GOLD, METAL)
		box(TRAY + Vector3(0, .009, side * .182), Vector3(.515, .031, .022), GOLD, METAL)
		box(TRAY + Vector3(.152 * side, .011, 0), Vector3(.064, .015, .24), BEAM, CLOTH)
	# Rubber stamp on the latched side, and a small receiver with paper feed.
	begin_part()
	var tag := LAMP + Vector3(.081, .079, .036)
	rod(tag - Vector3.BACK * .024, tag, .083, RED, ENAMEL, .093, 8)
	hoop(tag + Vector3.BACK * .003, Vector3.BACK, .074, .009, .011, IVORY, LIT, 8)
	hoop(tag + Vector3.BACK * .008, Vector3.BACK, .042, .014, .009, IVORY, LIT, 4)
	beam(tag + Vector3(0, -.044, .007), tag + Vector3(0, -.13, .007), .021, .013, BONE, ENAMEL)
	end_part("stamp")
	var outbox := TRAY + Vector3(.507, -.012, .013)
	pad(outbox, Vector3(.309, .077, .306), .042, INK, METAL)
	pad(outbox + Vector3.UP * .041, Vector3(.267, .016, .253), .043, accent, ENAMEL)
	box(outbox + Vector3(0, .051, -.027), Vector3(.19, .015, .043), SHADE, METAL)
	begin_part()
	var ticket := outbox + Vector3(0, .139, -.027)
	box(ticket, Vector3(.16, .176, .012), BONE, CLOTH)
	for i in 4:
		box(ticket + Vector3(-.01, .052 - .027 * i, .009), Vector3(.111 if i != 2 else .073, .011, .007), BLUE, ENAMEL)
	end_part("receipt")
	begin_part()
	for j in 7:
		var p := TRAY + Vector3((j-3) * .049, .027, 0)
		var h := .045 + .086 * absf(sin(j * 1.5))
		rod(p - Vector3.BACK * h, p + Vector3.BACK * h, .009, INLAY, LIT)
	end_part("record")


func _indicators() -> void:
	begin_part()
	var above := PackedVector3Array()
	for p: Vector3 in lead:
		above.append(p + Vector3.BACK * .027)
	wire(above, .011, INLAY, LIT)
	hoop(Vector3(0, 1.652, .005), Vector3.UP, .209, .018, .018, INLAY, LIT)
	end_part("feed")
	begin_part()
	drum(Vector3.ZERO, .038, .061, IVORY, LIT, .022, 6)
	end_part("runner", lead[0])
	begin_part()
	rod(Vector3(-.14, 0, 0), Vector3(.14, 0, 0), .006, BONE, LIT)
	end_part("sweep", LOOSE)
	for id: String in ["loose", "lamp"]:
		begin_part()
		var p := LOOSE if id == "loose" else LAMP
		hoop(Vector3(p.x, .854, .034), Vector3.UP, .188, .013, .008,
			GOLDEN if id == "loose" else INLAY, LIT, 16)
		end_part(id + "_read")
	begin_part()
	for s: float in SIDES:
		rod(TRAY + Vector3(s * .29, .05, -.135), TRAY + Vector3(s * .29, .05, .135), .009, INLAY, LIT)
	end_part("rails")


func targets() -> Array[Dictionary]:
	var t := root.transform
	var faces: Array[Dictionary] = [
		Sight.face("lamp", t, LAMP, HALF, Vector3.BACK, Sight.Shape.CUT),
		Sight.face("light", t, LIGHT, Vector2(.16, .079)),
		Sight.face("distortion", t, SLIT, Vector2(.028, .141), Vector3.BACK, Sight.Shape.BOX),
		Sight.face("tray", t, TRAY, TRAY_HALF, Vector3.UP, Sight.Shape.CUT)]
	if not _taken:
		faces.append(Sight.face("loose", t, LOOSE, HALF, Vector3.BACK, Sight.Shape.CUT))
	return faces


func arrange(events: Array, receipt: String, replay: bool, lifted: bool, animate_change := false) -> void:
	var taken := lifted if replay else "collect" in events
	if animate_change and taken and not _taken:
		_pickup = .31
	if animate_change and "mark" in events and not parts.stamp.visible:
		_press = .29
	if animate_change and not receipt.is_empty() and receipt != _receipt:
		_receive = .37
	if not animate_change:
		_pickup = 0.
		_press = 0.
		_receive = 0.
	_taken = taken
	_receipt = "" if replay else receipt
	parts.return_beam.visible = taken
	_in_tray = not replay and receipt == "sample_received"
	parts.loose.visible = not _taken or _in_tray
	if _in_tray:
		var tilt := Basis(Vector3.UP, PI * .5) * Basis(Vector3.RIGHT, -PI * .5)
		parts.loose.transform = Transform3D(tilt, TRAY + Vector3.UP * .079)
	else:
		parts.loose.transform = Transform3D(Basis.IDENTITY, LOOSE + HOLDER)
	parts.record.visible = not replay and receipt == "data_received"
	parts.receipt.visible = not replay and "handoff" in events
	parts.stamp.visible = "mark" in events
	parts.loose_read.visible = "scan" in events
	parts.lamp_read.visible = "source" in events
	if _taken and _lit_id == "loose":
		reset_focus()


func reset_focus() -> void:
	_lit_id = ""
	_lit_for = 0.
	_trace = 0.
	_scan_progress = 0.


func illuminate(id: String, seconds: float, resolved: bool, progress := 0.) -> void:
	_lit_id = id
	_lit_for = seconds
	_scan_progress = progress
	if id == "distortion" and resolved:
		_trace = seconds


func animate(dt: float, near: bool, reduced: bool) -> void:
	advance(dt, reduced)
	_lit_for = maxf(0., _lit_for - dt)
	_trace = maxf(0., _trace - dt)
	if spot.visible != near:
		spot.visible = near
	var energy := .26 if reduced else .58
	if not is_equal_approx(spot.light_energy, energy):
		spot.light_energy = energy
	# Springs return and the die seats only after the shared transaction.
	# A restored tray and reduced motion both show the final position.
	_pickup = 0. if reduced else maxf(0., _pickup - dt)
	_press = 0. if reduced else maxf(0., _press - dt)
	_receive = 0. if reduced else maxf(0., _receive - dt)
	parts.ejector.position.y = .046 * sin(PI * _pickup / .31)
	parts.stamp.position.y = .181 * smoothstep(0., .29, _press)
	parts.stamp.position.z = .085 * smoothstep(0., .29, _press)
	parts.receipt.position.y = -.133 * smoothstep(0., .37, _receive)
	if _in_tray:
		parts.loose.position.y = TRAY.y + .079 + .21 * smoothstep(0., .37, _receive)
	var id := demonstration if demo_left > 0. else (_lit_id if _lit_for > 0. else "")
	var feed := id in ["lamp", "light"]
	parts.feed.visible = feed
	parts.runner.visible = feed and not reduced
	if parts.runner.visible:
		parts.runner.position = cursor(lead, fposmod(clock, 1.)) + Vector3.BACK * .039
	var glass := id == "lamp" or (id == "loose" and not _taken)
	parts.reticle.visible = glass
	var sweep := .5 + .49 * sin(demo_left * PI) if demo_left > 0. else _scan_progress
	parts.sweep.visible = glass and sweep > 0. and sweep < 1.
	if glass:
		var centre := LAMP if id == "lamp" else LOOSE
		parts.reticle.position = centre + Vector3.BACK * .037
		var level := 0. if reduced else lerpf(-.16, .16, sweep)
		parts.sweep.position = centre + Vector3(0, level, .028)
	parts.slit.visible = id == "distortion"
	parts.split.visible = _trace > 0.
	parts.rails.visible = id == "tray"
