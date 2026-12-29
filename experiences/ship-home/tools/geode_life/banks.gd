# SPDX-License-Identifier: GPL-3.0-or-later
extends "shape.gd"
## Seven native understoreys. One specimen of each species contains several
## ages, with its own off-axis crown, emerging growth and marks on the stem.


func fen() -> void:
	moss(.34, STEM, JADE)
	tuft(Y*.052, 7, .39, .36, STEM, LIME)
	# Gilled parasols. The amber lip turns back under a blue fluted cap.
	for j in 3:
		var d := ray(2.23*j+.5)
		var h: float = [.99, .56, .37][j]
		var r: float = [.31, .23, .145][j]
		var p := d*(.127+.07*j) + Y*h
		var hue := Color("29d8ba") if j!=1 else Color("b3ed72")
		stalk(d*.086-Y*.08, d*.042+Y*h*.58, p, r*.25, Color("3a6870"), MINT, .27)
		var n := 12 if j==0 else 8
		ring(p-Y*r*.19, X*r*.12, Z*r*.12, n, MINT, .68)
		ring(p, X*r, Z*r, n, hue, .64, true, .64)
		ring(p+Y*r*.12, X*r*1.03, Z*r*1.03, n, MINT, .87, true, .7)
		ring(p+Y*r*.46, X*r*.7, Z*r*.7, n, Color("1c6488"), .0, true)
		cap(p+Y*r*.59, n, hue, .25)
		if j==0:
			for i in 6:
				var side := ray(i*PI/3.)
				var a := p + side*r*.71 + Y*r*.428
				bead(a, .026, .027, MINT, .83, 4)
				var b := p + side*r*.87 - Y*r*.12
				var base := point(b, hue, .61)
				point(p - Y*r*.34, hue, .44)
				point(p - Y*r*.05 + side*r*.84, MINT, .82)
				tri(base,base+1,base+2)


func orchard() -> void:
	moss(.295, STEM, JADE)
	tuft(Y*.062, 8, .43, .46, Color("165a46"), LIME)
	# Woody forks droop under lantern fruits. A tiny star of sepals
	# carries the traces of the blossom around the peduncle.
	for j in 3:
		var d := ray(j*2.191+.2)
		var height: float = [1.25, .86, .65][j]
		var bend := Y*height + d*.173
		var tip := Y*(height-.083) + d*(.266+.041*j)
		var hue := [GOLD, ROSE, Color("bded47")][j] as Color
		stalk(-Y*.086, Y*(height*.56)-d*.088, bend, .046, Color("764239"), JADE, .0, 5)
		stalk(bend-Y*.02, bend+d*.067+Y*.024, tip, .021, STEM, LIME, .0, 4)
		var radius := .123 - j*.012
		ring(tip, X*.04, Z*.04, 8, Color("f57b4d"), .1)
		ring(tip-Y*.094, X*radius, Z*radius, 8, hue, .51, true, .96)
		ring(tip-Y*.208, X*radius*.77, Z*radius*.77, 8, hue.lerp(SUN,.57), .89, true, .7)
		cap(tip-Y*.274, 8, Color("fff7a2"), 1.)
		for k in 5:
			var e := ray(TAU*k/5.)
			blade(tip, tip+e*.071, tip+e*.123-Y*.067, e.cross(Y)*.028, STEM, LIME)
		for angle: float in [-1.5,1.47,2.78]:
			var e := d.rotated(Y,angle)
			blade(bend-Y*.03, bend+e*.134+Y*.065, bend+e*.286-Y*.068, e.cross(Y)*.082, STEM, LIME, .09)


func prism() -> void:
	moss(.35, Color("393e95"), SKY)
	tuft(Y*.063, 6, .44, .34, Color("44389d"), SKY,.33)
	# Asymmetric, overlapping plates. Each carries a white inclusion
	# across the tip and a thin polished facet down the inner edge.
	for i in range(-3,4):
		var a := absi(i)
		var root := X*i*.043 - Y*.06 + Z*.026*i
		var h := 1.42 - .179*a + .1 * sin(i*3.6)
		var axis := Vector3(i*.107, h, .107 * cos(i*2.))
		var edge := Vector3(1.,-axis.x/h,.13).normalized() * (.104 - a*.007)
		var width := Z*.078
		var tint := Color("7285fd") if i%2 else Color("42cdee")
		ring(root, edge*.42, width*.34, 5, Color("242753"))
		ring(root+axis*.48, edge, width, 5, VIOLET, .06, true)
		ring(root+axis*.815, edge*1.06, width, 5, tint, .46, true)
		ring(root+axis*.868, edge*.97, width, 5, MINT, .84, true)
		ring(root+axis*.909, edge*.97, width*.95, 5, tint, .61, true)
		cap(root+axis, 5, ICE, .94)
		if i%2==0:
			var p := root + axis*.68 + width*.91
			bead(p, .033, .086, SKY, 1., 4)


