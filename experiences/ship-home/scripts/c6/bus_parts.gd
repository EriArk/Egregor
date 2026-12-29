# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/c6/hold_parts.gd"
## Bison C6 switchgear. The punched face is Z=0, above the lower tread.
## Only moving, independently lit or removable parts leave the static batch.
const Plant := preload("../ship_plant.gd")
const A := preload("../ship_avionics.gd")
const D := preload("decks.gd")
const COLUMNS := {
	Plant.PORT: -.562, Plant.SHIELD: -.298, Plant.BUS: 0.,
	Plant.SHIFT: .298, Plant.STARBOARD: .562,
}
const TITLES := ["PORT", "STBD", "MAIN BUS", "SHIELD", "SHIFT"]
const KEYS := ["DRV", "SHD", "SNS", "COM", "FSD", "EMT"]
const ORIGIN := Vector3(0., D.LOWER, -4.42)
const HUB := Vector3(0., 1.109, .031)
const MOUTH := Vector3(0., .795, .004)
const SCALE := .585
const DARK := Color("0c1d26")
const VIOLET := Color("bbaaff")
const PIP := [F.ICE, F.HONEY, MILK]
const KITS := ["inductor", "capacitor", "regulator", "radiator"]


func _init(art: ShipInterior) -> void:
	super(art)


func _mounts() -> void:
	# The nose slopes away from the tread. Seat four isolators squarely on
	# the crowns of the actual two raised rails in Lining._bulkhead.
	var foot := Vector3(0., D.Lining.SILL, -5.05) - ORIGIN
	var head := Vector3(0., D.UPPER - D.DEPTH, D.CAB_NOSE) - ORIGIN
	var normal := Z.slide(foot.direction_to(head)).normalized()
	for s: float in [-1., 1.]:
		for t: float in [.12, .88]:
			var a := foot.lerp(head, t) + X * (.565 * s) + normal * .048
			var run := normal * ((-.410 - a.z) / normal.z)
			p.pin(a + run * .5, run, .034, STEEL)
			p.pin(a + normal * .018, normal * .036, .048, BLACK)
			p.pin(a + run - normal * .021, normal * .042, .05, BRONZE, 8)
	# Short foot under the pressure box clears the bevel at floor level.
	p.plate(Vector3(0., .182, -.006), Vector3(1.398, .364, .078), F.SLATE)
	p.plate(Vector3(0., .046, -.004), Vector3(1.422, .092, .088), BLACK)
	for s: float in [-1., 1.]:
		hatch(Vector3(s * .393, .219, .025), .55, .202)
	p.plate(Vector3(0., .909, -.254), Vector3(1.412, 1.114, .332), F.JADE)
	p.plate(Vector3(0., .54, -.034), Vector3(1.41, .382, .108), BLACK)
	p.plate(Vector3(0., 1.364, -.039), Vector3(1.41, .202, .105), SHELL)
	for s: float in [-1., 1.]:
		p.plate(Vector3(s * .7, .911, -.063), Vector3(.04, 1.111, .188), STEEL)
		for y: float in [.392, .696, 1.421]:
			_bolt(Vector3(s * .7, y, .031), .009)


static func _kit(i: int) -> Vector3:
	return Vector3(-.295 if i < 2 else .295, .463 - .062 * (i % 2), .022)


func _trunk() -> void:
	# A common copper return, branch lugs under every socket, and a pair
	# of insulated risers. The comb below it is the three-way pip meter.
	for y: float in [.663, .695]:
		bar(Vector3(0., y, .026), Vector3(1.325, .013, .015), BRONZE)
	for x: float in COLUMNS.values():
		bar(Vector3(x, .704, .032), Vector3(.019, .092, .009), STEEL)
		p.pin(Vector3(x, .68, .037), Z * .012, .015, F.OXIDE, 6)
	for i in A.BUSES.size():
		var at := Vector3((i - 1) * .438, .581, .021)
		p.plate(at, Vector3(.41, .09, .02), F.SLATE)
		legend(at + Vector3(-.125, 0., .012), A.BUSES[i], .043)
		for j in 4:
			bar(at + X * (j * .06 - .026) + Z * .011, Vector3(.054, .05, .004), DARK)
	for s: float in [-1., 1.]:
		var x := s * .655
		p.hose([Vector3(x, .663, .026), Vector3(x, .545, .026),
			Vector3(x - s * .026, .513, .026), Vector3(x - s * .052, .513, .026)],
			.008, F.OXIDE)
		for i in 3:
			bar(Vector3(s * (.614 - i * .051), 1.416, .016), Vector3(.027, .053, .006),
				F.OXIDE, Basis(Z, -.38 * s))
	p.plate(Vector3(0., 1.417, .012), Vector3(.893, .082, .018), F.JADE)
	legend(Vector3(0., 1.417, .023), "C6   /   POWER", .061)
	legend(Vector3(0., .441, .022), "HP   /   INTEGRITY", .031, F.WARM)
	legend(Vector3(0., .397, .022), "OUT   /   THRUST", .031, MILK)
	for i in KITS.size():
		var at := _kit(i)
		p.plate(at, Vector3(.221, .052, .014), F.SLATE)
		legend(at + Vector3(.016, 0., .009), Yard.FITTINGS[KITS[i]].label, .030)
		bar(at - X * .084 + Z * .008, Vector3(.026, .032, .006), DARK)


