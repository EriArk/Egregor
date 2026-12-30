# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Coordinates in metres from the walnut worktop, facing the lock (-Z).
## The middle stays open for the captain's reading on the measuring pad.
const Metal = preload("../folds/metalwork.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const TANK := Vector3(-.782, 0, -.067)
const FEED := TANK + Vector3(0, .095, -.136)
const INTAKE := Vector3(.131, .299, .035)
const INK := Color("253f47")
const ENAMEL := Color("2c696a")
const BONE := Color("efe2c4")
const COPPER := Color("bd8055")
const BRASS := Color("e1b470")
const MINT := Color("8bddbc")
const SEA := Color("46ad96")

var chamber: Node3D
var selector: MeshInstance3D
var ticket: MeshInstance3D
var _broth: MeshInstance3D
var _raft: MeshInstance3D
var _flasks: MultiMesh
var _strap: MeshInstance3D


func build(root: Node3D) -> void:
	# The instrument shader keeps the articulated pieces out of the room's
	# static material merge. No extra lights or per-frame surface edits.
	var paint := Metal.finish(MINT)
	var cut := Metal.new()
	_vessel(cut)
	_carrier(cut)
	cut.node(root, "CultureFrame", paint)
	_glass(root)
	_contents(root, paint)
	_bottles(root, paint)

	# Two detents on the changeover valve, indexed once per completed batch.
	cut.lathe(Y * -.017, Y * .018, .04, .034, INK, 12, 0., .4, true)
	cut.bar(Vector3.ZERO, X * .121, .034, .021, BRASS, 0., .7)
	cut.lathe(X * .115 - Y * .019, X * .115 + Y * .032, .026, .022, BONE, 10, 0., .2, true)
	selector = cut.node(root, "CultureValve", paint)
	selector.position = TANK + Y * .686

	# The same clipped wing docket travels from intake to the live vessel.
	cut.box(Vector3.ZERO, X * .074, Y * .051, Z * .004, BONE, .18)
	cut.box(Y * .047, X * .032, Y * .012, Z * .009, COPPER, 0., .5)
	for side: float in [-1., 1.]:
		cut.bar(Vector3(0, -.021, -.006), Vector3(side * .049, .014, -.006), .005, .016, ENAMEL)
	ticket = cut.node(root, "CultureDocket", paint)


func _vessel(k: Metal) -> void:
	var p := TANK
	k.lathe(p, p + Y * .042, .145, .139, INK, 16, 0., .3, true)
	k.lathe(p + Y * .042, p + Y * .134, .138, .122, ENAMEL, 16, 0., .25, true)
	for h: float in [.129, .553]:
		k.lathe(p + Y * h, p + Y * (h + .026), .135, .135, BRASS, 16, 0., .73, true)
	k.lathe(p + Y * .579, p + Y * .634, .128, .066, BONE, 16, 0., .26, true)
	k.lathe(p + Y * .634, p + Y * .681, .071, .059, COPPER, 12, 0., .7, true)
	for side: float in [-1., 1.]:
		var stay := p + X * (.126 * side)
		k.rod(stay + Y * .12, stay + Y * .565, .013, COPPER, 0., .65)
		k.rod(stay + Y * .31, stay + Y * .38, .018, INK)
	# A return elbow behind the glass and a union at the carrier.
	var elbow := p + Vector3(0, .61, .173)
	k.rod(p + Vector3(0, .16, .104), elbow, .018, ENAMEL)
	k.rod(elbow, elbow + X * .204, .018, COPPER, 0., .6)
	k.rod(elbow + X * .094, elbow + X * .137, .028, BONE)
	k.box(FEED + Vector3(0, .047, .009), X * .037, Y * .011, Z * .007, INK)


func _glass(root: Node3D) -> void:
	var wall := CylinderMesh.new()
	wall.top_radius = .116
	wall.bottom_radius = .116
	wall.height = .408
	wall.cap_top = false
	wall.cap_bottom = false
	wall.radial_segments = 16
	wall.rings = 0
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(.52, .85, .82, .19)
	glass.roughness = .18
	wall.material = glass
	var pane := MeshInstance3D.new()
	pane.mesh = wall
	pane.position = TANK + Y * .354
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pane)


func _contents(root: Node3D, paint: Material) -> void:
	chamber = Node3D.new()
	root.add_child(chamber)
	chamber.position = TANK + Y * .154
	var cut := Metal.new()
	cut.lathe(Vector3.ZERO, Y, .111, .111, SEA, 16, .47, .14)
	_broth = cut.node(chamber, "CultureMedium", paint)
	cut.lathe(-Y * .014, Vector3.ZERO, .112, .11, MINT, 16, .7, .12, true)
	# A floating rosette echoes the leaves and ochre buds in the port dome.
	for i in 5:
		var leaf := X.rotated(Y, TAU * i / 5.)
		var end := leaf * .084 + Y * (.031 + .009 * (i % 2))
		var fold := end * .53 + Y * .025
		cut.lathe(Vector3.ZERO, fold, .008, .025, ENAMEL, 6, .12)
		cut.lathe(fold, end, .025, .002, Color("b9dc91"), 6, .42)
	cut.lathe(Y * .012, Y * .076, .017, .026, BRASS, 8, .34, .1, true)
	_raft = cut.node(chamber, "CultureRosette", paint)


