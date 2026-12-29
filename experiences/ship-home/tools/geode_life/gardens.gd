# SPDX-License-Identifier: GPL-3.0-or-later
extends "shape.gd"
## Smaller habitats shared between related islands. The two station flowers
## hinge at different heights, marked in UV2.y by adding two to the glow.


func fern() -> void:
	moss(.33, STEM, JADE)
	for j in 4:
		var d := ray(j*2.41)
		var h := .52 + .21*cos(j*1.67)
		var a := Y*.037
		var b := Y*h*.81 + d*.117
		var c := Y*h + d*.401
		stalk(a,b,c,.025,STEM,LIME,.09,3)
		for side: float in [-1.,1.]:
			var t := d.cross(Y)*side
			for k in 5:
				var p := a.lerp(b, .28+.257*k) if k<3 else b.lerp(c, .34*(k-2))
				var v := t*(.141-.014*k) + (b-a if k<3 else c-b)*.28
				var u := point(p-Y*.006,STEM)
				point(p + v*.59 - d*.014,JADE)
				point(p + v + Y*.019,LIME,.19)
				point(p + v*.63 + d*.029+Y*.045,JADE.lightened(.18))
				quad(u,u+1,u+2,u+3)


func shelves() -> void:
	# Bracket fungi at the wall. Only the tapered root penetrates the rock.
	for i in 4:
		var p := X*(.22*sin(i*3.83)) + Y*(i*.229-.346)-Z*.16
		var breadth: float = [.36, .47, .24, .32][i]
		var center := point(p, DARK)
		for j in 11:
			var a := (j/10.-.5)*PI
			var reach := X*sin(a)*breadth + Z*(.26+cos(a)*breadth)
			var v := p + reach - Y*(.037*sin(j*2.21+i))
			var b := point(v, MINT,.53)
			point(v+Y*.05, LIME,.7)
			point(p+reach*.87+Y*.085, JADE,.14)
			point(p+reach*.55+Y*.13, Color("206072"))
			if j>0:
				tri(center,b-4,b)
				for k in 3:quad(b-4+k,b+k,b+k+1,b-3+k)
				tri(b-1,b+3,center)


func pendant() -> void:
	# Hanging mahogany roots with a vine of paired leaves and pearl drops.
	# The planting socket is on the cave roof, not above the tallest leaf.
	for j in 3:
		var d := ray(j*2.47)
		var a := d*.07 + Y*.27
		var h: float = [1.96,1.25,.79][j]
		var b := -Y*h*.5 + d*.26
		var c := -Y*h + d*.11
		stalk(a,b,c,.044,Color("523041"),JADE,.23,4)
		for i in 6:
			var p := a.lerp(b,.31+.219*i) if i<=3 else b.lerp(c,.29*(i-3))
			var e := d.rotated(Y, 2.43*i)
			var r := .195-.013*i
			blade(p,p+e*r*.86-Y*.057,p+e*r-Y*.211,e.cross(Y)*r*.49,
					STEM, JADE if i%3 else LIME,.28)
		var tip := MINT if j!=1 else SUN
		ring(c+Y*.092, X*.046, Z*.046, 6, JADE, .17)
		ring(c-Y*.034, X*.124, Z*.124, 6, tip,.78,true,.78)
		ring(c-Y*.149, X*.08, Z*.08, 6, tip,.92,true)
		cap(c-Y*.218,6,ICE,1.)
		bead(c-Y*.236,.023,.041,tip,1.,4)


func _pad(center: Vector3, radius: float, angle: float) -> void:
	var origin := point(center+Y*.033, Color("157263"))
	for i in 12:
		var d := ray(angle + (TAU-.42)*i/11.)
		var p := center + d * (radius*(1.-.113*(i%2)))
		var a := point(p+Y*(.021+.016*sin(i*3.8)), JADE if i%2 else Color("449f6b"),.14)
		point(center.lerp(p,.925)+Y*.056, LIME if i%3 else MINT,.28)
		if i>0:
			tri(origin,a-1,a+1)
			quad(a-2,a,a+1,a-1)


func floats() -> void:
	_pad(X*.154,.301,1.12)
	_pad(-X*.253+Z*.058,.2,2.1)
	_pad(-X*.058-Z*.262,.147,3.93)
	for i in 3:
		var p := X*.122+ray(i*2.17)*.091
		bead(p+Y*.092,.037,.078,MINT,.68,4)


func _corolla(base: Vector3, count: int, r: float, h: float, start: Color,
		edge: Color, shift: float, narrow: float) -> void:
	for j in count:
		var d := ray(TAU*j/count+shift)
		var reach := r*(1.-.135*(j%2))
		var root := base+d*.024
		var lift := h*(.9+.1*sin(j*2.5))
		var shoulder := root+d*reach*.57+Y*(lift*.215)
		var tip := root+d*reach+Y*lift
		blade(root,shoulder,tip,d.cross(Y)*r*narrow,start,edge,.94,2.)


