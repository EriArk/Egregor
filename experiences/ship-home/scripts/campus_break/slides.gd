# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One drawing in the book's coordinates. No image files, second viewports
## or update loop. An empty slide gets just the etched cross, never a sample.
const P = preload("../world_paper.gd")
const TINT := [Color("509db0"), Color("d39558"), Color("996d99")]
const CLEAR := Color("fff8d9")
const INK := Color("244d49")


static func _ring(c: Control, centre: Vector2, radius: float, colour: Color, width := 2.) -> void:
	c.draw_arc(centre,radius,0,TAU,48,colour,width,true)


static func _leaf(c: Control, centre: Vector2, angle: float, length: float, colour: Color) -> void:
	var axis := Vector2.from_angle(angle)
	var foot := centre - axis*length
	var tip := centre + axis*length
	var edge := axis.orthogonal()*length*.42
	c.draw_colored_polygon(PackedVector2Array([foot, foot.lerp(centre,.6)+edge*.76,
		centre+edge, centre.lerp(tip,.7)+edge*.51, tip, centre.lerp(tip,.7)-edge*.51,
		centre-edge, foot.lerp(centre,.6)-edge*.76]),colour)
	c.draw_line(foot,tip,INK,1.5,true)
	for i in range(-2,3):
		var p := centre + axis*i*length*.24
		var size := .76-absf(float(i))*.1
		c.draw_line(p-edge*size,p+edge*size,CLEAR,1.5,true)


static func _specimen(c: Control, centre: Vector2, kind: int) -> void:
	match kind:
		0:
			_leaf(c,centre+Vector2(-15,-13),-.74,30.,Color("c5df69"))
			_leaf(c,centre+Vector2(22,5),1.08,22.,Color("71c99b"))
			_leaf(c,centre+Vector2(-13,26),.22,17.,Color("fff093"))
			for pt in [Vector2(31,-22), Vector2(4,13), Vector2(-32,11)]:
				_ring(c,centre+pt,3.,CLEAR,1.5)
		1:
			for i in 7:
				var p := centre if i == 0 else centre + Vector2.from_angle(i*TAU/6.+.2)*32.
				var tint: Color = [Color("ffcd73"),Color("e58452"),Color("fff1c7")][i%3]
				var size := 18. if i == 0 else 10.+float(i%3)*1.55
				for side in 5:
					var a := float(side)*TAU/5.+i*1.97
					var b := a+TAU/5.
					var color := tint.darkened(.3) if sin(a)<-.1 else tint.lightened(.24) if side%2==1 else tint
					c.draw_colored_polygon(PackedVector2Array([p,p+Vector2.from_angle(a)*size,p+Vector2.from_angle(b)*size]),color)
		2:
			for i in 4:
				var p := centre+Vector2(-10,1) if i == 0 else centre+Vector2.from_angle(.02+float(i-1)*.87-.87)*36.
				var r := 23. if i == 0 else 9.
				for j in 12:
					var arm := Vector2.from_angle(TAU*j/12.)
					c.draw_line(p+arm*r*.9,p+arm*r*1.24,Color("ffda7a"),3.,true)
				c.draw_circle(p,r,Color("e7883e"),true,-1.,true)
				_ring(c,p,r*.81,Color("ffd76c"))
				for j in 6:
					c.draw_circle(p+Vector2.from_angle(TAU*j/6.)*r*.48,r*.15,Color("ffe49d"),true,-1.,true)
				c.draw_circle(p,r*.15,CLEAR,true,-1.,true)


static func paint(c: Control, page: Dictionary) -> void:
	var size := P.CATALOGUE.size
	P.card(c,Rect2(Vector2.ZERO,size),Color("ede3c7"),22,false)
	var w := size.x/3.
	for i in 3:
		var centre := Vector2(w*(i+.5),106.)
		var x := centre.x-w*.5
		var count: int = page.counts[i]
		var wanted: bool = bool(page.need & (1<<i)) if page.active else page.priority[0]==i
		var observed: bool = page.active and bool(page.samples & (1<<i))
		var tint: Color = TINT[i]
		if i:
			c.draw_line(Vector2(x,18),Vector2(x,size.y-18.),P.RULE,1.5,true)
		c.draw_circle(centre+Vector2.DOWN*5.,80.,Color("68432832"),true,-1.,true)
		c.draw_circle(centre,80.,P.CREAM,true,-1.,true)
		_ring(c,centre,76.,P.GOLD if wanted else P.RULE,4. if wanted else 2.)
		c.draw_circle(centre,65.,tint.darkened(.56) if count else Color("d4cfb8"),true,-1.,true)
		_ring(c,centre,66.,INK,3.)
		_ring(c,centre,59.,Color(tint,.68))
		for tick in 24:
			var v := Vector2.from_angle(tick*TAU/24.)
			c.draw_line(centre+v*(52. if tick%3==0 else 56.),centre+v*60.,Color(CLEAR,.78),1.5,true)
		if count:
			_specimen(c,centre,i)
		else:
			for v in [Vector2.RIGHT,Vector2.DOWN]:
				c.draw_line(centre-19.*v,centre+19.*v,P.MUTED,1.8,true)
		c.draw_arc(centre,63.,3.7,4.56,18,Color(CLEAR,.68),4.,true)
		if wanted:
			c.draw_colored_polygon(PackedVector2Array([centre+Vector2(-9,-94),centre+Vector2(9,-94),centre+Vector2(0,-82)]),P.GOLD)
		if observed:
			var seal := centre+Vector2(50,48)
			c.draw_circle(seal,17.,P.SEA,true,-1.,true)
			P.Icons.draw(c,"assigned",seal,23.,CLEAR)
		P.print_at(c,Vector2(x+5.,219.),page.labels[i],w-10.,23,INK,HORIZONTAL_ALIGNMENT_CENTER)
		P.print_at(c,Vector2(x+5.,264.),str(count),w-10.,35,INK if count else P.MUTED,HORIZONTAL_ALIGNMENT_CENTER,1000)