func fill(fraction: float) -> void:
	var height := lerpf(.037, .311, fraction)
	_broth.scale.y = height
	_raft.position.y = height
	_raft.rotation.y = fraction * TAU


func _carrier(k: Metal) -> void:
	# Bridge the measuring station from its two free shoulders. The lower
	# edge clears the entire study plate, including its top light.
	var post := Vector3(.131, 0, .106)
	k.box(post + Y * .031, X * .095, Y * .031, Z * .115, INK)
	k.lathe(post + Y * .052, post + Y * .599, .057, .044, ENAMEL, 12, 0., .29)
	for h: float in [.091, .343, .551]:
		k.lathe(post + Y * h, post + Y * (h + .033), .066, .066, BRASS, 12, 0., .6, true)
	# A clip fixed to the upright takes the waybill before a draw.
	k.box(INTAKE + Vector3(0, .047, .024), X * .039, Y * .014, Z * .018, COPPER, 0., .63)
	k.box(post + Vector3(-.072, .596, 0), X * .123, Y * .022, Z * .065, INK)
	k.box(Vector3(-.305, .601, .063), X * .331, Y * .021, Z * .147, ENAMEL)
	k.box(Vector3(-.305, .67, .133), X * .306, Y * .048, Z * .073, INK)
	for x: float in [-.62, .01]:
		k.box(Vector3(x, .702, .063), X * .017, Y * .12, Z * .145, COPPER, 0., .52)
		k.bar(Vector3(x, .81, -.065), Vector3(x, .918, .053), .025, .026, BONE)
		k.bar(Vector3(x, .918, .053), Vector3(x, .81, .194), .025, .026, BONE)
	k.rod(Vector3(-.633, .916, .053), Vector3(.023, .916, .053), .013, BRASS, 0., .65)
	k.lathe(Vector3(-.423, .916, .053), Vector3(-.187, .916, .053), .023, .023, INK, 10, 0., .1, true)
	for z: float in [-.077, .203]:
		var rim := Vector3(-.305, .648 if z < 0 else .741, z)
		k.box(rim, X * .319, Y * .032, Z * .009, ENAMEL)
		k.box(rim + Y * .029, X * .319, Y * .006, Z * .011, BONE)
		for x: float in [-.27, .27]:
			k.box(rim + X * x, X * .018, Y * .042, Z * .015, BRASS, 0., .6)


func _bottles(root: Node3D, paint: Material) -> void:
	# One visible flask per case on the dispatch rack, far row first.
	var k := Metal.new()
	k.lathe(Vector3.ZERO, Y * .022, .045, .058, INK, 10, 0., .34)
	k.lathe(Y * .022, Y * .118, .058, .056, SEA, 10, .33, .3)
	k.lathe(Y * .118, Y * .157, .056, .027, MINT, 10, .24, .32)
	k.lathe(Y * .157, Y * .18, .027, .027, INK, 10)
	k.lathe(Y * .18, Y * .202, .037, .034, BONE, 10, .13, .34, true)
	k.lathe(Y * .085, Y * .103, .059, .059, BONE, 10, .13)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = k.points
	arrays[Mesh.ARRAY_NORMAL] = k.normals
	arrays[Mesh.ARRAY_COLOR] = k.colour
	arrays[Mesh.ARRAY_TEX_UV] = k.traits
	arrays[Mesh.ARRAY_INDEX] = k.indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_flasks = MultiMesh.new()
	_flasks.mesh = mesh
	_flasks.transform_format = MultiMesh.TRANSFORM_3D
	_flasks.instance_count = 8
	for i in 8:
		var p := Vector3(-.53 + (i % 4) * .15, .718 if i < 4 else .622, .132 if i < 4 else -.003)
		_flasks.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	var bottles := MultiMeshInstance3D.new()
	bottles.multimesh = _flasks
	bottles.material_override = paint
	bottles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bottles)

	# Match the amber seal at Freight / Dispatch only while stock is held.
	var seal := Metal.new()
	seal.box(Vector3(-.305, .638, -.092), X * .064, Y * .045, Z * .007, BRASS, .58)
	seal.box(Vector3(-.305, .646, -.101), X * .023, Y * .012, Z * .004, INK)
	_strap = seal.node(root, "DispatchSeal", paint)


func pack(stock: int, held: int, lot_size: int) -> void:
	var cases := ceili(float(stock) / lot_size)
	_flasks.visible_instance_count = mini(cases, _flasks.instance_count)
	_strap.visible = stock > 0 and held > 0
