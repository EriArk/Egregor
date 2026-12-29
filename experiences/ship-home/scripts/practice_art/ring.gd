# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The practice partner is a clockwork drum. Its padded boom sweeps across
## the three reach lines, with room on either side to roll off the line.
const K = preload("bay.gd")
const Plan = preload("layout.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const PIVOT := Vector3(28.46,4.69,28)
const INNER := 1.06
const OUTER := 2.38
const REST := 1.09
var k: K


func build(bay: K) -> MeshInstance3D:
	k = bay
	_canvas()
	_guardrails()
	_bearing()
	return _paddle()


func _canvas() -> void:
	var p: Vector3 = Plan.POINTS.guard
	k.pad(p+Y*.006,Vector3(6.94,.028,7.24),.55,K.DARK,K.CLOTH)
	for i in 5:
		for j in 4:
			var tile := p+Vector3((i-2)*1.35,.021,(j-1.5)*1.766)
			var dye := K.INDIGO if (i+j)%2 else Color("34567a")
			if i == 3 and j == 3:
				dye = K.TEAL
			k.pad(tile,Vector3(1.33,.03,1.744),.094,dye,K.CLOTH)
	k.hoop(p+Y*.042,Y,3.21,.103,.01,K.LINEN,K.CLOTH,40)
	k.hoop(p+Y*.042,Y,3.045,.037,.009,K.CU,K.CLOTH,40)
	for i in 3:
		var line := p+Vector3((i-1)*.84,.041,0)
		var dye := K.FLARE if i == 1 else K.LINEN
		k.box(line,Vector3(.072,.009,2.29),dye,K.CLOTH)
		for side: float in K.SIDES:
			k.box(line+Z*1.13*side,Vector3(.32,.011,.102),dye,K.CLOTH)
			for j in i+1:
				k.box(line+Z*(1.34+.118*j)*side,Vector3(.134,.01,.063),dye,K.CLOTH)
	for side: float in K.SIDES:
		k.arrow(p+Z*2.22*side+Y*.049,Z*side,X,.511,K.FOAM)
		k.wear(p+Vector3(-.23,.049,side*.36),7,Color("738191"))
	k.flush()


func _guardrails() -> void:
	# Curled belt of padded slats behind the partner, open to the approach.
	for i in 5:
		var angle := (i-2)*.489
		var axes := Basis(Y,angle)
		var p := Vector3(26.92,3,28)+axes.x*4.27
		var dye := K.CARMINE if i%2 == 0 else K.OAK
		k.box(p+Y*.57,Vector3(.239,1.14,2.05),K.BEAM,K.WOOD,axes)
		for j in 4:
			var roll := p+axes.z*((j-1.5)*.506)-axes.x*.195
			k.rod(roll+Y*.093,roll+Y*1.14,.233,dye,K.CLOTH,.223)
			k.drum(roll+Y*.78,.235,.068,K.LINEN,K.CLOTH)
		k.box(p+Y*1.19,Vector3(.53,.115,2.17),K.GOLD,K.METAL,axes)
		k.solid(p+Y*.62-axes.x*.08,Vector3(.69,1.24,2.1),axes)
		k.seal()
	for side: float in K.SIDES:
		var foot := Vector3(28.08,3,28+side*4.02)
		k.drum(foot+Y*.12,.36,.24,K.PLATE)
		k.drum(foot+Y*1.772,.124,3.44,K.BEAM,K.WOOD,.078)
		k.drum(foot+Y*3.49,.183,.23,K.GLINT,K.LIT,.087)
		k.rod(foot+Y*3.14+X*.19,foot+Y*3.14-X*2.36,.068,K.CU)
		# Two lengths of striped canvas, hand-hemmed after a tear.
		for j in 2:
			var a := foot+Y*3.12-X*(.19+1.026*j)
			var b := a-X*.971
			var d := a-Y*(1.393-.206*j)+Z*(.081*side)
			var c := b-Y*(1.16+.25*j)+Z*(.081*side)
			k.face(a,b,c,d,K.CARMINE if j == 0 else K.TEAL,K.CLOTH)
			k.beam(c,d,.105,.035,K.LINEN,K.CLOTH)
			k.rod(a.lerp(b,.5)-Y*.45,a.lerp(b,.5)-Y*.97,.044,K.GOLD)
		k.solid(foot+Y*1.8,Vector3(.35,3.6,.35))
		k.solid(foot+Vector3(-1.24,2.52,0),Vector3(2.18,1.45,.14))
		k.seal()


func _bearing() -> void:
	var base := Vector3(PIVOT.x,3.,PIVOT.z)
	k.drum(base+Y*.138,.694,.276,K.DARK,K.METAL,.55,12)
	k.drum(base+Y*.32,.41,.25,K.CU,K.METAL,.31,12)
	k.drum(base+Y*.963,.248,1.344,K.PLATE,K.METAL)
	for i in 6:
		k.drum(base+Y*(.48+.117*i),.298,.046,K.GOLD)
	k.rod(base+Y,base+Y-X*.32,.265,K.BEAM,K.WOOD,.358)
	k.drum(PIVOT-Y*.126,.294,.14,K.TEAL,K.ENAMEL)
	k.drum(PIVOT+Y*.137,.248,.195,K.CU,K.METAL,.164)
	k.drum(PIVOT+Y*.282,.128,.12,K.FLARE,K.LIT,.082)
	k.screen(base+Y*.832,Vector3(.535,1.664,.534))
	k.screen(base+Y*.134,Vector3(1.16,.268,1.065))
	k.seal()


func _paddle() -> MeshInstance3D:
	# Axis is above the drum so the arm can travel through centre, while the
	# yielding cuff has no collision layer and never pushes the character.
	k.begin_part()
	k.rod(Vector3.ZERO,-X*OUTER,.11,K.OAK,K.WOOD,.052)
	k.rod(X*.1,X*.54,.158,K.DARK,K.METAL,.182)
	k.rod(X*.51,X*.63,.197,K.GOLD)
	for length: float in [INNER+.09,OUTER-.09]:
		var joint := -X*length
		k.rod(joint,joint-.804*Y,.043,K.CU)
		k.drum(joint,.099,.142,K.GOLD)
	var a := -X*INNER-Y*.804
	var b := -X*OUTER-Y*.804
	k.rod(a,b,.173,K.CARMINE,K.CLOTH,.173,12)
	for weight: float in [.07,.28,.72,.93]:
		var band := a.lerp(b,weight)
		k.rod(band-X*.039,band+X*.039,.18,K.LINEN,K.CLOTH,-1.,12)
	k.rod(b-X*.032,b+X*.057,.182,K.FLARE,K.LIT,-1.,12)
	var arm := k.finish_part("PaddedBoom",PIVOT,44.)
	arm.rotation.y = REST
	return arm
