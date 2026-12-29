# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Double-ended cleats and paired cast bollards on their own concrete corbels.
## The rubber cheeks look out over the water, away from the public walk.
const K = preload("yard.gd")
const Strand = preload("strand.gd")
const Survey = K.Survey
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const CAST := Color("344953")
const ROPE := Color("c6975c")
const MOORINGS := [2, 7, 13, 20]
var k: K


func _init(kit: K) -> void:
	k = kit


func build(wall: Strand) -> void:
	for i: int in MOORINGS:
		var p := wall.rail[i]
		if not k.land.planted(p, 1.29) or not Survey.raised(Rect2(p, Vector2.ZERO).grow(1.29)):
			continue
		k.place(Survey.at(p, 0.), wall.yaw(i))
		_corbel(i)
		k.end_piece()
	_landing()


func _corbel(index: int) -> void:
	# A dry head with a bevelled, wet toe extending below the water shelf.
	k.pad(Vector3(0, -.55, 0), Vector3(1.38, 1.23, 1.91), .246, K.GRANITE, K.STONE)
	k.pad(Vector3(0, .076, 0), Vector3(1.41, .156, 1.94), .269, K.LIME, K.STONE)
	k.solid(Vector3(0, -.18, 0), Vector3(1.29, .664, 1.78))
	k.box(Vector3(-.65, -.267, 0), Vector3(.236, .454, 1.48), K.JADE, K.ENAMEL)
	k.box(Vector3(-.754, -.233, 0), Vector3(.096, .106, 1.26), K.BRASS, K.METAL)
	k.box(Vector3(-.803, -.213, 0), Vector3(.036, .057, .49), K.MINT, K.LIT)
	# The small rubber blocks project below the bright band.
	for side: float in K.SIDES:
		var fender := Vector3(-.84, -.59, side * .451)
		k.box(fender, Vector3(.218, .821, .303), K.TAR, K.STONE)
		k.use(K.CARVING)
		for dy: float in [-.242, .242]:
			k.box(fender + Y * dy, Vector3(.25, .092, .326), CAST, K.METAL)
		k.use(K.FRAME)
	if index == 7 or index == 20:
		_double_bitt(index == 7)
	else:
		_cleat(index == 2)


func _double_bitt(wrapped: bool) -> void:
	k.pad(Y * .204, Vector3(.84, .117, 1.42), .116, K.DEEP, K.ENAMEL)
	k.solid(Y * .434, Vector3(.66, .57, 1.26))
	for side: float in K.SIDES:
		var pivot := Z * side * .376
		k.drum(pivot + Y * .451, .194, .428, CAST, K.METAL, .163, 8)
		k.drum(pivot + Y * .679, .252, .135, K.BRASS, K.METAL, .219, 8)
		k.use(K.CARVING)
		k.drum(pivot + Y * .313, .208, .091, K.JADE, K.ENAMEL, .212, 7)
		for dx: float in K.SIDES:
			k.drum(pivot + Vector3(.32 * dx, .274, .17 * side), .044, .053, K.BRASS, K.METAL, -1., 5)
		k.use(K.FRAME)
	if wrapped:
		# The turns lie against the waist of the bitts, each on a different
		# level. No loose line is strung across an entrance.
		k.use(K.CARVING)
		for side: float in K.SIDES:
			var head := Z * side * .376 + Y * (.478 + .043 * side)
			k.hoop(head, Y, .256, .085, .084, ROPE, K.CLOTH, 9)
			k.beam(head + X * .203, head - Z * side * .752 - X * .203 - Y * .026,
					.08, .077, ROPE, K.CLOTH, Y)


func _cleat(first: bool) -> void:
	var tint := K.STRAW if first else K.MINT
	k.pad(Y * .208, Vector3(.697, .118, 1.24), .133, K.JADE, K.ENAMEL)
	k.solid(Y * .316, Vector3(.612, .355, 1.31))
	k.box(Y * .312, Vector3(.368, .161, .593), CAST, K.METAL)
	k.box(Y * .436, Vector3(.405, .158, .79), K.BRASS, K.METAL)
	for side: float in K.SIDES:
		var p := Vector3(0, .554, side * .659)
		k.rod(Y * .427 + Z * .278 * side, p, .151, K.BRASS, K.METAL, .113, 7)
		k.use(K.CARVING)
		k.rod(p - Z * side * .03, p + Z * side * .055, .125, tint, K.ENAMEL, .107, 7)
		k.box(Vector3(-.311, .274, .353 * side), Vector3(.047, .034, .206), tint, K.LIT)
		k.use(K.FRAME)


func _landing() -> void:
	# The forward lip of the existing market ends 33 cm before the lift.
	# Bolt to that edge only. Nothing projects up through the deck boards.
	var edge := Survey.DRY.end.y
	for x: float in [-18.51, -16.96, -15.41, -10.43, -8.81, -7.19]:
		var p := Vector2(x, edge)
		if not k.land.open(Rect2(p - Vector2(.34, .07), Vector2(.68, .36))):
			continue
		k.place(Survey.at(p, 0.))
		var bottom := minf(-.76, k.land.height(p + Vector2.DOWN * .08) - .12)
		bottom = maxf(-1.29, bottom)
		k.box(Vector3(0, (bottom - .148) * .5, .083), Vector3(.367, -bottom - .148, .208),
				K.DEEP, K.ENAMEL)
		k.box(Vector3(0, -.239, .109), Vector3(.52, .173, .246), K.LIME, K.STONE)
		k.use(K.CARVING)
		k.box(Vector3(0, -.471, .197), Vector3(.19, .475, .107), K.TAR, K.STONE)
		k.box(Vector3(0, -.356, .188), Vector3(.286, .066, .165), K.BRASS, K.METAL)
		k.end_piece()
	# Damping rail under the passenger finger. Keep the complete folding
	# gangway and the vertically moving hull clear above Y -0.5.
	var anchor := Vector2(-11.84, Survey.PIER.end.y)
	if k.land.open(Rect2(anchor - Vector2(1.44, .06), Vector2(2.88, .36))):
		k.place(Survey.at(anchor, 0.))
		k.box(Vector3(0, -.709, .041), Vector3(2.822, .316, .18), K.JADE, K.ENAMEL)
		k.box(Vector3(0, -.593, .147), Vector3(2.801, .068, .078), K.BRASS, K.METAL)
		k.use(K.CARVING)
		for i in 4:
			k.box(Vector3((i - 1.5) * .718, -.777, .156), Vector3(.218, .44, .18), K.TAR, K.STONE)
		k.end_piece()
