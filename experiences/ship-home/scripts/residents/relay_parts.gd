# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Original Meridian Rift hardware, in metres. The four short cassettes sit
## athwartships. Fill the middle pair first to keep the load near the centre.
const BAYS := [-0.60, 0.60, -1.80, 1.80]
const DECK := -0.49
const PIVOT := 1.71
const SWING := 0.58
const ENGINE := 3.08
const THRUST := -0.06
const EXIT := 3.40

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const INK := Color("152638")
const JOINT := Color("30445a")
const STEEL := Color("59758a")
const RIM := Color("9ebac5")
const ICE := Color("d4e8e5")
const BLUE := Color("356588")
const REEF := Color("21868c")
const GLASS := Color("113850")
const SUN := Color("ffc341")
const OCHRE := Color("cf7024")
const COPPER := Color("9f502f")

# Counterclockwise in the profile plane. The first edge is the windscreen.
const CHINE := [Vector2(-.68, -1), Vector2(.68, -1), Vector2(1, -.57), Vector2(1, .71),
		Vector2(.76, 1), Vector2(-.76, 1), Vector2(-1, .71), Vector2(-1, -.57)]
const SQUARE := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
var _circle: Array[Vector2] = []
var _tool := SurfaceTool.new()
var _paint: StandardMaterial3D


func prepare(art) -> void:
	# The builder caches its materials for many unrelated scenes.
	_paint = art.material(Color.WHITE).duplicate() as StandardMaterial3D
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.metallic = .22
	_paint.roughness = .41
	for i in 12:
		_circle.append(Vector2.from_angle(i * TAU / 12.0))
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_smooth_group(-1)


func _finish(unlit := false) -> ArrayMesh:
	var finish := _paint
	if unlit:
		finish = _paint.duplicate() as StandardMaterial3D
		finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tool.set_material(finish)
	_tool.generate_normals()
	_tool.index()
	var mesh := _tool.commit()
	_tool.clear()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_smooth_group(-1)
	return mesh


