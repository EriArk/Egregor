# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/forming.gd"
## Common service throats, three completely different working roof sections.
## Local +Z runs from the street shutter to the rear of each warehouse.
const Lane = preload("lane.gd")
const Sign = preload("marks.gd")
const FACE := Sign.FRONT
const BRICK := Color("9a5337")
const GLASS := Color("427787")
var dye: Color
var lamp: Color

func build(kit: K, i: int) -> void:
	k = kit
	dye = Lane.ENAMEL[i]
	lamp = Lane.LIGHT[i]
	k.place(Vector3(Lane.GATES[i],0,Lane.DOOR))
	k.use(K.FRAME)
	_stores(i)
	_mouth(i)
	k.seal()
	k.use(K.FRAME)
	match i:
		0: _sawtooth()
		1: _signal_box()
		2: _batteries()
	k.seal()
	k.use(K.FRAME)
	k.place()
	k = null

func _stores(i: int) -> void:
	# Two real side galleries and a turning aisle across the back of
	# the live pallet rack. No solid or decorative wall across the entry.
	for s: float in K.SIDES:
		var wing := Vector3(7.02*s,0,4.98)
		form(wing,DECK,[
			[3.54,5.87,.38,-.09,GASKET,K.METAL],
			[3.54,5.87,.38,.6,BRONZE,K.METAL],
			[3.41,5.75,.28,.79,JADE,K.ENAMEL],
			[3.41,5.75,.28,3.42,LENS,K.GLASS],
			[3.41,5.75,.28,4.48,IVORY,K.ENAMEL],
			[3.5,5.83,.36,5.13,IVORY,K.ENAMEL]],2)
		k.solid(wing+Y*2.56,Vector3(6.93,5.16,11.47))
		# Ceramic ribs on the outer facade and on the inside reveal.
		for j in 4:
			var x := (4.7+1.56*j)*s
			var panel := Vector3(x,2.09,-.83)
			k.box(panel,Vector3(1.39,2.59,.24),IVORY if j<3 else dye,K.ENAMEL)
			k.box(Vector3(x,3.97,-.804),Vector3(.083,1.09,.13),BRONZE,K.METAL)
			k.use(K.CARVING)
			for m in 3:
				k.box(panel+Vector3(0,.53-.23*m,-.126),Vector3(.93,.087,.036),
					lamp if m==0 and j==i else GASKET,K.LIT if m==0 and j==i else K.METAL)
			var liner := Vector3(s*3.58,2.39,1.37+2.41*j)
			k.box(liner,Vector3(.17,3.66,2.27),K.HONEY if j%2 else WALNUT)
			k.box(liner-Y*1.52,Vector3(.24,.08,1.95),SOFT,K.LIT)
			k.use(K.FRAME)
		for j in 6:
			var z := .23+3.95*j
			k.box(Vector3(10.458*s,2.66,z),Vector3(.36,5.36,.41),JADE,K.ENAMEL)
		k.box(Vector3(10.45*s,4.62,9.94),Vector3(.35,.28,20.39),dye,K.ENAMEL)
	var back := Vector3(0,2.55,15.74)
	k.pad(back,Vector3(20.94,5.23,10.64),.53,JADE,K.ENAMEL)
	k.solid(back,Vector3(20.86,5.22,10.52))
	k.box(Vector3(0,3.85,21.102),Vector3(19.45,1.33,.17),GLASS,K.GLASS)
	for j in 8:
		k.box(Vector3(-8.75+j*2.5,2.10,21.12),Vector3(.19,4.3,.25),BRONZE,K.METAL)
	# Long, continuous metal worktop at the back. Visible cases here are
	# instanced from the same die and free quantities as those on the trolley.
	k.box(Vector3(0,2.48,9.93),Vector3(6.86,4.97,1.06),GASKET,K.METAL)
	k.solid(Vector3(0,2.5,9.62),Vector3(6.89,5.,1.93))
	for j in 4:
		var h := .16+j*1.37
		k.box(Vector3(0,h,9.15),Vector3(6.72,.16,1.07),NICKEL,K.METAL)
		k.box(Vector3(0,h,8.58),Vector3(6.73,.12,.08),dye,K.ENAMEL)
	for j in 5:
		k.box(Vector3((j-2)*1.56,2.24,8.64),Vector3(.096,4.44,.093),BRONZE,K.METAL)
	k.use(K.CARVING)
	for j in 3:
		k.box(Vector3(0,1.43+j*1.37,8.89),Vector3(6.49,.046,.12),SOFT,K.LIT)
		for s: float in K.SIDES:
			k.box(Vector3(2.56*s,4.94,1.49+3.*j),Vector3(.34,.17,2.33),SOFT,K.LIT)
	k.use(K.FRAME)

