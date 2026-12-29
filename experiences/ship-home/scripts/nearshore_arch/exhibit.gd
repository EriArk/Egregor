# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rusk's three wall patterns. Route the foundry's faces straight to Household
## so no armory nodes, animated parts or separate mesh surfaces are needed.
const K = preload("joinery.gd")
const Art = preload("../armory_art/model.gd")
const Stock = Art.Workshop
const Edge = Art.Edge
const Gun = Art.Gun
const Optic = Art.Optic
const Z := Vector3.BACK
const RAIL := Color("16454e")

class Press:
	var k: K
	var pose: Transform3D
	var seated := false

	# Use stock pigments without allocating the hand-held weapon shader.
	# Lift the receiver and stock off the nearly black cloth backing.
	static func pigments(paint: Color) -> PackedColorArray:
		var dye := PackedColorArray()
		for code: String in Stock.RGB:
			dye.append(Color(code))
		dye[Stock.PAINT] = paint
		dye[Stock.GUN] = Color("556972")
		dye[Stock.SEA] = Color("356979")
		return dye

	func hang(item, sku: String, origin: Vector3, tilt: float, scale: float, style: Dictionary) -> void:
		var flat := Basis(Z,tilt)*Basis(Vector3.UP,-PI*.5)
		pose = Transform3D(flat.scaled(Vector3.ONE*scale),origin)
		seated = false
		item.press = self
		item.begin(sku,Art._style(sku,style))
		item.make()
		item.part("Harness")
		item.hanger()
		var a: Vector3 = pose*item.marks.Mount
		var b: Vector3 = pose*item.marks.Mount2
		var end := (b-a).normalized()*.054
		k.beam(a-end-Z*.041,b+end-Z*.041,.074,.046,RAIL,K.ENAMEL)
		for foot: Vector3 in [a,b]:
			k.rod(foot-Z*.024,foot,.046,K.CU,K.METAL,.038,8)

	func put(item: Stock, a: Vector3, b: Vector3, c: Vector3, tint: int, d: Vector3) -> void:
		# Suspension precedes the first cut. Seat the rear pads on the rail
		# while retaining the grip as the layout datum in the wall plane.
		if not seated:
			var foot: Vector3 = item.marks.Mount
			pose.origin -= pose.basis.x*foot.x
			seated = true
		var n := item.frame.basis*(b-a).cross(c-a)
		if n.length_squared() < 1e-20 or (n.x < 0. and n.y == 0. and n.z == 0.):
			return
		var finish := K.METAL
		match tint:
			Stock.WOOD: finish = K.WOOD
			Stock.LEATHER,Stock.CORD,Stock.RUBBER,Stock.LINEN: finish = K.CLOTH
			Stock.BONE,Stock.PAINT,Stock.SEA,Stock.OXBLOOD,Stock.JADE: finish = K.ENAMEL
			Stock.GLASS,Stock.QUARTZ,Stock.AMBER: finish = K.GLASS
		# Raw cuts are in weapon coordinates. Only the tool frame (e.g. each
		# plasma vane) applies here, the animation pivot cancels at rest.
		var t := pose*item.frame
		k.face(t*a,t*b,t*c,t*(c if d == Vector3.INF else d),item.colors[tint],finish)

# Keep the catalog profiles, bevels, inlays and fittings. Use fewer radial
# segments at wall scale. Only the brass strip of each maker's mark reads
# at this distance. There are no active readouts or field on the rack.
class Blade extends Edge:
	var press: Press

	func palette(paint: Color, _finish: String) -> void:
		colors = Press.pigments(paint)

	func cartouche(c: Vector3, length := .064, _vertical := false) -> void:
		block(c,Vector3(.003,length,.015),BRASS,0.)

	func face(a: Vector3, b: Vector3, c: Vector3, tint: int, d := Vector3.INF) -> void:
		press.put(self,a,b,c,tint,d)

	func rod(a: Vector3, b: Vector3, radius: float, tint: int, n := 10, end := -1., _bevel := 0.) -> void:
		super.rod(a,b,radius,tint,mini(n,6),end)

	func hoop(c: Vector3, normal: Vector3, radius: float, section: float, tint: int,
			oval := 1., n := 20, facets := 6) -> void:
		super.hoop(c,normal,radius,section,tint,oval,mini(n,8),mini(facets,4))

class Rifle extends Gun:
	var press: Press

	func palette(paint: Color, _finish: String) -> void:
		colors = Press.pigments(paint)

	func cartouche(c: Vector3, length := .064, _vertical := false) -> void:
		block(c,Vector3(.003,.015,length),BRASS,0.)

	func face(a: Vector3, b: Vector3, c: Vector3, tint: int, d := Vector3.INF) -> void:
		press.put(self,a,b,c,tint,d)

	func rod(a: Vector3, b: Vector3, radius: float, tint: int, n := 10, end := -1., _bevel := 0.) -> void:
		super.rod(a,b,radius,tint,mini(n,6),end)

	func tube(a: Vector3, b: Vector3, outer: float, inner: float, tint: int, n := 14,
			flare := 1., oval := 1.) -> void:
		super.tube(a,b,outer,inner,tint,mini(n,6),flare,oval)

	func block(c: Vector3, size: Vector3, tint: int, bevel := .002) -> void:
		super.block(c,size,tint,0. if size[size.min_axis_index()] < .024 else bevel)

	func instruments(_field := false) -> void:
		pass

class Plasma extends Optic:
	var press: Press

	func palette(paint: Color, _finish: String) -> void:
		colors = Press.pigments(paint)

	func cartouche(c: Vector3, length := .064, _vertical := false) -> void:
		block(c,Vector3(.003,.015,length),BRASS,0.)

	func face(a: Vector3, b: Vector3, c: Vector3, tint: int, d := Vector3.INF) -> void:
		if _part != "Field":
			press.put(self,a,b,c,tint,d)

	func rod(a: Vector3, b: Vector3, radius: float, tint: int, n := 10, end := -1., _bevel := 0.) -> void:
		super.rod(a,b,radius,tint,mini(n,6),end)

	func hoop(c: Vector3, normal: Vector3, radius: float, section: float, tint: int,
			oval := 1., n := 20, facets := 6) -> void:
		super.hoop(c,normal,radius,section,tint,oval,mini(n,10),mini(facets,4))

	func instruments(_field := false) -> void:
		pass

static func mount(k: K, board: Vector3) -> void:
	var press := Press.new()
	press.k = k
	var steel := board+Vector3(-.863,0,.134)
	var arms := board+Vector3(.603,0,.139)
	k.box(arms-Z*.036,Vector3(.099,1.035,.072),RAIL,K.ENAMEL)
	press.hang(Blade.new(),"greatsword",steel+Vector3(-.343,-.468,0),.108,1.,
		{"pose":"case","color":"cb8e4e"})
	press.hang(Blade.new(),"greatsword",steel+Vector3(-.047,-.223,0),-.206,1.,
		{"pose":"wall","grip":"inlay","color":"cb8e4e"})
	press.hang(Rifle.new(),"rifle",arms+Vector3(-.254,.313,0),.098,1.72,
		{"pose":"wall","grip":"inlay","color":"d6e8de","mods":["sight"]})
	press.hang(Plasma.new(),"plasma",arms+Vector3(-.211,-.506,0),-.079,1.76,
		{"pose":"wall","grip":"inlay","color":"d35b39"})
