# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/forming.gd"
## One opaque surface for all the fixed pieces. The tray receives a separate,
## full-scale galley serving, with its foot on the pale maple insert.
const Baker := preload("../bakehouse/stall.gd")
const Pome := preload("../shore_orchard/pome_spray.gd")
const TOP := .678
const TRAY := Vector3(0., TOP + .020, -.02)
const LAMP := Vector3(.615, TOP, -.491)
const JADE_CLOTH := Color("20756a")
const BORDER := Color("eeb561")
const GLAZE := Color("f3e1bd")
const SIDING := Color("94472c")


func make(layer: int) -> MeshInstance3D:
	k = K.new("supper", Transform3D.IDENTITY, 0, [JADE_CLOTH, BORDER, GLAZE, K.GLINT, .14])
	_carpentry()
	_runner()
	_tray()
	_place(Vector3(-.583, TOP, .19), -PI * .5 + .044, K.RED)
	_place(Vector3(-.583, TOP, -.49), -PI * .5 - .061, K.LAGOON)
	_place(Vector3(.583, TOP, .19), PI * .5, JADE_CLOTH)
	_place(Vector3(.0, TOP + .004, -.658), PI, K.RED)
	_tea()
	_apples()
	_lantern()
	var table := MeshInstance3D.new()
	table.name = "OrchardSupper"
	table.mesh = k.sheet.mesh()
	table.layers = layer
	table.material_override = K.Finish.shared()
	table.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Do not mount Joinery's building body on the walkable garden deck.
	k.root.free()
	k = null
	var light := OmniLight3D.new()
	light.name = "Amber"
	light.position = LAMP + Y * .149
	light.light_color = Color("ffbc76")
	light.light_cull_mask = layer
	light.light_energy = .68
	light.omni_range = 2.21
	light.omni_attenuation = 1.35
	table.add_child(light)
	return table


func _carpentry() -> void:
	k.place(Vector3(.0, TOP, -.15))
	for side: float in K.SIDES:
		var z := .511 * side
		k.pad(Vector3(0., .029 - TOP, z), Vector3(1.04, .058, .12), .038, K.BEAM)
		k.box(Vector3(0., -.087, z), Vector3(1.36, .082, .086), K.BEAM)
		for leg: float in K.SIDES:
			var foot := Vector3(.39 * leg, .045 - TOP, z)
			k.beam(foot, Vector3(.263 * leg, -.082, z), .091, .087, SIDING)
			var pin := Vector3(.273 * leg, -.085, z)
			k.rod(pin + Z * .04 * side, pin + Z * .049 * side, .019, K.GOLD)
		k.box(Vector3(.65 * side, -.076, 0.), Vector3(.046, .055, 1.19), SIDING)
		k.box(Vector3(.36 * side, .154 - TOP, .0), Vector3(.055, .064, 1.1), K.BEAM)
	for i in 7:
		var wood := K.OAK.lerp(K.HONEY, .36 + .085 * cos(i * 4.2))
		var at := Vector3(.0, -.023, (i - 3) * .204)
		plate(at, Vector3(1.58, .202, .046), .013, wood, K.WOOD, DECK)


func _runner() -> void:
	k.place(Vector3(.0, TOP, -.15))
	# Each length of dyed linen rolls over the same edge and scallops into
	# the hem. The narrow gold threads continue down the hanging face.
	var bands := [-.222, -.208, -.198, -.181, -.176, .176, .181, .198, .208, .222]
	for i in range(bands.size() - 1):
		var left: float = bands[i]
		var right: float = bands[i + 1]
		var dye := BORDER if i in [1, 3, 5, 7] else JADE_CLOTH
		var a := Vector3(left, .004, -.711)
		var b := Vector3(right, .004, -.711)
		var c := Vector3(right, .004, .71)
		var d := Vector3(left, .004, .71)
		k.face(a, d, c, b, dye, K.CLOTH)
		var e := Vector3(left, -.014, .723)
		var f := Vector3(right, -.014, .723)
		k.face(d, e, f, c, dye, K.CLOTH)
		var g := Vector3(left, -.25 + .14 * absf(left), .73 - .011 * cos(32. * left))
		var h := Vector3(right, -.25 + .14 * absf(right), .73 - .011 * cos(32. * right))
		k.face(e, g, h, f, dye, K.CLOTH)
		k.face(g, g - Y * .012, h - Y * .012, h, GLAZE, K.CLOTH)
	# Five pale petals on the front of the cloth.
	var heart := Vector3(.0, -.13, .724)
	for i in 5:
		var spin := Basis(Z, i * TAU / 5.)
		var p := heart + spin.y * .013
		var q := p + spin.y * .034
		k.face(p, q + spin.x * .019, q + spin.y * .032, q - spin.x * .019, GLAZE, K.CLOTH)
	k.rod(heart - Z * .002, heart + Z * .002, .015, BORDER, K.CLOTH)


func _tray() -> void:
	k.place(TRAY)
	plate(-Y * .008, Vector3(.459, .391, .016), .051, Color("e5b676"), K.WOOD, DECK)
	form(Vector3.ZERO, DECK, [
		[.228, .194, .051, -.009, K.CU, K.METAL],
		[.236, .202, .054, .019, K.GLINT, K.METAL],
		[.227, .193, .049, .019, K.HONEY, K.WOOD],
		[.218, .184, .046, -.001, K.OAK, K.WOOD]], 3, RIM)
	for side: float in K.SIDES:
		var x := side * .232
		pipe(PackedVector3Array([Vector3(x, .011, -.069), Vector3(x * 1.13, .033, -.054),
				Vector3(x * 1.13, .033, .054), Vector3(x, .011, .069)]), .006, K.GOLD)