func _mouth(i: int) -> void:
	# The shutter rolls up into the clear space between the front fascia
	# and the ceiling. The shallow cap ends well before the drone shaft.
	var roof := Vector3(0,0,10.06)
	form(roof,DECK,[
		[10.84,11.47,1.15,5.03,GASKET,K.METAL],
		[11.12,11.72,1.27,5.62,dye,K.ENAMEL],
		[11.12,11.72,1.27,6.14,IVORY,K.ENAMEL],
		[10.51,11.14,1.07,6.53,LENS,K.GLASS],
		[10.51,11.14,1.07,8.35,BRONZE,K.METAL],
		[10.95,11.58,1.35,8.65,PEARL,K.ENAMEL],
		[10.95,11.58,1.35,9.35,IVORY,K.ENAMEL],
		[10.53,11.08,1.04,9.75,JADE,K.ENAMEL]],2)
	k.solid(roof+Y*7.4,Vector3(21.6,4.74,22.42))
	for s: float in K.SIDES:
		for j in 7:
			var z := 1.+3.08*j
			k.beam(Vector3(s*10.52,6.37,z),Vector3(s*10.52,8.49,z+.94),.21,.26,BRONZE,K.METAL,X)
			k.box(Vector3(-9.+j*3.,7.42,10.06+11.17*s),Vector3(.15,2.07,.24),NICKEL,K.METAL)
		k.box(Vector3(s*7.75,8.76,-1.536),Vector3(4.04,.108,.058),lamp,K.LIT)
	form(Vector3(0,0,-1.02),FACE,[
		[4.65,6.74,1.13,-.91,TEAL,K.ENAMEL],
		[4.65,6.74,1.13,.84,IVORY,K.ENAMEL],
		[4.45,6.53,1.,1.14,dye,K.ENAMEL],
		[3.95,5.74,.65,1.14,GASKET,K.METAL],
		[3.76,5.55,.53,.89,lamp,K.LIT],
		[3.69,5.48,.51,.89,JADE,K.ENAMEL],
		[3.57,5.25,.43,.72,JADE,K.ENAMEL],
		[3.57,5.25,.43,-.91,JADE,K.ENAMEL]],2,HATCH)
	for s: float in K.SIDES:
		k.solid(Vector3(s*4.10,2.66,-1.07),Vector3(1.07,5.32,2.04))
		k.box(Vector3(3.87*s,1.50,-2.09),Vector3(.22,2.93,.19),BRONZE,K.METAL)
		k.use(K.CARVING)
		for j in 5:
			k.box(Vector3(4.17*s,.68+.61*j,-2.176),Vector3(.39,.19,.058),IVORY,K.ENAMEL,
				Basis(Z,s*.39))
		k.use(K.FRAME)
	plate(Vector3(0,7.45,-1.91),Vector3(6.92,3.69,.78),.73,GASKET,K.ENAMEL,FACE)
	Sign.number(k,i+1,Vector3(0,7.44,-2.347),1.31,FACE,lamp)
	for s: float in K.SIDES:
		k.box(Vector3(2.88*s,7.45,-2.33),Vector3(.088,2.23,.12),dye,K.ENAMEL)
		k.beam(Vector3(s*4.6,5.6,-1.84),Vector3(s*3.05,8.92,-1.61),.38,.45,BRONZE,K.METAL)
	# Large address on a dark roof plate readable from the aerial ring.
	k.pad(Vector3(0,9.87,2.09),Vector3(9.58,.29,5.13),.75,GASKET,K.METAL)
	Sign.number(k,i+1,Vector3(0,10.047,2.09),1.88,Sign.FACE,PEARL,K.ENAMEL)

# Provision hall. Three staggered north lights, backed by folding sunshades.
func _sawtooth() -> void:
	for j in 3:
		var z := 5.04+5.22*j
		var h := 12.63+j*1.18
		var a := Vector3(0,h,z)
		var b := Vector3(0,9.63,z+4.45)
		var roof := K.span(a,b,X)
		k.box((a+b)*.5,Vector3(a.distance_to(b)+.41,.55,20.48),PEARL,K.ENAMEL,roof)
		k.box(a-Y*(h-9.56)*.5,Vector3(19.72,h-9.56,.23),GLASS,K.GLASS)
		k.box(a+Y*.19,Vector3(20.43,.43,.52),dye,K.ENAMEL)
		for s: float in K.SIDES:
			var x := X*s*9.78
			k.face(a+x,b+x,Vector3(x.x,9.63,z),Vector3(x.x,9.63,z),TEAL,K.ENAMEL)
			k.beam(a+x,b+x,.69,.49,JADE,K.METAL,X)
		for m in 7:
			k.box(Vector3(3.17*(m-3),(h+9.67)*.5,z-.18),Vector3(.157,h-9.67,.22),BRONZE,K.METAL)
			var p := (a+b)*.5+X*2.822*(m-3)
			# K.span along a descending +Z slope has a downward Y.
			k.box(p-roof.y*.312,Vector3(a.distance_to(b)*.76,.11,2.62),LENS,K.GLASS,roof)
		k.solid((a+b)*.5,Vector3(a.distance_to(b)+.41,.56,20.45),roof)
		k.solid(Vector3(0,(h+9.7)*.5,z),Vector3(19.6,h-9.7,.23))

