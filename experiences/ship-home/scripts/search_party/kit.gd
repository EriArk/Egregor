# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single lit surface per piece. All coordinates in metres, +Z faces out.
## Nothing in this kit is a pickup, a scanner registration or a collision.
const Cut = preload("../folds/metalwork.gd")
const Pier = preload("../pier03/wharf/footprints.gd")
const Tread = preload("tread.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const CLOTH := Color("266761")
const SEAM := Color("123f46")
const TAPE := Color("ef673b")
const BRASS := Color("df9951")
const LINEN := Color("ffe8b4")
const HIDE := Color("733f2d")
const INK := Color("2a2831")
const GLASS := Color("69c6b0")
var _finish := StandardMaterial3D.new()
var _soil: Array[StandardMaterial3D] = []
var _tread: Tread

func _init() -> void:
	_finish.vertex_color_use_as_albedo = true
	_finish.roughness = .78
	for shade: Color in [Color("aa9274"), Color("c3af8a"), Color("d4c59f")]:
		var earth := StandardMaterial3D.new()
		earth.vertex_color_use_as_albedo = true
		earth.roughness = 1.
		earth.metallic_specular = .0
		earth.albedo_color = shade
		_soil.append(earth)

static func _block(m: Cut, p: Vector3, size: Vector3, dye: Color, axes := Basis.IDENTITY) -> void:
	# Both halves of the case must take directional light on the outside.
	for i in 3:
		var u := (i + 1) % 3
		var v := (i + 2) % 3
		var a: Vector3 = axes[u] * size[u] * .5
		for side: float in [-1., 1.]:
			var b: Vector3 = axes[v] * size[v] * .5 * side
			var normal: Vector3 = axes[i] * side
			var c: Vector3 = p + normal * size[i] * .5
			m.face(c-a-b, c-a+b, c+a+b, c+a-b, normal, dye)

static func _band(m: Cut, a: Vector3, b: Vector3, radius: float, dye: Color) -> void:
	m.lathe(a, b, radius, radius, dye, 10, 0., 0., true)

static func _flag(m: Cut, at: Vector3) -> void:
	# A bent, two-sided pennant tied to the survey pole, never a billboard.
	_band(m, at, at + Y * .47, .012, HIDE)
	_band(m, at + Y * .44, at + Y * .48, .018, BRASS)
	var top := at + Y * .436
	var bottom := at + Y * .31
	for edge: Vector3 in [Vector3(.065,.434,.024), Vector3(.09,.425,.022),
			Vector3(.15,.402,-.017), Vector3(.211,.362,-.009)]:
		var high := at + edge
		var low := high - Y * (.125 - edge.x * .39)
		var normal := (high-top).cross(bottom-top).normalized()
		var dye := LINEN if is_equal_approx(edge.x, .09) else TAPE
		m.face(top, bottom, low, high, normal, dye)
		m.face(top, high, low, bottom, -normal, dye)
		top = high
		bottom = low

static func _flask(m: Cut, foot: Vector3, dye: Color) -> void:
	_band(m, foot, foot + Y * .118, .034, dye)
	m.lathe(foot + Y * .118, foot + Y * .139, .034, .019, dye, 10)
	_band(m, foot + Y * .139, foot + Y * .167, .022, BRASS)
	_band(m, foot + Y * .044, foot + Y * .081, .035, LINEN)
	_band(m, foot + Y * .053, foot + Y * .062, .036, TAPE)

static func _buckle(m: Cut, at: Vector3) -> void:
	# Both bevels end in the strap. The leather shows through the opening.
	var rim := [Vector2(-.72,-1.), Vector2(-1.,-.62), Vector2(-1.,.62), Vector2(-.72,1.),
			Vector2(.72,1.), Vector2(1.,.62), Vector2(1.,-.62), Vector2(.72,-1.)]
	var dye := BRASS.lerp(HIDE, .18)
	for i in rim.size():
		var a: Vector2 = rim[i-1]
		var b: Vector2 = rim[i]
		var u := at + Vector3(a.x * .016, a.y * .014, .0)
		var v := at + Vector3(b.x * .016, b.y * .014, .0)
		for size: Vector3 in [Vector3(.014,.011,.004), Vector3(.010,.007,.0)]:
			var p := at + Vector3(a.x * size.x, a.y * size.y, size.z)
			var q := at + Vector3(b.x * size.x, b.y * size.y, size.z)
			var normal := (p-u).cross(v-u).normalized()
			m.face(u, v, q, p, normal, dye)
			u = p
			v = q

static func _bag(m: Cut, at: Vector3) -> void:
	_block(m, at, Vector3(.32,.18,.215), CLOTH)
	_block(m, at + Y * .09, Vector3(.34,.042,.23), SEAM)
	_block(m, at + Vector3(0.,.044,.112), Vector3(.315,.095,.019), CLOTH)
	m.cable(at + Vector3(-.071,.108,0.), at + Vector3(.071,.108,0.), -.059, .012, HIDE, 0., 7)
	for side: float in [-1., 1.]:
		var strap := at + X * .104 * side
		_block(m, strap + Z * .117, Vector3(.033,.207,.021), HIDE)
		_block(m, strap + Y * .112, Vector3(.033,.009,.236), HIDE)
		_buckle(m, strap + Vector3(0.,.013,.127))
	_block(m, at + Vector3(0.,.041,.124), Vector3(.11,.054,.007), TAPE)
	_block(m, at + Vector3(0.,.041,.129), Vector3(.026,.054,.004), LINEN)

static func _dial(m: Cut, at: Vector3, r: float) -> void:
	_band(m, at - Z * .025, at, r, BRASS)
	_band(m, at, at + Z * .003, r * .81, LINEN)
	for j in 7:
		var a := (j - 3) * .39
		var turn := Basis(Z, a)
		_block(m, at + turn.y * r * .61 + Z * .005, Vector3(.004,r*.18,.003), INK, turn)
	m.rod(at + Z * .009, at + Vector3(-.31,.42,0.) * r + Z * .009, .003, TAPE)
	_band(m, at + Z * .005, at + Z * .015, .007, INK)

func probe(parent: Node3D) -> MeshInstance3D:
	# Origin is the grip used by the quay performer's right-hand solve.
	var m := Cut.new()
	_band(m, -Y * .19, Y * .196, .011, BRASS)
	_band(m, -Y * .058, Y * .058, .017, HIDE)
	_band(m, -Y * .188, -Y * .135, .017, SEAM)
	_band(m, -Y * .138, -Y * .12, .018, GLASS)
	_band(m, Y * .078, Y * .109, .016, TAPE)
	_band(m, Y * .092, Y * .101, .017, LINEN)
	_dial(m, Vector3(0.,.184,.018), .053)
	return m.node(parent, "SoundingRod", _finish)

func equipment(parent: Node3D, plan, frame: Transform3D, water: bool) -> MeshInstance3D:
	# Level folding rack. Splay three telescoping legs to independent contacts.
	var m := Cut.new()
	var deck := .4 if water else .28
	for offset: Vector3 in [Vector3(-.23,0.,.16), Vector3(.23,0.,.16), Vector3(0.,0.,-.21)]:
		var foot := frame * offset
		var y: float = plan.floor_height(Vector2(foot.x, foot.z))
		if not is_finite(y) or absf(y - frame.origin.y) > deck - .07: return null
		foot = offset + Y * (y - frame.origin.y - .026)
		var joint := offset * .64 + Y * (deck - .009)
		var sleeve := foot.lerp(joint, .46)
		_band(m, foot, sleeve, .015, BRASS)
		_band(m, sleeve, joint, .02, SEAM)
		_band(m, foot, foot.lerp(joint, .21), .024, INK)
	var top := Y * deck
	_block(m, top - Y * .019, Vector3(.56,.038,.328), HIDE)
	_block(m, top - Y * .008, Vector3(.57,.013,.336), BRASS)
	if water:
		_block(m, top + Vector3(-.088,.051,0.), Vector3(.29,.102,.196), SEAM)
		_dial(m, top + Vector3(-.09,.109,.113), .082)
		for z: float in [-.068, .055]:
			_flask(m, top + Vector3(.15,.0,z), GLASS)
		var a := top + Vector3(-.193,.064,.191)
		var b := top + Vector3(.021,.064,.191)
		for end: Vector3 in [a, b]:
			_band(m, end - Z * .10, end, .011, BRASS)
		m.cable(a, b, .19, .007, INK)
	else:
		_bag(m, top + Vector3(.014,.09,.0))
		_flask(m, top + Vector3(-.21,.0,.063), GLASS)
		_flag(m, top + Vector3(.215,.0,-.123))
	var item := m.node(parent, "WaterGauge" if water else "FieldBag", _finish)
	item.transform = frame
	return item

func testimony(parent: Node3D, stall: Transform3D) -> MeshInstance3D:
	# Pier 03 leaves x=.59..1.84 clear for hand-over. The navigation point
	# is below the worktop and must never be used as the paper's surface.
	var m := Cut.new()
	_block(m, Y * .009, Vector3(.31,.018,.205), CLOTH)
	_block(m, Y * .029, Vector3(.296,.024,.189), LINEN)
	_block(m, X * .054 + Y * .042, Vector3(.041,.004,.194), TAPE)
	_band(m, Vector3(.054,.043,.041), Vector3(.054,.054,.041), .032, HIDE)
	_band(m, Vector3(.054,.054,.041), Vector3(.054,.056,.041), .019, BRASS)
	for z: float in [-.044, -.018, .008]:
		_block(m, Vector3(-.058,.042,z), Vector3(.112,.002,.006), SEAM)
	var item := m.node(parent, "FieldSlip", _finish)
	item.transform = stall * Transform3D(Basis(Y, -.19), Vector3(1.49,.862,-.147))
	return item

func weather(item: MeshInstance3D, age: int) -> void:
	item.material_override = _soil[0 if age < 35 else (1 if age < 96 else 2)]

func boot(parent: Node3D, plan, frame: Transform3D) -> MeshInstance3D:
	if _tread == null: _tread = Tread.new()
	var mesh := _tread.build(plan, frame)
	if mesh == null: return null
	var item := MeshInstance3D.new()
	item.name = "Boot"
	item.mesh = mesh
	item.material_override = _soil[0]
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.transform = frame
	parent.add_child(item)
	return item
