# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single removable exhibit on Vale's velvet pad. +Z faces the visitor.
const Goods = preload("counter_goods.gd")
static var _stands := {}


static func place(parent: Node3D, terrain: String) -> Node3D:
	if terrain not in ["island", "station"]:
		return null
	if not _stands.has(terrain):
		_stands[terrain] = Sample.new().bake(terrain)
	var stand := MeshInstance3D.new()
	stand.name = "HatStand"
	stand.mesh = _stands[terrain]
	stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stand.visibility_range_end = 24.
	stand.visibility_range_end_margin = 1.5
	parent.add_child(stand)
	return stand


class Sample extends Goods:
	# Use the lagoon's teak, lashings and canvas, and the orbital kit's
	# pearl cladding and dark steel. All dimensions are in millimetres.
	const TEAK := Color("86472b")
	const CORD := Color("f8d697")
	const CORAL := Color("f46b48")
	const PEARL := Color("e2e9e8")
	const STEEL := Color("516882")
	const NIGHT := Color("111c2a")
	const ICE := Color("84fffd")
	const AMBER := Color("ffae48")
	const O := Vector3.ZERO

	func bake(terrain: String) -> ArrayMesh:
		if terrain == "island":
			_lagoon()
		else:
			_orbit()
		# The right-hand vitrine is shallower than Wisp's full counter.
		# Face the brooch towards the centre aisle and keep the cut uniform.
		_beret(Y * 300, .0, .88)
		return _finish_mesh()

	func _lagoon() -> void:
		_hull()
		_turn(O, [[42,48],[43,68],[27,82],[22,224],[33,248],[71,265],
			[108,280],[124,299],[119,304],[0,304]], TEAK, K.WOOD)
		_turn(O, [[113,285],[122,291],[124,297]], K.GOLD, K.METAL)
		# Luff at the mast, with a belly towards the customer. A single
		# broad reef stripe follows the cut of the sail without an overlay.
		var last: Array[Vector3] = []
		for edge: Vector3 in [Vector3(-173,77,0), Vector3(-162,108,8), Vector3(-145,140,11),
				Vector3(-106,194,8), Vector3(-67,227,4), Vector3(-21,251,0)]:
			var row: Array[Vector3] = []
			for j in 5:
				var t := j * .25
				var p := Vector3(-13, edge.y, 0).lerp(edge, t)
				p.z += sin(PI * t) * (-edge.x - 13.) * .26
				row.append(p)
				if not last.is_empty() and j > 0:
					var dye := JADE if edge.y == 140 else K.BONE
					_face(last[j], last[j-1], row[j-1], row[j], dye)
			last = row
		_tube([Vector3(158,70,0), Vector3(86,139,9), Vector3(14,238,7)], [6], CORD, K.CLOTH)
		_turn(O, [[28,77],[31,82],[31,95],[24,99]], CORD, K.CLOTH, 12)
		# Tie the brim down on the windward side. The two loose ends turn
		# together, then separate as they clear the mooring line.
		var knot := Vector3(21,214,48)
		_tube([Vector3(115,304,76), Vector3(77,257,85), knot, Vector3(-10,225,12)],
			[12,10,13,10], CORAL, K.CLOTH)
		_streamer([knot,Vector3(70,206,70),Vector3(117,219,68),
			Vector3(160,215,49),Vector3(199,183,36)], CORAL)
		_streamer([knot,Vector3(57,174,66),Vector3(104,167,71),
			Vector3(144,142,62),Vector3(161,103,48)], Color("de4221"))
		_turn(knot, [[16,-16],[24,3],[20,17],[0,24]], CORAL, K.CLOTH, 10, Z)

	func _streamer(path: Array, dye: Color) -> void:
		var last := O
		for i in path.size():
			var p: Vector3 = path[i]
			var width := Y * (11 if i == 0 else 16)
			if i > 0:
				var a: Vector3 = path[i-1]
				var shade := dye.darkened(.19) if i == 3 else dye
				if i == path.size() - 1:
					var notch := p.lerp(a,.38)
					_face(a-last, p-width, notch, a, shade)
					_face(a, notch, p+width, a+last, shade)
				else:
					_face(a-last, p-width, p+width, a+last, shade)
			last = width

	# Rising bow and stern, with a flat keel seated on the velvet.
	func _hull() -> void:
		var last: Array[Vector3] = []
		for section in [[-194,14,94,62],[-150,69,70,25],[-76,101,54,0],
				[67,101,54,0],[145,73,71,22],[193,12,106,74]]:
			var x: float = section[0]
			var w: float = section[1]
			var h: float = section[2]
			var low: float = section[3]
			var row: Array[Vector3] = [Vector3(x,h,w),Vector3(x,h,-w),
				Vector3(x,h-12,-w),Vector3(x,low,-w*.6),Vector3(x,low,w*.6),Vector3(x,h-12,w)]
			if not last.is_empty():
				for i in 6:
					var j := (i + 1) % 6
					var dye: Color = [TEAK,K.HONEY,JADE,WALNUT,JADE,K.HONEY][i]
					_face(last[i], row[i], row[j], last[j], dye, K.WOOD if i == 0 else K.ENAMEL)
			if last.is_empty() or x == 193:
				_face(row[0], row[1], row[2], row[5], K.HONEY, K.ENAMEL)
				_face(row[5], row[2], row[3], row[4], BRASS, K.METAL)
			last = row

	func _orbit() -> void:
		# The station's circular deck and blue perimeter guide. The breaks
		# between the two outer ribs and the central spindle stay open.
		_turn(O, [[133,0],[150,10],[150,27],[134,42,STEEL],[76,48],[56,68],
			[33,82],[23,107],[23,211],[42,238],[95,258],[125,280],[132,301],[0,301]],
			NIGHT, K.ENAMEL, 20)
		_turn(O, [[149,15],[152,16],[152,25],[149,26]], ICE, K.LIT, 20)
		_turn(O, [[87,42],[74,58],[48,72]], PEARL, K.ENAMEL)
		_turn(O, [[37,234],[46,237],[95,253],[126,279],[130,289],[125,289]], STEEL, K.METAL, 20)
		_turn(O, [[127,287],[135,288],[135,296],[129,297]], ICE, K.LIT, 20)
		for side: float in [-1., 1.]:
			_lock(side)
		# A third small lamp on the axle between the two seated magnets.
		var hub := Vector3(0,90,45)
		_turn(hub, [[33,-27],[39,-9],[34,6],[0,6]], STEEL, K.METAL, 12, Z)
		_turn(hub, [[20,6],[15,12],[0,12]], AMBER, K.LIT, 12, Z)

	func _lock(side: float) -> void:
		var rib: Array[Vector3] = []
		for p in [[15,57],[61,40],[189,171],[164,221],[123,212]]:
			rib.append(Vector3(p[0] * side,p[1],-36))
		_press(rib, Z * 72, PEARL, K.ENAMEL, [STEEL,STEEL,PEARL,STEEL,SILVER])
		var jaw: Array[Vector3] = []
		for p in [[118,199],[162,183],[181,252],[169,308],[127,308],[108,269]]:
			jaw.append(Vector3(p[0] * side,p[1],-49))
		_press(jaw, Z * 98, STEEL, K.METAL, [NIGHT,PEARL,SILVER,NIGHT,STEEL,NIGHT])
		var pivot := Vector3(side * 147,199,50)
		_turn(pivot, [[41,-23],[45,0],[37,13],[29,14,STEEL],[0,14]], NIGHT, K.ENAMEL, 12, Z)
		_turn(pivot, [[24,14],[20,21],[0,22]], AMBER, K.LIT, 12, Z)
		var cap := Vector3(side * 145, 278, 51)
		_stroke(cap - X * 21, cap + X * 21, Y * 9, PEARL, K.ENAMEL)
