# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Small illustrated plates in the book's catalogue rectangle (587 × 292).
## Draw only on changes of state. No texture, viewport or animation clock.
const BOWL := Vector2(194,148)
const SAUCER := Vector2(486,155)
const HALF := SAUCER-Vector2(32,0)
const BROTH := 95.
const Survey = preload("survey.gd")
const Slides = preload("slides.gd")
const Visit = Survey.Story.Visit
const P = preload("../world_paper.gd")
const SHADE := Color("643b3444")
const BLUE := Color("22677b")
const JADE := Color("308e83")
const GOLD := Color("e9a649")
const FLOUR := Color("fff5d9")
const TOAST := Color("ae5133")
const LIGHT := Color("fffdf0")


static func paint(c: Control, state: Dictionary) -> void:
	c.draw_set_transform(P.CATALOGUE.position)
	match state.place:
		"archive":
			if state.has("survey"): Slides.paint(c,state.survey)
			else: Survey.paint(c,state)
		"cafe": _table(c,state)
		"dorm": _quilt(c,state)
	c.draw_set_transform(Vector2.ZERO)


static func _dot(c: Control, p: Vector2, r: float, colour: Color) -> void:
	c.draw_circle(p,r,colour,true,-1.,true)


static func _oval(c: Control, p: Vector2, rx: float, ry: float, colour: Color) -> void:
	var rim := PackedVector2Array()
	for i in 40:
		rim.append(p + Vector2.from_angle(i*TAU/40.)*Vector2(rx,ry))
	c.draw_colored_polygon(rim,colour)


static func _poly(c: Control, corners: Array, colour: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array(corners),colour)


static func _stitch(c: Control, a: Vector2, b: Vector2, colour: Color) -> void:
	c.draw_dashed_line(a,b,colour,2.,7.)


static func _table(c: Control, s: Dictionary) -> void:
	c.draw_style_box(P.frame(Color("c58152"),Color("9d5b3b"),0,0,18,2),Rect2(0,0,587,292))
	for i in 4:
		var y := 50.+i*63.
		c.draw_line(Vector2(3,y),Vector2(584,y),Color("905037"),2.,true)
		c.draw_line(Vector2(3,y+2),Vector2(584,y+2),Color("ebac73"),1.,true)
		for x in [22,564]:
			_dot(c,Vector2(x,y-16),3.,Color("985733"))
		for j in 7:
			var a := Vector2(19+77*j,y+7+(13*i+j*7)%25)
			c.draw_line(a,a+Vector2(23+18*sin(j*17.),0),Color("ae633d"),1.6,true)
	# Washed linen, turned seam and woven border.
	c.draw_rect(Rect2(191,1,251,290),Color("f5dbb3"))
	for x in [205.,428.]:
		c.draw_line(Vector2(x,1),Vector2(x,291),TOAST,5.,true)
		_stitch(c,Vector2(x+6,2),Vector2(x+6,290),TOAST)
	var quiet: bool = s.scene == "still" or (s.scene == "tray" and s.index == 1)
	if quiet:
		_sun(c,s)
		return
	var eaten: bool = s.scene in ["dipped","crust"]
	var p := BOWL
	_dot(c,p+Vector2(7,11),126.,SHADE)
	for layer in [[126.,BLUE],[122.,JADE],[116.,FLOUR],[106.,Color("bcdace")],[99.,LIGHT]]:
		_dot(c,p,layer[0],layer[1])
	for i in 28:
		var v := Vector2.from_angle(i*TAU/28.)
		c.draw_line(p+v*109,p+v*113,BLUE,3.,true)
	if eaten:
		_boat(c,p,.39)
		for i in 9:
			_dot(c,p+Vector2.from_angle(.35+i*.41)*81.,2.+i%3,Color("dda45d"))
	else:
		_soup(c,p,s.garnish)
	_spoon(c,Vector2(355,90),Vector2(388,249))
	var bun := SAUCER
	_dot(c,bun+Vector2(3,7),78.,SHADE)
	_dot(c,bun,78.,JADE)
	_dot(c,bun,71.,FLOUR)
	if not eaten:
		_roll(c,bun,s)
	for i in 13:
		_dot(c,bun+Vector2.from_angle(i*1.29)*(33.+i*2.8),1.7+i%3,GOLD)