func _face(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	if tint == GLASS:
		# A cool sky reflection across the raked panes, opaque even in GL.
		for p: Vector3 in [a, b, c]:
			_tool.set_color(GLASS.lerp(Color("62abb8"), smoothstep(.21, 1.04, p.y)))
			_tool.add_vertex(p)
		return
	_tool.set_color(tint)
	_tool.add_vertex(a)
	_tool.add_vertex(b)
	_tool.add_vertex(c)


# Each row is axial distance, two half spans, then offset along v.
# A return in the profile makes a recessed socket with a real inner wall.
func _form(u: Vector3, v: Vector3, rows: Array, dyes: Array, origin := Vector3.ZERO, outline: Array = CHINE) -> void:
	var axis := u.cross(v)
	var prev := PackedVector3Array()
	for i in rows.size():
		var row: Vector4 = rows[i]
		var ring := PackedVector3Array()
		var centre := origin + axis * row.x + v * row.w
		for point: Vector2 in outline:
			ring.append(centre + u * (row.y * point.x) + v * (row.z * point.y))
		if i == 0:
			for j in range(1, ring.size() - 1):
				_face(ring[0], ring[j], ring[j + 1], dyes[0])
		else:
			var dye: Color = dyes[i - 1]
			for j in ring.size():
				var k := (j + 1) % ring.size()
				_face(prev[j], ring[j], ring[k], dye)
				_face(prev[j], ring[k], prev[k], dye)
		prev = ring
	for j in range(1, prev.size() - 1):
		_face(prev[0], prev[j + 1], prev[j], dyes[-1])


func _bar(a: Vector3, b: Vector3, across: Vector3, width: float, height: float, dye: Color) -> void:
	var v := (b - a).cross(across).normalized()
	var u := v.cross(b - a).normalized()
	_form(u, v, [Vector4(0, width * .5, height * .5, 0),
			Vector4(a.distance_to(b), width * .5, height * .5, 0)], [dye], a, SQUARE)


func _drum(at: Vector3, u: Vector3, v: Vector3, profile: Array, dyes: Array) -> void:
	var rows := []
	for step: Vector2 in profile:
		rows.append(Vector4(step.x, step.y, step.y, 0))
	_form(u, v, rows, dyes, at, _circle)


func airframe() -> ArrayMesh:
	_bridge()
	_rack()
	for s: float in [-1.0, 1.0]:
		_drive(s)
	return _finish()


# Broad cab over the front axle. A continuous rubber sill, raked panes,
# standing corner posts and a projecting sun hood share the same stations.
func _bridge() -> void:
	_form(-X, Z, [
		Vector4(-1.01, .96, .98, -3.68), Vector4(-.88, 1.31, 1.13, -3.72),
		Vector4(-.54, 1.68, 1.32, -3.82), Vector4(-.41, 1.74, 1.34, -3.83),
		Vector4(-.14, 1.74, 1.34, -3.83), Vector4(-.04, 1.72, 1.32, -3.82),
		Vector4(.13, 1.54, 1.24, -3.74), Vector4(.21, 1.47, 1.21, -3.74),
		Vector4(1.04, 1.16, 1.01, -3.57), Vector4(1.095, 1.26, 1.085, -3.61),
		Vector4(1.18, 1.26, 1.085, -3.61), Vector4(1.32, 1.01, .88, -3.58)],
		[JOINT, BLUE, RIM, INK, SUN, ICE, JOINT, GLASS, INK, SUN, ICE])
	_bar(Vector3(0, .15, -4.986), Vector3(0, 1.07, -4.586), X, .074, .086, JOINT)
	# Two dark grille recesses below the running lights.
	for s: float in [-1.0, 1.0]:
		_bar(Vector3(.27 * s, -.685, -4.984), Vector3(.96 * s, -.685, -4.984), Y, .154, .153, INK)
		_bar(Vector3(1.00 * s, .15, -4.967), Vector3(.79 * s, 1.076, -4.565), X, .098, .096, ICE)
		_bar(Vector3(1.47 * s, .18, -4.43), Vector3(1.15 * s, 1.066, -4.145), Z, .115, .101, RIM)
		_bar(Vector3(1.467 * s, .17, -3.39), Vector3(1.15 * s, 1.067, -3.32), Z, .084, .074, JOINT)
		# Rear buttresses grow out of the haunch and close the side panes.
		_bar(Vector3(1.50 * s, .08, -2.97), Vector3(1.145 * s, 1.12, -2.96), Z, .30, .19, BLUE)
		_bar(Vector3(1.77 * s, -.26, -4.26), Vector3(1.77 * s, -.26, -3.21), Y, .33, .14, BLUE)
		for j in 3:
			var z := -4.08 + j * .26
			_bar(Vector3(1.847 * s, -.412, z), Vector3(1.847 * s, -.108, z + .16), Z, .102, .024, SUN)
	# The Meridian mark is a split prow cut into the roof stripe.
	_bar(Vector3(0, 1.324, -4.43), Vector3(0, 1.324, -2.74), X, 1.21, .024, BLUE)
	for s: float in [-1.0, 1.0]:
		_bar(Vector3(.072 * s, 1.341, -4.18), Vector3(.48 * s, 1.341, -3.64), Y, .018, .14, SUN)
		_bar(Vector3(.072 * s, 1.341, -3.73), Vector3(.48 * s, 1.341, -3.19), Y, .018, .14, ICE)


func _rack() -> void:
	# Slotted ladder frame. The open bays expose the keel ties from above.
	for z: float in BAYS:
		_bar(Vector3(-PIVOT, DECK - .135, z), Vector3(PIVOT, DECK - .135, z), Z, .44, .27, STEEL)
		for s: float in [-1.0, 1.0]:
			_bar(Vector3(.52 * s, DECK - .03, z), Vector3(1.18 * s, DECK - .03, z), Z, .47, .08, JOINT)
	_bar(Vector3(0, -.82, -.25), Vector3(0, -.82, .25), X, .43, .221, JOINT)
	for s: float in [-1.0, 1.0]:
		var x := s * PIVOT
		_bar(Vector3(.85 * s, -.82, -2.84), Vector3(.85 * s, -.82, 2.68), X, .27, .30, BLUE)
		_bar(Vector3(.85 * s, -.97, -2.38), Vector3(.85 * s, -.97, 2.36), X, .124, .032, SUN)
		_bar(Vector3(.85 * s, -.82, -1.86), Vector3(.076 * s, -.82, 0), Y, .17, .16, STEEL)
		_bar(Vector3(.85 * s, -.82, 1.86), Vector3(.076 * s, -.82, 0), Y, .17, .16, STEEL)
		_form(X, Y, [Vector4(-2.23, .112, .112, 0), Vector4(2.23, .112, .112, 0)],
				[INK], Vector3(x, DECK, 0))
		# A swept fork carries the leading engine mount into the bridge.
		var a := Vector3(1.39 * s, -.80, -3.84)
		var b := Vector3(3.10 * s, -.40, .38)
		_bar(a, b, Y, .31, .42, BLUE)
		_bar(a + Y * .153, b + Y * .153, Y, .07, .24, RIM)
		_bar(a.lerp(b, .38) + Y * .177, a.lerp(b, .54) + Y * .177, Y, .074, .29, SUN)
		_bar(Vector3(.89 * s, -.70, 2.65), Vector3(3.05 * s, -.32, 2.50), Z, .52, .38, STEEL)
	# Aft winch housing with a pair of recessed trim jets.
	_form(X, Y, [Vector4(2.42, 1.60, .39, -.51), Vector4(2.59, 1.62, .43, -.50),
			Vector4(2.80, 1.45, .33, -.52), Vector4(2.86, 1.32, .29, -.52)], [BLUE, SUN, JOINT])
	for s: float in [-1.0, 1.0]:
		_form(X, Y, [Vector4(2.82, .31, .20, 0), Vector4(2.97, .26, .17, 0),
				Vector4(2.97, .19, .124, 0), Vector4(2.88, .145, .09, 0)],
				[STEEL, RIM, INK], Vector3(.91 * s, -.52, 0))


# One common shaft per side. Each finger bears just against the end shoe
# of its cassette. Positive local X is outboard, including on the port jaw.
func claw() -> ArrayMesh:
	for z: float in BAYS:
		_form(-X, Z, [Vector4(-.105, .135, .233, 0), Vector4(.11, .135, .204, 0),
				Vector4(.39, .082, .157, 0), Vector4(.48, .104, .19, 0),
				Vector4(.55, .092, .17, 0)], [STEEL, SUN, OCHRE, SUN], Vector3(0, 0, z))
		_bar(Vector3(-.108, .423, z - .14), Vector3(-.108, .423, z + .14), X, .102, .148, INK)
		_bar(Vector3(.135, .013, z - .122), Vector3(.135, .013, z + .122), Y, .110, .035, JOINT)
	return _finish()


func _drive(s: float) -> void:
	var hub := Vector3(ENGINE * s, THRUST, 0)
	# Recessed compressor face, cold cast jacket, yellow inspection band.
	_form(X, Y, [Vector4(.12, .29, .30, 0), Vector4(-.16, .35, .36, 0),
			Vector4(-.16, .45, .47, 0), Vector4(.11, .64, .65, 0),
			Vector4(.47, .77, .80, 0), Vector4(1.74, .77, .80, 0),
			Vector4(1.80, .79, .82, 0), Vector4(2.11, .79, .82, 0),
			Vector4(2.18, .75, .78, 0), Vector4(2.51, .66, .67, 0)],
			[INK, RIM, BLUE, ICE, BLUE, INK, SUN, OCHRE, JOINT], hub, _circle)
	for i in 3:
		var p := hub + Y * ((i - 1) * .14) - Z * .035
		_bar(p - X * .33, p + X * .33, Y, .048, .104, STEEL)
	# The bell turns back inside its lip. Keep the 34 cm plume root
	# inside the 42 cm throat, with the mount just clear of the rim.
	_drum(hub, X, Y, [Vector2(2.48, .56), Vector2(2.70, .57), Vector2(2.84, .51),
			Vector2(3.22, .64), Vector2(3.34, .64), Vector2(3.34, .50),
			Vector2(3.22, .47), Vector2(2.96, .42), Vector2(2.94, .37)],
			[INK, STEEL, JOINT, COPPER, RIM, JOINT, INK, REEF])
	for j in 6:
		var out := X.rotated(Z, TAU * j / 6.0)
		_bar(hub + out * .64 + Z * 2.36, hub + out * .56 + Z * 2.82, out, .112, .125, STEEL)
	# A swept vertical chine on each nacelle carries a navigation lamp.
	_form(-X, Z, [Vector4(.46, .20, 1.00, 1.69), Vector4(.74, .15, .78, 1.85),
			Vector4(1.13, .083, .38, 2.39), Vector4(1.20, .082, .34, 2.41)],
			[RIM, BLUE, SUN], X * (s * (ENGINE + .28)))
	var rail := hub + X * (s * .733)
	_bar(rail + Z * .51, rail + Z * 1.68, Y, .37, .101, ICE)
	for j in 3:
		var vent := rail + X * (s * .055) + Z * (.69 + .24 * j)
		_bar(vent - Y * .15, vent + Y * .15 + Z * .115, Z, .107, .03, JOINT)


func lamps() -> ArrayMesh:
	for s: float in [-1.0, 1.0]:
		var beacon := Color("fa8065") if s < 0 else Color("61deb9")
		var tip := Vector3((ENGINE + .28) * s, 1.207, 2.43)
		_bar(tip - Z * .24, tip + Z * .24, X, .128, .060, beacon)
		_bar(Vector3(.48 * s, -.265, -5.175), Vector3(1.08 * s, -.265, -5.175), Y, .099, .054, Color("bfeee8"))
		_bar(Vector3(.21 * s, -.49, 2.871), Vector3(.44 * s, -.49, 2.871), Y, .075, .045, Color("f5af54"))
	return _finish(true)


# Common lock shoe, 10 mm above the crosspiece on its two wear pads.
# Both kinds of cassette have the same hard stops at the ends.
func _shoe() -> void:
	_form(-X, Z, [Vector4(.01, 1.41, .39, 0), Vector4(.13, 1.55, .51, 0),
			Vector4(.33, 1.55, .51, 0), Vector4(.37, 1.48, .49, 0)], [JOINT, STEEL, INK])
	for s: float in [-1.0, 1.0]:
		_bar(Vector3(1.45 * s, .407, -.27), Vector3(1.45 * s, .407, .27), X, .202, .172, RIM)


func flour() -> ArrayMesh:
	_shoe()
	_form(-X, Z, [Vector4(.34, 1.47, .51, 0), Vector4(.44, 1.51, .543, 0),
			Vector4(1.15, 1.51, .543, 0), Vector4(1.29, 1.47, .53, 0),
			Vector4(1.39, 1.34, .377, 0)], [COPPER, Color("da8342"), COPPER, Color("ffe2a0")])
	for s: float in [-1.0, 1.0]:
		# Bound canvas lid with over-centre webbing and a wheat stamp.
		_form(-X, Z, [Vector4(.30, .102, .553, 0), Vector4(1.30, .102, .553, 0),
				Vector4(1.415, .102, .393, 0)], [COPPER, OCHRE], X * (.92 * s))
		_bar(Vector3(.92 * s, 1.417, -.17), Vector3(.92 * s, 1.417, .17), X, .261, .044, STEEL)
		var end := Vector3(1.516 * s, .81, 0)
		_bar(end - Y * .243, end + Y * .213, Z, .042, .026, Color("fff2ca"))
		for j in 2:
			var bud := end + Y * (j * .147 - .14)
			for d: float in [-1.0, 1.0]:
				_bar(bud + Z * (.03 * d), bud + Vector3(0, .125, .15 * d), X, .022, .083, Color("fff2ca"))
	return _finish()


func milk() -> ArrayMesh:
	_shoe()
	var centre := Y * .895
	_drum(centre, -Z, Y, [Vector2(-1.53, .312), Vector2(-1.49, .42), Vector2(-1.34, .54),
			Vector2(1.34, .54), Vector2(1.49, .42), Vector2(1.53, .312)],
			[REEF, RIM, ICE, RIM, REEF])
	for s: float in [-1.0, 1.0]:
		_drum(centre + X * (.92 * s), -Z, Y, [Vector2(-.116, .56), Vector2(.116, .56)], [REEF])
		# Broad cooling saddle joins the tank to the shoe along its full width.
		_bar(Vector3(.92 * s, .39, -.465), Vector3(.92 * s, .39, .465), X, .223, .234, BLUE)
		var cap := centre + X * (1.537 * s)
		var arc := PackedVector3Array()
		for i in 7:
			var angle := PI * i / 6.0
			arc.append(cap - Z * (s * cos(angle) * .146) - Y * (.045 + sin(angle) * .146))
		for i in 6:
			_face(cap + Y * .224, arc[i], arc[i + 1], ICE)
	return _finish()