func ember() -> void:
	moss(.38, Color("63394b"), ROSE)
	tuft(Y*.045, 7, .42, .43, Color("521d45"), GOLD,.24,.67)
	# Obsidian tubes, old dark crust, a fresh orange rim and an inner cup.
	for j in 5:
		var d := ray(j*2.4)
		var h: float = [1.11,.72,.51,.82,.399][j]
		var r := .149 - .012*j
		var p := d*(.12+j*.058)+Y*h
		var b := d*.146+Y*(.42*h)
		var n := 7 if j<2 else 5
		var root := d*.13-Y*.11
		ring(root, X*r*1.14, Z*r*1.14, n, Color("361c39"))
		ring(b, X*r*.8, Z*r*.8, n, Color("85334b"), .02, true)
		ring(p-Y*.18, X*r*.69, Z*r*.69, n, Color("401f41"), .03, true)
		ring(p-Y*.06, X*r, Z*r, n, Color("ec4731"), .53, true)
		ring(p, X*r, Z*r, n, GOLD, .85, true, .78)
		ring(p-Y*.023, X*r*.69, Z*r*.69, n, SUN, 1., true, .69)
		cap(p-Y*.18, n, Color("a31c3e"), .64)
		if j<3:
			for i in 4:
				var e := ray(i*PI*.5)
				var a := p + e*r*.72
				blade(a-Y*.067, a+e*.04+Y*.092, a+e*.015+Y*(.15+.05*cos(i)),
						e.cross(Y)*.035, GOLD, SUN, .8)


func reed() -> void:
	moss(.32, STEM, JADE)
	tuft(Y*.04, 11, .47, 1.18, Color("167866"), LIME, .16,.59)
	# A broken whorl around a luminous spadix. The outer lip of
	# the flower folds back on itself instead of closing at the seam.
	for j in 3:
		var d := ray(j*2.23)
		var h: float = [1.05,.71,.48][j]
		var p := d*(.221+j*.042) + Y*h
		stalk(-Y*.08+d*.12, Y*h*.39+d*.031, p, .028, JADE, LIME)
		var previous := 0
		for k in 11:
			var a := k/10.
			var u := d.rotated(Y, a*5.49-.8)
			var high := .157 + .245*pow(sin(a*PI),5.)
			var start := point(p+u*.018-Y*.048, Color("7ea645"))
			point(p+u*.079+Y*.074, Color("dff590"), .22)
			point(p+u*.143+Y*(high*.82), Color("fff5ae"), .43)
			point(p+u*.18+Y*high, ICE, .57)
			if k>0:
				for i in 3:quad(previous+i,start+i,start+i+1,previous+i+1)
			previous=start
		stalk(p, p+Y*.113, p+Y*.249, .027, GOLD, SUN, .79)
		bead(p+Y*.25, .032,.079,SUN, .86)


func steppe() -> void:
	moss(.34, Color("664037"), GOLD)
	# A spiral rosette with broad, banded spear leaves.
	for j in 14:
		var d := ray(j*2.399)
		var f := j/13.
		var root := Y*.043
		var length := .492-.291*f
		var height := .224+.67*f
		var w := d.cross(Y)*(.096-f*.049)
		var s := pos.size()
		for k in 4:
			var t: float = [0., .47, .64, .733][k]
			var p := root+d*t*t*length+Y*height*t
			var e: float = [.23,1.,.84,.71][k]
			var ink := [Color("512543"),Color("cb641d"),SUN,Color("c85227")][k] as Color
			point(p-w*e,ink,.06)
			point(p-d*.031,ink.lightened(.37),.12)
			point(p+w*e,ink,.06)
			if k>0:
				var a:=s+(k-1)*3
				quad(a,a+3,a+4,a+1)
				quad(a+1,a+4,a+5,a+2)
		var tip := point(root+d*length+Y*height,Color("ffe396"),.43)
		tri(tip-3, tip-2, tip)
		tri(tip-2, tip-1, tip)
	stalk(O, Y*.64, Y*1.38, .044, Color("89542e"), SUN, .45)
	for i in 8:
		var p := Y*(.8+.079*i)
		var d := ray(i*2.4)*(.212-.017*i)
		stalk(p, p+d*.73+Y*.018, p+d+Y*.063,.021, JADE, SKY, .59, 3)
		bead(p+d+Y*.112, .043, .082, SKY, .93)


func autumn() -> void:
	moss(.34, Color("68394c"), GOLD)
	tuft(Y*.04, 6, .4,.414, Color("8e2948"), SUN, .23)
	# Overlapping gingko fans. Animate the tips around narrow ochre stems.
	for i in 6:
		var d := ray(i*2.26)
		var h: float = [.91,.724,.51,.31,.273,.42][i]
		var p := Y*h + d*(.138+.037*i)
		stalk(d*.04-Y*.06, Y*.36*h+d*.04, p, .031, Color("9f4132"), GOLD, .28)
		var t := d.cross(Y)
		var v := (Y*(1.-i*.174)+d*(.36+.057*i)).normalized()
		var r := .323 - i*.025
		var start := point(p, Color("ad3038"))
		var n := 10 if i<3 else 7
		for j in n+1:
			var a := (2.*j/n-1.)*1.22
			var dir := v*cos(a) + t*sin(a)
			var edge := dir*r*(1.-.06*(j%2)-.22*float(j*2==n))
			var mid := p + edge*.69 - d*.027*(j%2)
			var k := point(mid, ROSE if j%2 else GOLD, .19)
			point(p + edge*.88, GOLD if j%2 else SUN,.34)
			point(p + edge, Color("ffdc65"),.64)
			if j:
				tri(start,k-3,k)
				quad(k-3,k,k+1,k-2)
				quad(k-2,k+1,k+2,k-1)