static func _soup(c: Control, p: Vector2, garnish: bool) -> void:
	_dot(c,p,BROTH,Color("b85931"))
	_dot(c,p+Vector2(1,4),90.,Color("f19e48"))
	_dot(c,p+Vector2(1,8),81.,Color("f7b957"))
	for i in 20:
		var a := Vector2.from_angle(i*2.34)
		var start := p+a*(37.+i%5*11.)
		_dot(c,start,3.+i%4,Color("ffd982"))
		_dot(c,start+a*5.,1.5,FLOUR)
	if garnish:
		for i in 11:
			var at := p+Vector2.from_angle(i*2.4)*(14.+i*4.7)
			c.draw_arc(at,7.+i%3,0,TAU,16,Color("3c7951"),4.5,true)
			c.draw_arc(at,6.,.2,3.2,12,Color("a6cc70"),3.,true)
	c.draw_arc(p,87.,3.4,4.2,17,FLOUR,3.,true)


static func _roll(c: Control, p: Vector2, s: Dictionary) -> void:
	if s.scene == "bread":
		var hand: Vector2 = s.hand
		var piece := hand if hand.is_finite() else HALF
		for sign_x: float in [1.,-1.]:
			var half := piece if sign_x < 0 else p+Vector2(32,0)
			if sign_x < 0 and hand.is_finite():
				_oval(c,half+Vector2(7,9),33,53,SHADE)
			_oval(c,half,31,52,TOAST)
			_oval(c,half-Vector2(0,4),29,48,GOLD)
			var crumb := half-Vector2(sign_x*8,2)
			_oval(c,crumb,18,42,FLOUR)
			for i in 9:
				_dot(c,crumb+Vector2(11*sin(i*3.5),i*8-32),2.+i%2,Color("dfb376"))
		if hand.is_finite() and piece.distance_to(BOWL) <= BROTH:
			_oval(c,piece+Vector2(7,24),16,17,Color("eda243"))
			c.draw_arc(BOWL,BROTH,0,TAU,48,LIGHT,3.,true)
		elif s.hot == "bread" or s.pressed == "bread":
			c.draw_arc(piece,42.,1.2,4.98,24,BLUE,3.,true)
		return
	_oval(c,p+Vector2(1,5),62,47,TOAST)
	_oval(c,p,61,47,Color("d77935"))
	_oval(c,p-Vector2(2,6),57,42,GOLD)
	for x in [-25.,0.,25.]:
		var middle := p+Vector2(x,-6)
		c.draw_arc(middle-Vector2(42,0),44.,-.54,.54,15,Color("c17734"),10.,true)
		c.draw_arc(middle-Vector2(43,2),43.,-.51,.51,15,FLOUR,6.,true)


static func _spoon(c: Control, a: Vector2, b: Vector2) -> void:
	for step in 2:
		var t := Vector2(5,6) if step == 0 else Vector2.ZERO
		var ink := SHADE if step == 0 else Color("687a78")
		c.draw_line(a+t,b+t,ink,13.,true)
		_dot(c,b+t,8.,ink)
		_oval(c,a+t,22,30,ink)
	c.draw_line(a,b,FLOUR,7.,true)
	_oval(c,a,20,28,Color("c3d9d3"))
	_oval(c,a+Vector2(0,2),16,22,Color("87aaa7"))
	c.draw_arc(a,14.,.7,2.9,12,LIGHT,3.,true)
	_dot(c,a-Vector2(6,10),4.,LIGHT)


static func _sun(c: Control, s: Dictionary) -> void:
	var rested: bool = s.scene == "still"
	_poly(c,[Vector2(46,1),Vector2(191,1),Vector2(459,291),Vector2(315,291)],Color("ffeec466"))
	var p := Vector2(218,150)
	_dot(c,p+Vector2(7,11),107.,SHADE)
	_dot(c,p,107.,BLUE)
	_dot(c,p,101.,FLOUR)
	c.draw_arc(p,88.,0.,TAU,46,JADE,4.,true)
	c.draw_arc(p+Vector2(-83,0),25.,1.2,5.1,24,JADE,14.,true)
	for layer in [[74.,JADE],[68.,FLOUR],[61.,Color("854633")],[51.,Color("b26339")]]:
		_dot(c,p,layer[0],layer[1])
	c.draw_arc(p,45.,.43,2.35,21,GOLD,4.,true)
	_spoon(c,Vector2(308,88) if rested else Vector2(370,88),Vector2(397,235))
	if not rested:
		_oval(c,Vector2(470,84),33,14,LIGHT)
		_poly(c,[Vector2(491,84),Vector2(518,68),Vector2(518,100)],LIGHT)
		_dot(c,Vector2(451,82),2.5,TOAST)
	elif s.traffic in [Visit.Traffic.FERRY_IN,Visit.Traffic.FERRY_OUT]:
		for i in 2:
			c.draw_arc(Vector2(309,85),32.+i*10.,3.96,5.45,12,LIGHT,2.,true)
	elif s.traffic in [Visit.Traffic.FREIGHT_IN,Visit.Traffic.FREIGHT_OUT]:
		c.draw_arc(Vector2(309,85),39.,3.74,5.67,16,LIGHT,4.,true)