func star() -> void:
	# Paired mineral flowers unfold about the cup 88 cm above the bed.
	moss(.337,Color("293652"),GOLD)
	tuft(Y*.067,8,.46,.494,Color("153751"),GOLD,.24,.87)
	stalk(-Y*.097,Y*.5+X*.054,Y*.895,.066,Color("4a3048"),SUN,.34,6)
	for j in 5:
		var d := ray(j*2.43)
		var p := Y*(.274+.083*j)+X*.037
		blade(p,p+d*.252+Y*.113,p+d*.345+Y*.359,d.cross(Y)*.076,Color("8b3853"),SUN,.33)
	var b := Y*.88
	_corolla(b,9,.459,.067,Color("c73059"),GOLD,.0,.194)
	_corolla(b,8,.365,.258,Color("eb644d"),SUN,.285,.187)
	_corolla(b,5,.19,.337,GOLD,Color("fff9bc"),.91,.282)
	bead(b+Y*.153,.104,.19,SUN,1.,7)
	for j in 7:
		var d := ray(j*TAU/7.)
		stalk(b, b+Y*.08+d*.064,b+Y*.325+d*.137,.009,GOLD,SUN,.78,3)
		bead(b+Y*.332+d*.139,.024,.051,Color("fffbce"),1.,4)


func lily() -> void:
	# A rooted water lily with two petals of unequal lengths in each repeat.
	_pad(O,.448,1.04)
	_pad(-X*.239-Z*.259,.14,2.72)
	var b := Y*.187
	stalk(O,Y*.107,b,.052,STEM,JADE,.1)
	_corolla(b,10,.437,.119,Color("137997"),MINT,.0,.168)
	_corolla(b,8,.358,.211,Color("3664c5"),SKY,.387,.21)
	_corolla(b,6,.235,.29,Color("248cbd"),ICE,.068,.25)
	bead(b+Y*.108,.108,.137,SUN,.94,8)
	for j in 7:
		var p := ray(j*TAU/7.)*.098 + b+Y*.127
		bead(p,.024,.082,ICE,.87,4)


func pollinator(long: bool) -> void:
	# Nose points down -Z. Hinge the two wing pairs around the thorax.
	# A clear leading edge, stripes, eye spots and feelers survive up close.
	var rear := .216 if long else .11
	var hue := SKY if long else SUN
	var shell := Color("1c385b") if long else Color("5e2555")
	var wing := Color("4ee6db") if long else Color("fd8a39")
	var stripe := Color("3e90cb") if long else ROSE
	ring(-Z*.068, X*.025, Y*.026,5,shell)
	ring(-Z*.009, X*.031, Y*.035,5,wing,.27,true)
	ring(Z*.047, X*.017, Y*.02,5,shell,.03,true)
	ring(Z*rear*.82, X*.012, Y*.012,5,hue,.92,true)
	cap(Z*rear,5,ICE,.89)
	bead(-Z*.068,.028,.025,shell,.06,5)
	for s: float in [-1.,1.]:
		var d := X*s
		bead(-Z*.078+d*.023,.014,.014,hue,.73,4)
		var a := point(-Z*.066+d*.011+Y*.014,shell)
		point(-Z*.072+d*.016+Y*.023,shell)
		point(-Z*.138+d*.052+Y*.048,ICE,.51)
		tri(a,a+1,a+2)
		for i in 2:
			var p := Z*(.043*i-.017)+d*.014
			var length := (.218 if long else .182)-i*.043
			var rearward := -.041 if i==0 else .093
			var half := .027 if long else .057
			var blade_tip := p+d*length+Z*rearward
			var shoulder := p.lerp(blade_tip,.6)
			var start := pos.size()
			for j in 4:
				var t: float = [.0,.36,.76,.934][j]
				var tint := [shell,stripe,wing,hue][j] as Color
				var r: float = [.176,.92,1.,.752][j]
				var q := p.lerp(blade_tip,t)
				point(q-Z*half*r,shell,4.12)
				point(q+Y*.013*r,tint,4.72)
				point(q+Z*half*r,tint.lightened(.14),4.53)
				if j:
					var k := start+3*j
					quad(k-3,k,k+1,k-2)
					quad(k-2,k+1,k+2,k-1)
			var end := point(blade_tip,ICE,4.83)
			tri(end-3,end-2,end)
			tri(end-2,end-1,end)
			var b := point(shoulder+d*.016+Y*.018,ICE,4.96)
			point(shoulder+d*.047+Y*.018+Z*.011,shell,4.02)
			point(shoulder+d*.056+Y*.018-Z*.013,ICE,4.96)
			tri(b,b+1,b+2)