# The dispatch office is a cantilevered glazed bridge on two forked pylons.
func _signal_box() -> void:
	for s: float in K.SIDES:
		var base := Vector3(s*5.81,9.52,12.7)
		form(base,DECK,[
			[3.66,6.,1.06,0.,dye,K.ENAMEL],
			[3.62,5.91,1.03,2.1,IVORY,K.ENAMEL],
			[2.08,4.7,.89,7.36,JADE,K.ENAMEL,Vector2(-s*1.62,0)],
			[2.08,4.7,.89,9.57,BRONZE,K.METAL,Vector2(-s*1.62,0)]],2)
		k.solid(base+Vector3(-s*.78,4.8,0),Vector3(5.83,9.6,9.84))
		k.beam(base+Vector3(s*2.35,1.5,-4.62),base+Vector3(-s*.68,9.46,-4.6),.48,.42,BRONZE,K.METAL)
		for j in 5:
			k.box(base+Vector3(-s*1.31,7.47+.33*j,-4.79),Vector3(3.25,.11,.23),lamp if j==2 else NICKEL,K.METAL if j!=2 else K.LIT)
	var centre := Vector3(0,0,12.18)
	form(centre,DECK,[
		[8.9,5.32,2.4,18.43,GASKET,K.METAL],
		[11.25,6.53,3.,19.47,PEARL,K.ENAMEL],
		[11.38,6.52,3.,20.37,TEAL,K.ENAMEL],
		[10.94,6.08,2.64,20.87,GLASS,K.GLASS],
		[10.45,5.65,2.43,23.32,BRONZE,K.METAL],
		[11.06,6.45,3.,23.67,IVORY,K.ENAMEL],
		[10.37,5.91,2.8,24.32,JADE,K.ENAMEL]],3)
	k.solid(centre+Y*21.39,Vector3(20.9,5.99,11.55))
	for s: float in K.SIDES:
		for j in 8:
			var x := (j-3.5)*2.16
			k.beam(centre+Vector3(x,20.79,s*6.13),centre+Vector3(x,23.58,s*5.66),.16,.21,BRONZE,K.METAL)
		k.box(centre+Vector3(0,20.14,s*6.56),Vector3(15.7,.12,.12),SOFT,K.LIT)
	k.seal()
	var mast := centre+Vector3(-4.8,24.16,.39)
	k.drum(mast+Y*2.28,.85,5.,TEAL,K.ENAMEL,.41,10)
	k.hoop(mast+Y*4.64,Z,3.41,.77,.84,IVORY,K.ENAMEL,24)
	k.hoop(mast+Y*4.64,Z,2.65,.18,.86,lamp,K.LIT,24)
	for s: float in K.SIDES:
		k.beam(mast+Vector3(3.46*s,0,0),mast+Vector3(2.54*s,2.59,0),.44,.52,BRONZE,K.METAL)
	k.drum(mast+Y*4.84,.87,1.14,lamp,K.LIT,.34,10)
	k.drum(centre+Vector3(6.,25.26,1.43),1.26,2.21,dye,K.ENAMEL,.85,12)
	k.rod(centre+Vector3(6.,26.,1.43),centre+Vector3(6.,30.72,1.43),.197,BRONZE,K.METAL,.09)
	k.solid(mast+Y*4.06,Vector3(6.82,7.1,.85))

# Components. Ceramic accumulator jackets, a crossover bus and service ladder.
func _batteries() -> void:
	for j in 2:
		var x := -4.88 if j==0 else 4.88
		var h := 21.4 if j==0 else 16.65
		var mid := Vector3(x,0,11.66)
		turn(mid,DECK,[
			[4.74,9.51,GASKET,K.METAL],[4.74,10.7,dye,K.ENAMEL],
			[4.48,11.,IVORY,K.ENAMEL],[4.48,h-1.82,NICKEL,K.METAL],
			[4.69,h-1.53,JADE,K.ENAMEL],[4.69,h-.6,lamp,K.LIT],
			[4.64,h-.44,dye,K.ENAMEL],[3.52,h+.18,TEAL,K.ENAMEL],
			[3.04,h+.38,LENS,K.GLASS]],3)
		k.solid(mid+Y*((h+9.88)*.5),Vector3(8.62,h-9.34,8.62))
		for n in 10:
			var v := Basis(Y,TAU*n/10.)
			k.box(mid+v*Z*4.41+Y*(h+9.15)*.5,Vector3(.22,h-12.6,.42),BRONZE,K.METAL,v)
		k.hoop(mid+Y*(h-2.4),Y,4.61,.23,.29,dye,K.ENAMEL,16)
		for s: float in K.SIDES:
			k.box(mid+Vector3(.64*s,h+.54,0),Vector3(.36,.46,4.12),NICKEL,K.METAL)
		k.use(K.CARVING)
		for m in ceili((h-10.)/.42):
			k.box(mid+Vector3(0,10.+m*.42,-4.65),Vector3(1.17,.074,.115),GASKET,K.METAL)
		k.use(K.FRAME)
	pipe(PackedVector3Array([Vector3(-4.9,19.56,11.7),Vector3(-4.9,23.31,11.7),
		Vector3(-4.21,24.03,11.7),Vector3(.66,24.03,11.7),Vector3(1.4,23.23,11.7),
		Vector3(1.4,15.71,11.7)]),.65,BRONZE,K.METAL,8)
