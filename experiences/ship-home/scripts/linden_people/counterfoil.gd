# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An old trial slip, independent of the live destination board. Mount after
## the operator is in place, in the launch's local frame, looking aft (+Z).
const Trial = preload("../orchard_passage.gd")
const Line = Trial.Line
const Punch = preload("../bazaar_stamp/keepsake.gd")
const Bench = preload("../bazaar_stamp/counter_goods.gd")
const MOUNT := Vector3(-1.24, .92, -3.035)
static var _stock: ArrayMesh


static func mount(ferry: Node3D) -> Node3D:
	if not is_instance_valid(ferry) or ferry.get("line_id") not in [Line.IRIS, Line.LINK]:
		return null
	var seat := ferry.get("operator_seat") as Node3D
	if not is_instance_valid(seat) or seat.get_parent() != ferry or not seat.visible or seat.get_child_count() == 0:
		return null
	if ferry.get("line_id") == Line.LINK:
		var ship = ferry.get("home")
		if not ship or ship.flight.avionics.world.corridor not in Line.PLANS:
			return null
	var existing := ferry.get_node_or_null("TrialCounterfoil") as MeshInstance3D
	if existing:
		return existing
	if not _stock:
		_stock = Slip.new().make()
	var frame := MeshInstance3D.new()
	frame.name = "TrialCounterfoil"
	frame.mesh = _stock
	frame.position = MOUNT
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.visibility_range_end = 9.
	frame.visibility_range_end_margin = .5
	ferry.add_child(frame)
	return frame


