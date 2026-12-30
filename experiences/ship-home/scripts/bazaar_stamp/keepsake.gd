# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rook's conductor's punch. Dimensions in millimetres, jaw facing +Z.
## The two finishes share the same die, including its missing second punch.
const INK := Color("162f35")
const JADE := Color("185753")
const IVORY := Color("fff5cd")
const OXIDE := Color("378377")
const STEEL := Color("9cb6b8")
const RUST := Color("ac4028")
const PITCH := 8.
const FIRST := 10.
const PAPER_X := -12.
const TEETH := [0, 2, 3, 4, 5, 6]
static var _meshes := {}
static var _finishes := {}

var _metal := SurfaceTool.new()
var _paint := SurfaceTool.new()
var _frame := Transform3D.IDENTITY
var _brass := Color("e9a750")
var _edge := Color("ffda82")
var _casting := Color("a75d2e")
var _enamel := Color("ec592c")


static func place(parent: Node3D, worn: bool = false) -> Node3D:
	if not _meshes.has(worn):
		_meshes[worn] = new()._build(worn)
	var punch := MeshInstance3D.new()
	punch.name = "RookPunch" if worn else "WorkshopPunch"
	punch.mesh = _meshes[worn]
	punch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	punch.visibility_range_end = 24.
	parent.add_child(punch)
	return punch


static func _finish(metal: bool) -> StandardMaterial3D:
	if not _finishes.has(metal):
		var finish := StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo = true
		finish.vertex_color_is_srgb = true
		finish.metallic = .43 if metal else .035
		finish.roughness = .37 if metal else .55
		# The ticket is one bent sheet. Its cutouts also read from behind.
		if not metal:
			finish.cull_mode = BaseMaterial3D.CULL_DISABLED
		_finishes[metal] = finish
	return _finishes[metal]


func _build(worn: bool) -> ArrayMesh:
	if worn:
		_brass = Color("be8348")
		_edge = Color("f9c673")
		_casting = Color("80502f")
		_enamel = Color("b74326")
	for pen: SurfaceTool in [_metal, _paint]:
		pen.begin(Mesh.PRIMITIVE_TRIANGLES)
	_body(worn)
	_handles(worn)
	_movement()
	_ticket(worn)
	var mesh := ArrayMesh.new()
	for pen: SurfaceTool in [_metal, _paint]:
		pen.set_material(_finish(pen == _metal))
		pen.index()
		pen.commit(mesh)
	return mesh