static func _quilt(c: Control, s: Dictionary) -> void:
	c.draw_style_box(P.frame(Color("c86243"),Color("8a4232"),0,0,18,2),Rect2(0,0,587,292))
	for y in [25.,56.,234.,265.]:
		c.draw_line(Vector2(3,y),Vector2(584,y),GOLD if y < 50 or y > 250 else FLOUR,9.,true)
	for x in range(24,582,42):
		_stitch(c,Vector2(x,8),Vector2(x,283),Color("e78b61"))
	for y in [40.,250.]:
		for x in range(20,560,36):
			var at := Vector2(x,y)
			_poly(c,[at+Vector2(-8,0),at+Vector2(0,-5),at+Vector2(8,0),at+Vector2(0,5)],TOAST)
	var p := Vector2(291,145)
	if s.scene == "rested" or (s.scene == "letter" and s.index == 2):
		var pillow := Rect2(116,52,350,184)
		c.draw_style_box(P.frame(SHADE,Color.TRANSPARENT,0,0,42),Rect2(125,64,350,184))
		c.draw_style_box(P.frame(FLOUR,JADE,0,0,42,4),pillow)
		c.draw_style_box(P.frame(LIGHT,Color("e4ceb0"),0,0,32,2),pillow.grow(-14))
		for side in [-1.,1.]:
			var seam := p+Vector2(side*130,0)
			_stitch(c,seam-Vector2(0,76),seam+Vector2(0,74),JADE)
		if s.scene == "rested":
			_oval(c,p,94,47,Color("f1e4cf"))
			c.draw_arc(p,66.,.48,2.66,24,LIGHT,5.,true)
	elif s.scene == "letter":
		c.draw_style_box(P.frame(SHADE,Color.TRANSPARENT,0,0,7,0),Rect2(156,63,289,187))
		c.draw_rect(Rect2(146,49,289,187),FLOUR)
		c.draw_rect(Rect2(180,49,38,187),JADE)
		_poly(c,[Vector2(146,53),Vector2(435,53),p+Vector2(0,48)],SHADE)
		_poly(c,[Vector2(146,49),Vector2(435,49),p+Vector2(0,32)],LIGHT)
		_dot(c,p+Vector2(0,33),28.,TOAST)
		_dot(c,p+Vector2(0,30),25.,Color("d54b38"))
		P.Icons.draw(c,"ship" if s.index else "course",p+Vector2(0,30),31.,P.SUN)
	else:
		_oval(c,p+Vector2(10,70),174,22,SHADE)
		match s.scene:
			"keel": _boat(c,p,1.24,false)
			"boat": _boat(c,p,1.24)
			"wing": _plane(c,p,false)
			"glider": _plane(c,p,true)


static func _boat(c: Control, p: Vector2, scale: float, sail := true) -> void:
	var left := p+Vector2(-119,5)*scale
	var right := p+Vector2(118,-6)*scale
	var keel := p+Vector2(-12,53)*scale
	var corner := p+Vector2(-6,-80 if sail else -16)*scale
	var rim := p+Vector2(4,19)*scale
	_poly(c,[left,corner,rim],BLUE if scale < 1. else LIGHT)
	_poly(c,[corner,right,rim],Color("64b8cb") if scale < 1. else Color("b9e2cc"))
	_poly(c,[left,rim,keel,p+Vector2(-78,53)*scale],JADE)
	_poly(c,[right,p+Vector2(69,53)*scale,keel,rim],BLUE)
	c.draw_line(left,rim,FLOUR,3.*scale,true)
	c.draw_line(rim,right,FLOUR,3.*scale,true)
	if sail:
		_poly(c,[corner,corner+Vector2(29,18)*scale,corner+Vector2(1,21)*scale],TOAST)
	else:
		_stitch(c,corner,p+Vector2(-6,-75)*scale,FLOUR)


static func _plane(c: Control, p: Vector2, spread: bool) -> void:
	var nose := p+Vector2(193,-89)
	var tail := p+Vector2(-83,43)
	var near := p+Vector2(-16,94) if spread else p+Vector2(-56,62)
	var far := p+Vector2(-181,-43) if spread else p+Vector2(-123,6)
	var fold := p+Vector2(-55,72)
	_poly(c,[far,nose,tail],FLOUR)
	_poly(c,[nose,tail,fold],BLUE)
	_poly(c,[nose,near,tail],LIGHT)
	_poly(c,[tail,tail.lerp(nose,.19),tail.lerp(near,.85)],JADE)
	if not spread:
		_stitch(c,far,p+Vector2(-181,-43),FLOUR)
