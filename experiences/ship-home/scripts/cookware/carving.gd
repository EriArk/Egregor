# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Broad cut surfaces. Only the whole piece is repainted by the frying pan.
const Sections := preload("sections.gd")
const MILK := Color("fff1cf")
const RICE := Color("ffdaad")
const YOLK := Color("ffac24")


static func joint(m: Sections, fish: bool) -> void:
	# The fillet narrows toward +X, as in the cookbook. The flat upper
	# face supports the marks and citrus even when the pan is inverted.
	var outline := PackedVector2Array([
		Vector2(-88,-4),Vector2(-81,-30),Vector2(-63,-46),Vector2(-33,-54.5),
		Vector2(2,-53),Vector2(39,-48),Vector2(65,-43),Vector2(82,-31),
		Vector2(88,-12),Vector2(82,5),Vector2(61,21),Vector2(25,38),
		Vector2(-6,49),Vector2(-39,54.5),Vector2(-65,48),Vector2(-82,30)])
	if not fish:
		outline = PackedVector2Array([
			Vector2(-88,1),Vector2(-79,-28),Vector2(-62,-42),Vector2(-35,-46),
			Vector2(-8,-43),Vector2(15,-50),Vector2(42,-54.5),Vector2(66,-46),
			Vector2(84,-23),Vector2(88,7),Vector2(78,32),Vector2(49,48),
			Vector2(19,54.5),Vector2(-13,51),Vector2(-38,43),Vector2(-68,37),Vector2(-82,24)])
	m.frame.basis = Basis.from_scale(Vector3(1./176.,1./32.,1./109.))
	var white := Color.WHITE
	m.loft(outline,[Vector2(.81,-16),Vector2(.96,-11),Vector2(1,5),Vector2(.98,12),Vector2(.90,16)],
		[white,white,white,white,white])


static func marks(m: Sections, fish: bool) -> void:
	# Seven chevrons across the grain of the fish or diagonal grill marks.
	var ink := RICE if fish else Color("602d23")
	for i in range(-3,4):
		var half := 39.-1.65*i*i
		var drift := -3.*i if fish else 0.
		var bend := 5. if fish else 0.
		var skew := 0. if fish else half*.21
		m.frame = Transform3D(Basis.IDENTITY,Vector3(17*i,26,drift))
		var line := PackedVector2Array([Vector2(skew-2,-half),Vector2(skew+2,-half),
			Vector2(bend+3,0),Vector2(-skew+2,half),Vector2(-skew-2,half),Vector2(bend-3,0)])
		# A strip follows the elbow without spanning the inside of the V.
		for j in 3:
			var row := m.points.size()
			var left := line[(6-j)%6]
			var right := line[j+1]
			m.vertex(Vector3(left.x,-.6,left.y),ink.darkened(.16))
			m.vertex(Vector3((left.x+right.x)*.5,2.1,left.y),ink)
			m.vertex(Vector3(right.x,-.6,right.y),ink.darkened(.16))
			if j: m.bridge(row-3,row,3)
			if j==0: m.triangle(row,row+2,row+1)
			if j==2: m.triangle(row,row+1,row+2)
	if not fish: return
	m.frame = Transform3D(Basis.IDENTITY,Vector3(45,26,-19))
	m.loft(Sections.oval(23,23,24),[Vector2(.91,0),Vector2(1,1.2),Vector2(1,5),
		Vector2(.95,6),Vector2(.88,6)],[YOLK,YOLK,YOLK,YOLK,MILK])
	var wedge := PackedVector2Array([Vector2(-9,0),Vector2(5,-5.5),Vector2(6,0),Vector2(5,5.5)])
	for i in 8:
		var axis := Basis(Vector3.UP,-TAU*i/8.)
		m.frame = Transform3D(axis,Vector3(45,26,-19)+axis*Vector3(12,0,0))
		m.loft(wedge,[Vector2(1,5.8),Vector2(.92,6.8)],[YOLK,YOLK.lightened(.22)])


static func slices(m: Sections, meat: bool) -> void:
	var crust := Color("743227") if meat else Color("e28e32")
	var center := Color("b95139") if meat else Color("ffcf60")
	# A rib has a tapered end and a band of seared fat. Tamago has a
	# squared fold with a second golden seam inside the exposed cut.
	var strip := PackedVector2Array([Vector2(-9,-29),Vector2(-7,-38),Vector2(0,-44),
		Vector2(7,-40),Vector2(9,-19),Vector2(7,4),Vector2(9,22),
		Vector2(8,35),Vector2(4,42),Vector2(-5,44),Vector2(-9,32),Vector2(-8,11)])
	var roll := PackedVector2Array([Vector2(-9,-33),Vector2(-7,-41),Vector2(-2,-44),
		Vector2(5,-43),Vector2(9,-37),Vector2(9,34),Vector2(6,42),Vector2(0,44),
		Vector2(-6,42),Vector2(-9,36)])
	for i in 6:
		var k := i-2.5
		var reach := 1.-.037*(k*k-.25) if meat else 1.
		var shift := 4.*sin(1.5*i)*absf(k)/2.5 if meat else 0.
		var tilt := Basis(Vector3.BACK,-.28)
		m.frame = Transform3D(tilt*Basis.from_scale(Vector3(1,1,reach)),Vector3(k*20.,11,shift))
		if meat:
			m.loft(strip,[Vector2(.91,-13),Vector2(1,-9),Vector2(1,9),Vector2(.94,12),
				Vector2(.80,13),Vector2(.69,13.4),Vector2(.52,13.6)],
				[crust.darkened(.22),crust,crust,crust.darkened(.14),
				Color("e29362"),center.lightened(.11),center])
		else:
			m.loft(roll,[Vector2(.91,-13),Vector2(1,-10),Vector2(1,9),Vector2(.94,12),
				Vector2(.82,13),Vector2(.62,13.5),Vector2(.47,12.6),Vector2(.35,13.6)],
				[crust,crust,crust,crust.darkened(.14),center,center.lightened(.2),crust,center])


static func half_egg(m: Sections) -> void:
	var white := Sections.oval(29.5,22.5,20)
	for i in white.size():
		white[i].y *= 1.-.14*white[i].x/29.5
	m.loft(white,[Vector2(.39,-9.5),Vector2(.83,-5),Vector2(1,2),Vector2(.99,7),
		Vector2(.91,8.8),Vector2(.58,8.8)],[MILK.darkened(.16),MILK.darkened(.08),MILK,MILK,MILK,RICE])
	m.frame.origin = Vector3(-2,0,0)
	m.loft(Sections.oval(13.5,12.5,16),[Vector2(1,8.5),Vector2(.95,12),
		Vector2(.71,15),Vector2(.33,16)],[YOLK.darkened(.19),YOLK,YOLK,YOLK.lerp(RICE,.52)])