# Profiles below run counterclockwise in the drawing plane. Reverse the
# vertex order once here for Godot, keeping outward normals on the bevels.
func _tri(pen: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	pen.set_normal((_frame.basis * (b - a).cross(c - a)).normalized())
	pen.set_color(tint)
	pen.add_vertex((_frame * a) * .001)
	pen.add_vertex((_frame * c) * .001)
	pen.add_vertex((_frame * b) * .001)


func _quad(pen: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_tri(pen, a, b, c, tint)
	_tri(pen, a, c, d, tint)


func _path(xy: Array) -> PackedVector2Array:
	var loop := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		loop.append(Vector2(xy[i], xy[i + 1]))
	if Geometry2D.is_polygon_clockwise(loop):
		loop.reverse()
	return loop


func _face(pen: SurfaceTool, loop: PackedVector2Array, z: float, tint: Color, back := false) -> void:
	var indices := Geometry2D.triangulate_polygon(loop)
	for i in range(0, indices.size(), 3):
		var a := loop[indices[i]]
		var b := loop[indices[i + 1]]
		var c := loop[indices[i + 2]]
		if back:
			_tri(pen, Vector3(a.x,a.y,z), Vector3(c.x,c.y,z), Vector3(b.x,b.y,z), tint)
		else:
			_tri(pen, Vector3(a.x,a.y,z), Vector3(b.x,b.y,z), Vector3(c.x,c.y,z), tint)


# Cast cheek with a narrow rolled edge on both faces, including the
# concave throat between the fixed anvil and the moving comb.
func _cast(xy: Array, z: float, half: float, bevel: float, tint: Color) -> void:
	var loop := _path(xy)
	var lip := PackedVector2Array()
	for i in loop.size():
		var p := loop[i]
		var u := loop[i - 1].direction_to(p)
		var v := p.direction_to(loop[(i + 1) % loop.size()])
		lip.append(p + Vector2(-u.y-v.y, u.x+v.x) * bevel / (1. + u.dot(v)))
	_face(_metal, lip, z + half, tint)
	_face(_metal, lip, z - half, tint, true)
	for i in loop.size():
		var a := loop[i - 1]
		var b := loop[i]
		var c := lip[i]
		var d := lip[i - 1]
		var lo := z - half + bevel
		var hi := z + half - bevel
		_quad(_metal, Vector3(a.x,a.y,lo), Vector3(b.x,b.y,lo),
				Vector3(b.x,b.y,hi), Vector3(a.x,a.y,hi), _casting)
		_quad(_metal, Vector3(a.x,a.y,hi), Vector3(b.x,b.y,hi),
				Vector3(c.x,c.y,z+half), Vector3(d.x,d.y,z+half), _edge)
		_quad(_metal, Vector3(d.x,d.y,z-half), Vector3(c.x,c.y,z-half),
				Vector3(b.x,b.y,lo), Vector3(a.x,a.y,lo), _brass)


func _pin(a: Vector3, b: Vector3, radius: float, tint: Color, sides := 10) -> void:
	var axis := a.direction_to(b)
	var u := axis.cross(Vector3.UP if absf(axis.y) < .9 else Vector3.RIGHT).normalized() * radius
	var v := axis.cross(u)
	var p := u
	for i in range(1, sides + 1):
		var angle := TAU * i / sides
		var q := u * cos(angle) + v * sin(angle)
		_quad(_metal, a+p, a+q, b+q, b+p, tint)
		_tri(_metal, a, a+q, a+p, tint)
		_tri(_metal, b, b+p, b+q, tint)
		p = q


func _ring(pen: SurfaceTool, at: Vector3, size: Vector2, width: float, ink: Color, steps := 24) -> void:
	var outer := Vector3(size.x, size.y, 0)
	var inner := outer - Vector3(width, width, 0)
	var last := Vector3.RIGHT
	for i in range(1, steps + 1):
		var a := TAU * i / steps
		var next := Vector3(cos(a),sin(a),0)
		_quad(pen, at+last*outer, at+next*outer, at+next*inner, at+last*inner, ink)
		last = next


func _stripe(pen: SurfaceTool, a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var side := Vector3.BACK.cross(a.direction_to(b)) * (.5 * width)
	_quad(pen, a-side, b-side, b+side, a+side, tint)


func _number(at: Vector3, scale: float, angle: float, ink: Color) -> void:
	var prior := _frame
	_frame = prior * Transform3D(Basis(Vector3.BACK, angle), at)
	_frame.basis = _frame.basis.scaled(Vector3.ONE * scale)
	_ring(_paint, Vector3(-7,0,0), Vector2(6,10), 3.2, ink, 16)
	_face(_paint, _path([1,9, 5,10, 10,10, 13,7, 13,3, 10,0, 13,-2, 13,-7,
			10,-10, 4,-10, 1,-8, 2,-5, 5,-7, 9,-7, 10,-5, 9,-2, 5,-1, 5,2,
			9,3, 10,5, 9,7, 5,7, 2,6]), 0, ink)
	_frame = prior


func _screw(at: Vector3, radius: float, angle: float) -> void:
	_pin(at, at+Vector3.BACK*2., radius, _edge, 12)
	var dir := Vector3(cos(angle), sin(angle), 0) * radius * .81
	var top := at + Vector3.BACK * 2.45
	_stripe(_paint, top-dir, top+dir, radius*.35, INK)


func _body(worn: bool) -> void:
	_cast([-77,0, -35,0, -23,10, 38,10, 52,0, 68,0, 75,7, 75,18, 55,27,
			33,49, 31,62, 41,71, 68,78, 68,88, -19,88, -24,115, -35,130,
			-58,135, -74,119, -77,91, -86,66, -86,11], 0, 24, 3, _brass)
	# Dark enamel around the service plate and a folded heel lip.
	_face(_paint, _path([-78,12, -35,12, -24,25, -24,75, -36,87, -64,87,
			-81,65, -81,20]), 24.5, Color("224745") if worn else JADE)
	_pin(Vector3(-51,51,24), Vector3(-51,51,27), 30, _casting, 24)
	_pin(Vector3(-51,51,27), Vector3(-51,51,29), 28, _edge, 24)
	_pin(Vector3(-51,51,29), Vector3(-51,51,30), 25.5, INK, 24)
	_ring(_metal, Vector3(-51,51,30.45), Vector2(23,23), 1.25, _brass)
	_number(Vector3(-51,51,30.9), 1.29, 0., IVORY)
	_screw(Vector3(-72,18,24.5), 3.6, .4)
	_screw(Vector3(-33,18,24.5), 3.6, -.7)
	_stripe(_metal, Vector3(-65,18,25), Vector3(-40,18,25), 2.2, _brass)
	if worn:
		_face(_paint, _path([-80,69, -75,85, -69,92, -72,83]), 25, OXIDE)
		_face(_paint, _path([-82,14, -77,7, -56,5, -74,10]), 25, _edge)


func _join(pen: SurfaceTool, low: PackedVector3Array, high: PackedVector3Array, tint: Color) -> void:
	for j in low.size():
		_quad(pen, low[j-1], high[j-1], high[j], low[j], tint)


# Each cross section is (centre X, centre Y, palm radius). The ferrules
# and the rolled ends follow the bend of the handle.
func _grip(stations: Array[Vector3], colour: Color, worn: bool) -> void:
	var previous := PackedVector3Array()
	for i in stations.size():
		var p := stations[i]
		var delta := stations[mini(i+1,stations.size()-1)] - stations[maxi(0,i-1)]
		var side := Vector3(delta.y, -delta.x, 0).normalized()
		var ring := PackedVector3Array()
		for j in 12:
			var a := TAU * j / 12.
			ring.append(Vector3(p.x,p.y,0) + (side*cos(a) + Vector3.BACK*sin(a)*1.14) * p.z)
		if i == 0 or i == stations.size()-1:
			for j in ring.size():
				var mid := Vector3(p.x,p.y,0)
				if i == 0: _tri(_metal, mid, ring[j-1], ring[j], _casting)
				else: _tri(_metal, mid, ring[j], ring[j-1], _brass)
		if i > 0:
			if i < 3 or i >= stations.size()-2:
				_join(_metal, previous, ring, _edge if i == 2 or i == stations.size()-2 else _brass)
			else:
				_join(_paint, previous, ring, INK if i == 3 else colour)
				# Two narrow patches rubbed down to the metal by the thumb.
				if worn and i in [5, 7]:
					var j := 2 if i == 5 else 4
					var a := previous[j] + Vector3.BACK*.45
					var b := ring[j] + Vector3.BACK*.45
					var c := ring[j+1] + Vector3.BACK*.45
					_tri(_metal, a.lerp(b,.22), b, b.lerp(c,.42), _edge)
		previous = ring


func _handles(worn: bool) -> void:
	# Rear yoke carries the fixed palm grip. The other handle turns the
	# front rocker about the large pivot to press the comb straight down.
	_cast([-54,108, 45,108, 55,116, 52,126, 37,134, 29,151, 12,156,
			1,145, -16,136, -54,135], -13, 9, 2, _brass)
	_cast([-72,151, -69,126, -65,114, -54,104, -42,104, -23,112, 24,112,
			33,119, 33,128, 24,134, -25,134, -42,139, -53,158], 17, 11, 2.3, _brass)
	_grip([Vector3(-58,132,11), Vector3(-64,149,13), Vector3(-66,153,15),
			Vector3(-67,156,14), Vector3(-71,169,13), Vector3(-79,187,13),
			Vector3(-84,202,15), Vector3(-85,212,16), Vector3(-84,217,14),
			Vector3(-83,220,12), Vector3(-81,224,6)], JADE if not worn else Color("224745"), worn)
	_grip([Vector3(16,135,12), Vector3(24,149,14), Vector3(27,153,16),
			Vector3(29,156,15), Vector3(40,171,15), Vector3(54,188,17),
			Vector3(63,205,19), Vector3(65,215,18), Vector3(65,221,15),
			Vector3(65,225,12), Vector3(64,229,6)], _enamel, worn)
	_pin(Vector3(-62,154,0), Vector3(25,154,0), 3, STEEL)
	_pin(Vector3(-57,154,0), Vector3(-48,154,0), 9.5, _casting)
	_pin(Vector3(9,154,0), Vector3(22,154,0), 9.5, _casting)
	var last := PackedVector3Array()
	for i in 41:
		var a := TAU * i / 10.
		var radial := Vector3(0,cos(a),sin(a))
		var centre := Vector3(lerpf(-49.,10.,i/40.),154,0) + radial*7.2
		var wire := PackedVector3Array()
		for j in 5:
			var t := TAU * j / 5.
			wire.append(centre + (radial*cos(t) + radial.cross(Vector3.RIGHT)*sin(t))*1.85)
		if i > 0: _join(_metal, last, wire, STEEL)
		last = wire


func _movement() -> void:
	# Pivot, dark oil groove and slotted retaining screw.
	var hub := Vector3(-48,117,0)
	_pin(hub-Vector3.BACK*27, hub+Vector3.BACK*30, 19, _casting, 18)
	_pin(hub+Vector3.BACK*30, hub+Vector3.BACK*33, 16, _edge, 18)
	_pin(hub+Vector3.BACK*33, hub+Vector3.BACK*34, 12, INK, 16)
	_screw(hub+Vector3.BACK*34, 9.2, -.58)
	_stripe(_metal, Vector3(-22,123,28.4), Vector3(18,123,28.4), 7, _casting)
	_stripe(_metal, Vector3(-22,124,28.8), Vector3(12,124,28.8), 2, _edge)
	_pin(Vector3(22,123,-17), Vector3(22,123,30), 8, INK, 12)
	_screw(Vector3(22,123,30), 5.5, .66)
	# Stationary bed, rising die carrier and the six exposed cutters.
	_cast([-16,87, 65,87, 62,91.5, -16,91.5], 3, 19, 1, STEEL)
	_pin(Vector3(22,108,7), Vector3(22,131,7), 11, STEEL, 12)
	_cast([-10,105, 54,105, 54,111, 48,117, -4,117, -10,111], 7, 10, 1.5, _casting)
	for tooth: int in TEETH:
		var x := PAPER_X + FIRST + PITCH * tooth
		_pin(Vector3(x,97,8), Vector3(x,106,8), 2.65, STEEL, 8)
		_pin(Vector3(x,102,8), Vector3(x,106,8), 3.45, _brass, 8)


# The die cuts all the way through. Each cell spans exactly one pitch,
# leaving an unbroken paper bridge at the missing tooth.
func _perforations(paper: Color) -> void:
	for i in 7:
		var centre := Vector3(FIRST + PITCH*i, 10, 0)
		if i not in TEETH:
			_quad(_paint, centre+Vector3(-4,-4,0), centre+Vector3(4,-4,0),
					centre+Vector3(4,4,0), centre+Vector3(-4,4,0), paper)
			continue
		var last := Vector3.RIGHT
		var corner := centre + Vector3.RIGHT*4
		for j in range(1,9):
			var a := TAU * j / 8.
			var next := Vector3(cos(a),sin(a),0)
			var edge := centre + next * (4. / maxf(absf(next.x),absf(next.y)))
			_quad(_paint, corner, edge, centre+next*3.25, centre+last*3.25, paper)
			_quad(_paint, centre+last*3.25, centre+next*3.25,
					centre+next*2.65-Vector3.BACK*.6, centre+last*2.65-Vector3.BACK*.6, INK)
			corner = edge
			last = next


func _ticket(worn: bool) -> void:
	var paper := Color("f0d39d") if worn else IVORY
	var band := Color("ebb358") if worn else Color("ffd47b")
	# Fold over the front of the die, facing a viewer slightly above it.
	var sheet := Transform3D(Basis(Vector3.RIGHT,-.46), Vector3(PAPER_X,7,70))
	var left := sheet * Vector3(0,90,0)
	var span := Vector3.RIGHT * 106
	for point: Vector3 in [Vector3(PAPER_X,91,26), Vector3(PAPER_X,92,21), Vector3(PAPER_X,92,-12)]:
		_quad(_paint, left, left+span, point+span, point, band)
		left = point
	_frame = sheet
	_face(_paint, _path([0,6, 0,3, 3,0, 103,0, 106,3, 106,6]), 0, paper)
	_quad(_paint, Vector3(0,6,0), Vector3(6,6,0), Vector3(6,14,0), Vector3(0,14,0), paper)
	_perforations(paper)
	_quad(_paint, Vector3(62,6,0), Vector3(106,6,0), Vector3(106,14,0), Vector3(62,14,0), paper)
	_quad(_paint, Vector3(0,14,0), Vector3(106,14,0), Vector3(106,76,0), Vector3(0,76,0), paper)
	_quad(_paint, Vector3(0,76,0), Vector3(106,76,0), Vector3(106,90,0), Vector3(0,90,0), band)
	_stripe(_paint, Vector3(10,83,.5), Vector3(45,83,.5), 4, INK)
	for y in [66,57,48,39]:
		_stripe(_paint, Vector3(10,y,.5), Vector3(54,y,.5), 1.8, JADE)
		_stripe(_paint, Vector3(60,y,.5), Vector3(70,y,.5), 2, _brass)
	_stripe(_paint, Vector3(10,30,.5), Vector3(96,30,.5), 1.5, _brass)
	# Double rust-red impression from the wharf postcard.
	_ring(_paint, Vector3(80,31,1), Vector2(22,22), 2.5, RUST)
	_ring(_paint, Vector3(80,31,1), Vector2(17.5,17.5), 1.3, RUST)
	_number(Vector3(80,31,1), .88, .14, RUST)
	_frame = Transform3D.IDENTITY