func _place(at: Vector3, angle: float, dye: Color) -> void:
	k.place(at, angle)
	turn(Vector3.ZERO, DECK, [
		[.065, .0, SIDING, K.TILE], [.098, .009, dye, K.ENAMEL],
		[.11, .022, BORDER, K.METAL], [.107, .024, dye, K.ENAMEL],
		[.101, .023, GLAZE, K.TILE], [.075, .009, GLAZE, K.TILE]], 5)
	# Two folds, a brass ferrule and a three-tined fork beside the knife.
	var p := Vector3(.16, .0, .011)
	k.pad(p + Y * .003, Vector3(.079, .006, .217), .006, dye, K.CLOTH)
	k.pad(p + Vector3(-.006, .008, .0), Vector3(.067, .004, .212), .005, dye.lightened(.12), K.CLOTH)
	k.box(p + Vector3(-.035, .011, .0), Vector3(.004, .002, .205), GLAZE, K.CLOTH)
	for side: float in K.SIDES:
		var handle := p + Vector3(side * .015, .015, .0)
		k.beam(handle, handle + Z * .089, .01, .013, K.BEAM, K.WOOD, X)
		k.box(handle, Vector3(.014, .011, .014), K.GOLD, K.METAL)
		if side > .0:
			k.pad(handle - Z * .046, Vector3(.016, .004, .091), .007, NICKEL, K.METAL)
		else:
			k.box(handle - Z * .028, Vector3(.007, .005, .055), NICKEL, K.METAL)
			k.pad(handle - Z * .057, Vector3(.022, .005, .019), .005, NICKEL, K.METAL)
			for tine in range(-1, 2):
				k.box(handle + Vector3(tine * .009, .0, -.078), Vector3(.004, .004, .026), NICKEL, K.METAL)


func _tea() -> void:
	# The three residents already have tea in hand.
	k.place(Vector3(.426, TOP, .338), -.3)
	turn(Vector3.ZERO, DECK, [
		[.033, .0, K.BEAM, K.TILE], [.044, .013, JADE_CLOTH, K.ENAMEL],
		[.052, .079, K.GOLD, K.METAL], [.048, .08, GLAZE, K.TILE],
		[.046, .065, Color("8f3b16"), K.GLASS]], 4)
	k.hoop(Vector3(.055, .046, 0.), Z, .029, .008, .012, JADE_CLOTH, K.ENAMEL, 12)


func _apples() -> void:
	k.place(Vector3(.385, TOP, -.219), -.22)
	turn(Vector3.ZERO, DECK, [
		[.072, .0, K.BEAM, K.WOOD], [.122, .041, K.HONEY, K.WOOD],
		[.116, .045, K.OAK, K.WOOD], [.077, .011, K.OAK, K.WOOD]], 3)
	var fruit := Pome.new(k)
	fruit.picked(Vector3(-.056, .011, .0), Z, 1.49, .032, Color("ff653e"), 0)
	fruit.picked(Vector3(.005, .011, -.055), Z, .47, .030, Color("ffc24d"), 1)
	fruit.picked(Vector3(.064, .011, -.006), Z, -.92, .025, Color("cf4663"), 2)


func _lantern() -> void:
	k.place(LAMP, .34)
	turn(Vector3.ZERO, DECK, [
		[.09, .0, K.BEAM, K.METAL], [.089, .021, K.CU, K.METAL],
		[.072, .04, K.GOLD, K.METAL], [.069, .051, Color("ffae52"), K.LIT],
		[.076, .136, Color("ffda8c"), K.LIT], [.069, .218, K.GOLD, K.METAL],
		[.094, .225, K.INK, K.ENAMEL], [.091, .234, K.INK, K.ENAMEL],
		[.041, .267, K.CU, K.METAL], [.026, .281, K.GOLD, K.METAL]], 2)
	for i in 6:
		var arm := Basis(Y, i * TAU / 6.) * X * .079
		k.rod(arm + Y * .026, arm + Y * .226, .004, K.CU, K.METAL, .004, 5)
	k.hoop(Y * .302, Z, .034, .007, .008, K.GOLD, K.METAL, 12)


## Baker's actual Orchard loaf and brush. Centre the irregular crust by its
## bounds, leaving the foot on the same plane as a plate from the galley.
static func loaf() -> Node3D:
	var model := load(Baker.ART + "orchard.res") as ArrayMesh
	var brush := load(Baker.ART + "brush.res") as Image
	if not model or not brush:
		return null
	var crust := ShaderMaterial.new()
	crust.shader = preload("../firstshift/commons.gdshader")
	crust.set_shader_parameter(&"brush", ImageTexture.create_from_image(brush))
	var bounds := model.get_aabb()
	var foot := bounds.get_center()
	foot.y = bounds.position.y
	var bread := MeshInstance3D.new()
	bread.mesh = model
	bread.material_override = crust
	bread.scale = Vector3.ONE * (.257 / maxf(bounds.size.x, bounds.size.z))
	bread.position = -foot * bread.scale
	var portion := Node3D.new()
	portion.name = "Sourdough"
	portion.add_child(bread)
	return portion