class Slip extends Bench:
	# Millimetres. The wall ends at x=-1875, the desk starts at -625,
	# and the illuminated current-service panel starts at y=1290.
	const INK := Color("183537")
	const AGED := Color("995b35")
	const STOCK := Color("ffe7b0")
	const RULE := Color("985431")
	const PITCH := 106.
	const SEAM := -122.
	const UP_SLIP := Vector3(0,1,-.18)
	const FRONT := Vector3(0,.18,1)
	const STUB := Color("f5c777")

	func make() -> ArrayMesh:
		_frame()
		_sheet_face()
		_counterfoil()
		return _finish_mesh()

	func _plate(w: float, h: float, cut: float, z: float, depth: float, dye: Color, kind: int) -> void:
		var rim: Array[Vector3] = []
		for p in [[-w+cut,-h],[w-cut,-h],[w,-h+cut],[w,h-cut],
				[w-cut,h],[-w+cut,h],[-w,h-cut],[-w,-h+cut]]:
			rim.append(Vector3(p[0],p[1],z))
		_press(rim, Z * depth, dye, kind)

	func _frame() -> void:
		_plate(552,309,46,0,21,WALNUT,K.WOOD)
		_plate(547,303,43,20,16,BRASS,K.METAL)
		_plate(519,275,31,35,11,Punch.JADE,K.ENAMEL)
		_plate(479,243,17,45,5,INK,K.ENAMEL)
		# Folded brass shade. Only the undersurface and its lip glow.
		var shade: Array[Vector3] = []
		for p in [[265,32],[274,102],[292,124],[309,118],[330,32]]:
			shade.append(Vector3(-268,p[0],p[1]))
		_press(shade, X * 536, AGED, K.METAL)
		_stroke(Vector3(-245,267,95),Vector3(245,267,95),Vector3(0,7,-12),Color("ffcb85"),K.LIT)
		# Spring clip bites into the top of the sheet.
		_turn(Vector3(-136,225,73), [[0,0],[21,0],[21,272],[0,272]], BRASS, K.METAL, 12, X)
		_detail = true
		for side: float in [-1.,1.]:
			_stroke(Vector3(97*side,262,46),Vector3(97*side,208,72),X*18,AGED,K.METAL)
			for y: float in [-270.,270.]:
				var post := Vector3(515*side,y,36)
				_turn(post, [[14,0],[12,7],[0,9]], K.GLINT, K.METAL, 8, Z)
				_stroke(post+Vector3(-8,-5,10),post+Vector3(8,5,10),Y*2.5,WALNUT)
		_detail = false

	func _sheet_face() -> void:
		# Two printed calls around a whole, unmarked line. The old through
		# journey stays the same whichever way Iris or Linden is travelling.
		_face(Vector3(-462,SEAM,60),Vector3(462,SEAM,60),Vector3(462,157,60),Vector3(-462,157,60),STOCK)
		_face(Vector3(-462,157,60),Vector3(462,157,60),Vector3(399,220,60),Vector3(-462,220,60),STOCK)
		_face(Vector3(399,220,60),Vector3(399,157,78),Vector3(462,157,60),Vector3(462,157,60),K.HONEY)
		for y: float in [-8.,106.]:
			_stroke(Vector3(-462,y,64), Vector3(462,y,64), Y*5, RULE)
		_stroke(Vector3(-309,-119,65),Vector3(-309,217,65),X*4,AGED)
		_stop(Trial.ORCHARD,163.)
		_stop(Trial.ATOLL,-65.)

	func _stop(site: int, y: float) -> void:
		var stamp := Vector3(-387,y,62)
		_turn(stamp, [[46,0],[43,4],[0,4]], Punch.JADE, K.CLOTH, 16, Z)
		if site == Trial.ORCHARD:
			_turn(stamp - Y*5, [[24,5],[0,6]], Color("ff994e"), K.CLOTH, 12, Z)
			_face(stamp+Vector3(-3,17,8),stamp+Vector3(5,31,8),stamp+Vector3(24,31,8),
				stamp+Vector3(14,19,8),K.APPLE)
		else:
			_turn(stamp + Y*12, [[15,5],[0,6]], K.GLINT, K.CLOTH, 12, Z)
			for offset: int in [-19,-6]:
				_stroke(stamp+Vector3(-26,offset,8),stamp+Vector3(26,offset,8),Y*4,K.MILK)
		# Bake the same face as the ship's engraved legends. No Label3D,
		# separate material or live translation attached to the paper.
		var letters := TextMesh.new()
		letters.font = ThemeDB.fallback_font
		letters.font_size = 48
		letters.depth = 0.
		letters.curve_step = 1.5
		letters.text = Trial.R.CONTACTS[site].name
		var bounds := letters.get_aabb()
		if bounds.size.x <= 0. or bounds.size.y <= 0.:
			return
		var fit := minf(652. / bounds.size.x, 79. / bounds.size.y)
		var centre_y := bounds.get_center().y
		var arrays := letters.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: Variant = arrays[Mesh.ARRAY_INDEX]
		var start := _sheet.vertices.size()
		for p in points:
			_vertex(Vector3(-270+(p.x-bounds.position.x)*fit, y+(p.y-centre_y)*fit,65),
				Z, INK, K.CLOTH)
		var indexed: bool = ids != null and not ids.is_empty()
		var count: int = ids.size() if indexed else points.size()
		for i in count:
			var index: int = start + (ids[i] if indexed else i)
			_sheet.indices.append(index)
			_far.append(index)

	# The stub folds out from the ruled page. Positive X runs from left
	# to right for a passenger looking down the aisle towards the bow.
	func _counterfoil() -> void:
		var fold := Vector3(0,SEAM,60)
		var edge := fold - UP_SLIP * PITCH
		var left := -427.
		var right := left + 7. * PITCH
		_face(edge-X*454,edge+X*left,fold+X*left,fold-X*462,STUB)
		_face(edge+X*right,edge+X*454,fold+X*462,fold+X*right,STUB)
		for i in 7:
			var centre := fold + X * (left + (i+.5)*PITCH) - UP_SLIP * (PITCH*.5)
			# A dark backplate is visible through the six actual openings.
			# The missing second tooth leaves its printed circle unbroken.
			_annulus(centre, 0, 36, STUB)
			_annulus(centre, 36, 26, AGED)
			if i in Punch.TEETH:
				_annulus(centre, 26, 23, RULE, 6.)
			else:
				_annulus(centre, 26, 0, STOCK)
		_stroke(fold-X*461+Z*3,fold+X*461+Z*3,Y*4,AGED)
		_seal(fold + X*386 - UP_SLIP*53)

	func _annulus(o: Vector3, outer: float, inner: float, dye: Color, depth := .0) -> void:
		var first := _sheet.vertices.size()
		var normal := FRONT.normalized()
		for radius: float in [outer,inner]:
			if radius == 0 and inner == 0:
				_vertex(o, normal, dye, K.CLOTH)
				break
			for i in 16:
				var a := TAU*i/16.
				var ray := X*cos(a) + UP_SLIP*sin(a)
				# Intersect the outer ray with the cell edges. The diagonal
				# vertices remain at the corners even on the coarse mesh.
				var r := radius if radius > 0 else PITCH*.5/maxf(absf(ray.x),absf(ray.y))
				var inset := depth if radius == inner else .0
				_vertex(o + ray*r - Z*inset, normal, dye, K.CLOTH)
		_join(first, first+16, 16, false, inner == 0)

	func _seal(o: Vector3) -> void:
		# A retired paper record with the old ferry stamp, no arrow or clock.
		var axis := FRONT.normalized()
		_face(o-X*25+axis*3,o-X*31-UP_SLIP*86+axis*3,o+X*6-UP_SLIP*68+axis*3,o+X*18+axis*3,WINE)
		_turn(o, [[42,1],[47,10],[40,18],[34,15],[0,15]], Punch.RUST, K.ENAMEL, 16, axis)
		_detail = true
		var ink := o + axis * 18
		_face(ink-X*27,ink-X*15-UP_SLIP*13,ink+X*16-UP_SLIP*13,ink+X*27,K.GLINT)
		_stroke(ink-X*14+UP_SLIP*9,ink+X*14+UP_SLIP*9,UP_SLIP*6,K.GLINT)
		_detail = false
