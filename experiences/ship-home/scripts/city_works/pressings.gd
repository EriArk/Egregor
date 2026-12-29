# SPDX-License-Identifier: GPL-3.0-or-later
extends "structure.gd"
## A component run can be cut from local supplies, imported lots or a mould.
## Show open pressings only. A finished vessel requires its own reserve act.
const Stock = preload("wayfarer_stock.gd")
const ALLOY := Stock.ALLOY
const RISE := 6.09
const SEAT := RISE-2.675
const PITCH := TAU/16.
const PICKUP := .74
const TRACK := 2.21
const TRACK_TOP := .436

# Place both sets of frames on the very same stations as the finished skin.
static func _point(a: float, r: float) -> Vector3:
	var q := Stock.section(-a,r)
	return Vector3(-q.x,RISE+q.y,.26-q.z)

static func _axis(a: float) -> Vector3:
	return Basis(Y,a).x

# Rolled sheer strakes, flanges and open webs. Keep the two nearest bays
# clear for the lifting chuck and the view down into the press.
func surround(bench: K) -> void:
	k = bench
	for i in 16:
		var a := i*PITCH
		if i!=14:
			var rib := _point(a,4.27)
			var toe := _point(a,6.17)
			k.box(rib-Y*.184,Vector3(.41,.138,.31),STEEL,K.METAL,Basis(Y,a))
			k.beam(rib,toe,.355,.256,NICKEL,K.METAL,_axis(a))
			k.beam(rib+Y*.185,toe+Y*.185,.086,.43,BRONZE,K.METAL,_axis(a))
			k.box(toe+Y*.246,Vector3(.509,.593,.436),JADE,K.ENAMEL,Basis(Y,a))
		if i in [13,14]:
			continue
		# An open box girder, with separate pressure plates on the far side.
		for j in 2:
			var low := _point(a+PITCH*j*.5,6.18)
			var high := _point(a+PITCH*(j+1)*.5,6.18)
			k.beam(low+Y*.239,high+Y*.239,.379,.198,ALLOY,K.METAL,Y)
			k.beam(low+Y*.461,high+Y*.461,.483,.143,IVORY,K.ENAMEL,Y)
		if i in [0,1,3,4,5,7,8,9,10,12]:
			_panel(a,PATINA if i%3==0 else SAND)
	k = null

func _panel(a: float, color: Color) -> void:
	for j in 3:
		var u := a+.034+(PITCH-.068)*j/3.
		var v := a+.034+(PITCH-.068)*(j+1)/3.
		for r: float in [4.32,4.92,5.52]:
			var height := Y*.151
			k.face(_point(u,r)+height,_point(u,r+.6)+height,
				_point(v,r+.6)+height,_point(v,r)+height,color,K.ENAMEL)

# One stamped insert throughout the journey. The centre boss receives the
# collet. Its two concentric seams give the tool a continuous working face.
func insert(bench: K) -> void:
	k = bench
	turn(Vector3.ZERO,DECK,[[2.33,.015,TEAL,K.ENAMEL],[2.33,.265,BRONZE,K.METAL],
		[2.24,.335,NICKEL,K.METAL],[1.82,.335,GASKET,K.METAL],
		[1.76,.278,SHADOW,K.METAL],[1.409,.278,JADE,K.ENAMEL],
		[1.32,.044,STEEL,K.METAL]],5,RIM)
	k.hoop(Y*.366,Y,TRACK+.059,.14,.14,BRONZE,K.METAL,24)
	k.drum(Y*.296,.794,.407,ALLOY,K.METAL,.635,12)
	k.drum(Y*.576,.518,.328,PAINT,K.ENAMEL,.36,12)
	for j in 4:
		var arm := Basis(Y,j*PI*.5)
		k.box(arm.z*.978+Y*.199,Vector3(.463,.225,1.14),NICKEL,K.METAL,arm)
	var top := Stock.bottom(4.17)+2.675
	form(Y*top,DECK,[[4.21,4.315,-1.,-.136,TEAL,K.ENAMEL],
		[4.21,4.315,-1.,.203,BRONZE,K.METAL],
		[3.95,4.05,-1.,.203,STEEL,K.METAL],[3.95,4.05,-1.,-.136,TEAL,K.ENAMEL]],7,RIM)
	for i in 16:
		var a := i*PITCH
		var inner := _point(a,2.256)-Y*SEAT
		var outer := _point(a,4.14)-Y*SEAT
		var mid := _point(a,3.22)-Y*SEAT
		k.beam(inner+Y*.14,mid+Y*.14,.243,.309,NICKEL,K.METAL,_axis(a))
		k.beam(mid+Y*.14,outer+Y*.14,.243,.309,NICKEL,K.METAL,_axis(a))
		if i%2==0:
			k.beam(inner+Y*.117,_point(a+PITCH,4.09)-Y*SEAT+Y*.112,.135,.171,BRONZE,K.METAL,_axis(a))
	k = null

# Trial-fit the engine supports only on a traced run for a depleted local
# reserve. These are empty bearing seats, never two extra finished drives.
func yoke(bench: K) -> void:
	k = bench
	for s: float in K.SIDES:
		var hub := Vector3(s*3.79,RISE+1.42,.26-5.23)
		var a := _point(s*2.601,4.585)
		var b := _point(s*2.179,5.782)
		k.beam(a,hub,.39,.486,BRONZE,K.METAL,X)
		k.beam(b,hub,.311,.329,JADE,K.ENAMEL,X)
		k.beam(hub,Vector3(0,RISE+1.144,.26-4.64),.228,.788,NICKEL,K.METAL)
		k.hoop(hub,Z,.894,.195,.518,TEAL,K.ENAMEL,16)
		k.hoop(hub+Z*.248,Z,.927,.185,.162,BRONZE,K.METAL,16)
		k.box(hub+Y*.886,Vector3(.597,.166,.645),NICKEL,K.METAL)
	k = null