func _bay(id: String) -> void:
	var x: float = COLUMNS[id]
	var width := .316 if id == Plant.BUS else .246
	var at := X * x
	p.plate(at + Vector3(0., 1.11, -.092), Vector3(width, .437, .009), BLACK)
	p.plate(at + Vector3(0., 1.317, .013), Vector3(width, .079, .022), F.SLATE)
	legend(at + Vector3(0., 1.317, .026), TITLES[Plant.PARTS.find(id)], .041)
	p.plate(at + Vector3(0., .906, -.012), Vector3(width, .100, .068), SHELL)
	bar(at + Vector3(0., .906, .023), Vector3(width - .017, .084, .006), DARK)
	# Leave a full-depth card pocket between the two jambs. The shared
	# throat, pull and Circuit are fitted later, at their actual scale.
	for side: float in [-1., 1.]:
		var post := at + X * side * .113
		bar(post + Vector3(0., .794, -.039), Vector3(.016, .128, .101), F.JADE)
		bar(post + Vector3(0., .795, .017), Vector3(.012, .076, .025), BRONZE)
		bar(at + Vector3(0., .795 + side * .048, -.04), Vector3(.212, .025, .084), BLACK)
	bar(at + Vector3(0., .739, .058), Vector3(.235, .016, .113), STEEL)
	# A copper service contact, fixed in front of the rotating machine.
	p.pin(at + HUB - Z * .008, Z * .016, .021, BRONZE, 8)
	p.pin(at + HUB - Z * .001, Z * .003, .010, BLACK, 8)
	if id.ends_with("-drive"):
		var hub := at + HUB
		p.pin(hub - Z * .10, Z * .044, .102, BLACK, 24)
		p.pin(hub - Z * .067, Z * .029, .119, STEEL, 28)
		p.pin(hub - Z * .054, Z * .011, .108, DARK, 28)
		for i in 12:
			var turn := Basis(Z, i * TAU / 12.)
			bar(hub + turn * X * .102 - Z * .028, Vector3(.014, .041, .043),
				BRONZE if i % 3 == 0 else F.JADE, turn)
		bar(hub - Z * .019, Vector3(.214, .012, .006), STEEL)
		bar(at + Vector3(0., .437, .025), Vector3(.212, .148, .012), F.SLATE)
		bar(at + Vector3(0., 1.25, -.046), Vector3(.2, .034, .096), F.JADE)
		for side: float in [-1., 1.]:
			var edge := at + Vector3(side * .092, .432, .048)
			bar(edge, Vector3(.014, .105, .042), BLACK)
			p.pin(edge + Z * .008, X * .024, .008, BRONZE)
	elif id.ends_with("-core"):
		for side: float in [-1., 1.]:
			var end := at + Vector3(0., HUB.y + side * .126, -.039)
			p.pin(end, Y * .029, .069, STEEL, 16)
			bar(end + X * side * .087, Vector3(.026, .042, .085), BRONZE)
			bar(at + Vector3(side * .087, HUB.y, -.012), Vector3(.017, .236, .037), F.OXIDE)
		bar(at + HUB - Z * .009, Vector3(.19, .014, .006), STEEL)
	else:
		for i in KEYS.size():
			var key := _key(i)
			bar(key - Z * .056, Vector3(.081, .087, .044), DARK)
			bar(key + Vector3(0., .043, -.016), Vector3(.08, .010, .073), BLACK)
			p.pin(key, X * .076, .009, BRONZE)
			for side: float in [-1., 1.]:
				bar(key + X * side * .04 - Z * .018, Vector3(.009, .097, .111), STEEL)
			bar(key - Y * .061, Vector3(.092, .034, .063), F.SLATE)
			legend(key - Y * .061 + Z * .033, KEYS[i], .025)
		bar(HUB - Z * .015, Vector3(.315, .028, .014), F.JADE)


static func _key(i: int) -> Vector3:
	return Vector3((i % 3 - 1) * .102, HUB.y + (.102 if i < 3 else -.067), -.012)


func frame(parent: Node3D) -> void:
	_mounts()
	_trunk()
	for id: String in Plant.PARTS:
		_bay(id)
	p.flush(parent, "Switchgear")


