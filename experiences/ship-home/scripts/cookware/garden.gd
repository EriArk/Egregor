# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Sections := preload("sections.gd")
const SAGE := Color("66a54a")
const PEPPER := Color("db4637")


## A folded blade, with a raised rib and a continuous darker underside.
## Salt, stir, prep and final plating all use the same leaf sections.
static func leaves(m: Sections, count: int, lettuce: bool) -> void:
	var length := 82. if lettuce else 42.
	var span := 25.5 if lettuce else 10.
	var widths := PackedFloat32Array([.31,.74,.89,1.,.76] if lettuce else [.35,.73,1.,.85,.45])
	for i in count:
		var a := TAU*i/count
		var tone := SAGE if i%2 else Color("93c947")
		if lettuce: tone = Color("70aa39") if i%2 else Color("96c95c")
		var start := 11. if lettuce else -2.
		var base := -7. if lettuce else -4.+i%3
		var height := 24.+3.*cos(i*2.) if lettuce else 9.
		var axis := Basis(Vector3.UP,-a)
		m.frame = Transform3D(axis,axis*Vector3(start,base,0))
		var stem := m.vertex(Vector3.ZERO,tone.darkened(.24))
		for j in 5:
			var t := (j+1.)/6.
			var x := length*t
			var y := height*(t*t if lettuce else t)
			var z := span*.15*sin(i+PI*t)
			var w: float = widths[j]*span
			var fold := w*(.32 if lettuce else .17)
			var twist := w*.19*cos(i*3.+j*1.6)
			var tint := tone.darkened(.22*(1.-t))
			var row := m.points.size()
			var left := Vector3(x,y+fold+twist,z+w)
			var right := Vector3(x,y+fold-twist,z-w)
			if lettuce:
				left.x += 4.*sin(2.7*j+i)
				right.x += 4.*sin(2.7*j-i)
			m.vertex(left,tint.lightened(.13))
			m.vertex(Vector3(x,y,z+w*.36),tint)
			m.vertex(Vector3(x,y+fold*.49,z),tint.lightened(.32))
			m.vertex(Vector3(x,y,z-w*.36),tint)
			m.vertex(right,tint.lightened(.13))
			m.vertex(right-Vector3.UP*1.4,tint.darkened(.13))
			m.vertex(Vector3(x,y-2.,z),tint.darkened(.26))
			m.vertex(left-Vector3.UP*1.4,tint.darkened(.13))
			if j == 0: m.fan(stem,row,8,true)
			else: m.bridge(row-8,row,8)
		var tip := m.vertex(Vector3(length,height,0),tone.lightened(.14))
		m.fan(tip,tip-8,8)


static func salad(m: Sections, tomato: bool) -> void:
	# Keep the cut faces on the original tilt. A straight inner wall and
	# curved rind distinguish a tomato wedge from a cucumber wheel.
	var outline := PackedVector2Array([Vector2(-16,-15),Vector2(-11,-18),Vector2(3,-19),
		Vector2(12,-14),Vector2(18,-6),Vector2(19,4),Vector2(15,12),Vector2(7,18),
		Vector2(-3,19),Vector2(-12,17),Vector2(-16,14)])
	if not tomato: outline = Sections.oval(19,19,16)
	var skin := PEPPER if tomato else SAGE
	var flesh := Color("fc9a6a") if tomato else Color("d1e497")
	for i in (3 if tomato else 6):
		var x := 36.*(i-1) if tomato else 20.*(i-2.5)
		var pose := Transform3D(Basis(Vector3.BACK,.24),Vector3(x,19+i*1.4,8*cos(i)))
		m.frame = pose
		m.loft(outline,[Vector2(.90,-5),Vector2(1,-4),Vector2(1,4),Vector2(.94,5.3),
			Vector2(.81,5.6),Vector2(.58,6.3)],[skin.darkened(.2),skin,skin,skin,flesh,flesh])
		for j in (2 if tomato else 3):
			var a := (j-.5)*1.72 if tomato else j*TAU/3.
			var at := Vector3(7*cos(a),6.,7*sin(a))
			m.frame = pose*Transform3D(Basis(Vector3.UP,-a),at)
			var tint := PEPPER if tomato else Color("fff1cf")
			var core := Sections.oval(5.9 if tomato else 3.5,3.8 if tomato else 1.8,8)
			m.loft(core,[Vector2(1,0),Vector2(.83,1.1),Vector2(.45,1.7)],
				[tint.darkened(.14),tint,tint.lightened(.24)])


static func chips(m: Sections, wakame: bool) -> void:
	var edge := PackedVector2Array([Vector2(-7,-2),Vector2(-4,-5),Vector2(1,-3),
		Vector2(6,-5),Vector2(7.5,1),Vector2(4,5),Vector2(-1,3),Vector2(-7.5,4)])
	if not wakame:
		edge = Sections.oval(7.5,5,8)
		for i in edge.size(): edge[i].y *= 1.-.05*edge[i].x
	for i in 12:
		var at := Vector3(sin(i*3.4)*52,(12 if wakame else 46)-i%3,cos(i*2.3)*27)
		m.frame = Transform3D(Basis(Vector3.UP,i),at)
		m.loft(edge,[Vector2(.8,-2),Vector2(1,0),Vector2(.64,2)],
			[Color.WHITE,Color.WHITE,Color.WHITE])
