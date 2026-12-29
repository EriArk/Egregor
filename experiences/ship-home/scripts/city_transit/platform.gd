# SPDX-License-Identifier: GPL-3.0-or-later
extends "fabrication.gd"
## The road owns the solid tread. A shallow inlay and the passenger-only disc
## never remove ground, add a step, block a junction or carry a passer-by.
const HANDLE := Vector3(0,.914,.119)

func build() -> Dictionary:
	begin()
	var out := {}
	_inlay()
	out.inlay = take()
	_column()
	out.column = take()
	_handle()
	out.lever = take()
	_landing_lights()
	out.signal_lamps = take()
	finish()
	return out

func _inlay() -> void:
	turn(Vector3.ZERO,DECK,[
		[1.285,-.022,JADE,K.METAL],[1.28,.021,BRONZE,K.METAL],
		[1.177,.025,TEAL,K.ENAMEL],[1.114,.029,JADE,K.TILE]],7)
	k.hoop(Y*.032,Y,1.064,.024,.007,MINT,K.LIT,32)
	k.hoop(Y*.031,Y,.914,.043,.009,NICKEL,K.METAL,32)
	k.hoop(Y*.032,Y,.714,.024,.01,BRONZE,K.METAL,24)
	for i in 24:
		var axis := Basis(Y,TAU*i/24.)
		var at := axis * Vector3(0,.032,1.154)
		k.box(at,Vector3(.077 if i%4 else .18,.012,.053),
			IVORY if i%4 else AMBER,K.ENAMEL if i%4 else K.LIT,axis)
	# The same twin rising chevron is inlaid in the regulator and the roof.
	for s: float in K.SIDES:
		for z: float in [-.146,.132]:
			k.beam(Vector3(s*.388,.035,z-.104),Vector3(0,.035,z+.125),.012,.085,
				TIDE if z < 0. else LIGHT,K.ENAMEL if z < 0. else K.LIT)

func _column() -> void:
	# Tangent to the lane. +Z faces the lift, both flanks carry a bright
	# location strip so the stop is visible when approaching along the road.
	turn(Vector3.ZERO,DECK,[
		[.284,-.032,JADE,K.METAL],[.285,.088,BRONZE,K.METAL],
		[.266,.128,PEARL,K.ENAMEL],[.193,.258,TEAL,K.ENAMEL],
		[.164,.631,TIDE,K.ENAMEL],[.149,1.276,JADE,K.METAL]],2)
	form(Vector3.ZERO,DECK,[
		[.153,.154,.103,.626,BRONZE,K.METAL],
		[.19,.183,.141,.684,IVORY,K.ENAMEL],
		[.212,.187,.154,1.102,TEAL,K.ENAMEL],
		[.239,.153,.13,1.24,JADE,K.ENAMEL],
		[.249,.092,.083,2.241,BRONZE,K.METAL]],2)
	for s: float in K.SIDES:
		var x := .237*s
		k.rod(Vector3(x,1.226,.018),Vector3(x,2.24,.018),.035,BRONZE)
		k.rod(Vector3(x,1.366,.021),Vector3(x,2.114,.021),.04,MINT,K.LIT)
		k.rod(Vector3(x*.67,.133,0),Vector3(x*.67,.635,0),.032,BRONZE)
		plate(Vector3(0,1.723,.116*s),Vector3(.537,1.079,.128),.11,IVORY,K.ENAMEL,
			Basis(Y,PI if s < 0. else 0.))
		plate(Vector3(0,1.723,.172*s),Vector3(.504,1.016,.067),.084,JADE,K.GLASS,
			Basis(Y,PI if s < 0. else 0.))
		k.box(Vector3(0,1.506,.207*s),Vector3(.371,.017,.011),BRONZE,K.METAL)
		k.box(Vector3(0,1.945,.207*s),Vector3(.371,.017,.011),AMBER,K.LIT)
	# A stepped, open regulator. The glowing arrow is legible from both ends.
	k.hoop(Y*2.518,Z,.288,.071,.147,PEARL,K.ENAMEL,20)
	k.hoop(Y*2.518,Z,.237,.024,.154,BRONZE,K.METAL,20)
	k.hoop(Y*2.518,Z,.203,.016,.067,MINT,K.LIT,20)
	for s: float in K.SIDES:
		for j in 2:
			var mid := Y*(2.53+.087*j)
			k.beam(mid,mid+Vector3(s*.116,-.089,0),.031,.061,LIGHT,K.LIT)
	k.drum(Y*2.839,.06,.139,TEAL,K.ENAMEL,.045)
	k.drum(Y*2.901,.049,.071,LIGHT,K.LIT,.032)
	plate(Vector3(0,.929,.169),Vector3(.334,.337,.09),.068,GASKET,K.METAL)
	for s: float in K.SIDES:
		k.box(Vector3(.119*s,.952,.221),Vector3(.023,.231,.033),NICKEL,K.METAL)

func _handle() -> void:
	for s: float in K.SIDES:
		k.rod(X*.081*s,Vector3(s*.081,.076,.124),.022,BRONZE)
	k.rod(Vector3(-.139,.076,.124),Vector3(.139,.076,.124),.036,VELVET,K.ENAMEL)
	k.rod(Vector3(-.071,.076,.124),Vector3(.071,.076,.124),.04,AMBER,K.LIT)

func _landing_lights() -> void:
	k.hoop(Y*.035,Y,1.244,.046,.013,MINT,K.LIT,32)
	for i in 6:
		var axes := Basis(Y,TAU*i/6.)
		k.box(axes*Vector3(0,.035,.823),Vector3(.379,.011,.053),LIGHT,K.LIT,axes)