func lens(parent: Node3D, at: Vector3, size: Vector3) -> MeshInstance3D:
	var skin := p.art.box(parent, at, size, DARK)
	skin.layers = F.CABIN_LAYER
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return skin


func meter(parent: Node3D, x: float) -> Label3D:
	var label := Label3D.new()
	label.position = Vector3(x, .906, .027)
	label.font_size = 44
	label.outline_size = 0
	label.pixel_size = .00060
	label.double_sided = false
	label.layers = F.CABIN_LAYER
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)
	return label


func pips(parent: Node3D) -> MultiMesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var window := BoxMesh.new()
	window.size = Vector3(.044, .036, .004)
	window.material = mat
	var strip := MultiMesh.new()
	strip.transform_format = MultiMesh.TRANSFORM_3D
	strip.use_colors = true
	strip.mesh = window
	strip.instance_count = 12 + KITS.size()
	for i in 3:
		for j in 4:
			var at := Vector3((i - 1) * .438 + j * .06 - .026, .581, .036)
			strip.set_instance_transform(i * 4 + j, Transform3D(Basis.IDENTITY, at))
	for i in KITS.size():
		var lamp := Transform3D(Basis.from_scale(Vector3(.38, .62, 1.)), _kit(i) + Vector3(-.084, 0., .014))
		strip.set_instance_transform(12 + i, lamp)
	var skin := MultiMeshInstance3D.new()
	skin.name = "Allocation"
	skin.multimesh = strip
	skin.layers = F.CABIN_LAYER
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(skin)
	return strip


func breaker(parent: Node3D, i: int, pattern: Mesh = null) -> MeshInstance3D:
	var lever: MeshInstance3D
	if not pattern:
		p.plate(Vector3.ZERO, Vector3(.065, .068, .029), SHELL)
		bar(Y * .019 + Z * .015, Vector3(.049, .015, .005), F.OXIDE)
		for j in 3:
			bar(Vector3(0., -.005 - j * .009, .015), Vector3(.043, .003, .003), BLACK)
		p.flush(parent, KEYS[i])
		lever = parent.get_node(KEYS[i])
	else:
		lever = p.show_mesh(parent, KEYS[i], pattern)
	lever.position = _key(i)
	return lever


func turbine(parent: Node3D, x: float, pattern: Mesh = null) -> MeshInstance3D:
	# machinery.animate applies the original axial play around local .556.
	var axle := Node3D.new()
	parent.add_child(axle)
	axle.position = Vector3(x, HUB.y, -.556 - .005)
	if not pattern:
		for i in 9:
			var turn := Basis(Z, TAU * i / 9.)
			bar(turn * X * .053, Vector3(.064, .019, .01), MILK if i == 0 else STEEL,
				turn * Basis(Z, .34) * Basis(X, -.34))
		p.pin(Vector3.ZERO, Z * .019, .03, F.OXIDE, 16)
		p.flush(axle, "Rotor")
	else:
		p.show_mesh(axle, "Rotor", pattern)
	var rotor: MeshInstance3D = axle.get_node("Rotor")
	rotor.position.z = .556
	return rotor


func vent(parent: Node3D, x: float) -> Node3D:
	for j in 3:
		bar(Y * (.021 * (j - 1)), Vector3(.167, .012, .014), STEEL, Basis(X, -.26))
	p.flush(parent, "Louvre" if x < 0. else "Return")
	var shutter: Node3D = parent.get_child(-1)
	shutter.position = Vector3(x, .432, .056)
	return shutter


func column(parent: Node3D, id: String, finish: StandardMaterial3D) -> Node3D:
	var spindle := Node3D.new()
	spindle.name = id + "-spindle"
	spindle.position = Vector3(COLUMNS[id], HUB.y, -.033)
	parent.add_child(spindle)
	var shield := id == Plant.SHIELD
	p.pin(Vector3.ZERO, Y * .238, .019, STEEL)
	for i in 6:
		var radius := .044 if not shield else .03 + .014 * sin(PI * i / 5.)
		var tilt := Basis.IDENTITY if shield else Basis(Z, .17)
		_stock(p.art.section(radius, radius, .012, 16), Y * (.033 * (i - 2.5)), F.SLATE, tilt)
	for side: float in [-1., 1.]:
		bar(X * (.046 * side), Vector3(.004, .215, .009), BRONZE)
	p.flush(spindle, "Armature")
	for i in 6:
		var radius := .043 if not shield else .029 + .014 * sin(PI * i / 5.)
		var tilt := Basis.IDENTITY if shield else Basis(Z, .17)
		_stock(p.art.section(radius, radius, .005, 16), Y * (.033 * (i - 2.5)) + tilt * Y * .008, MILK, tilt)
	p.flush(spindle, "Windings")
	spindle.get_node("Windings").material_override = finish
	return spindle
